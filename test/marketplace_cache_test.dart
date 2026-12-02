import 'dart:async';
import 'dart:convert';

import 'package:avto_market/data/listing_query.dart';
import 'package:avto_market/data/public_cache.dart';
import 'package:avto_market/filters/market_filters.dart';
import 'package:avto_market/marketplace_api.dart';
import 'package:avto_market/widgets/category_switch.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class MemoryPublicStore implements PublicCacheStore {
  String? value;
  bool fail = false;
  int reads = 0, writes = 0;
  @override
  Future<String?> read() async {
    reads++;
    return value;
  }

  @override
  Future<void> write(String value) async {
    if (fail) throw StateError('disk unavailable');
    writes++;
    this.value = value;
  }
}

Map<String, dynamic> listingPage([int id = 1]) => {
  'data': [listingData(id)],
  'meta': {'current_page': 1, 'last_page': 2},
};

Map<String, dynamic> listingData(int id) => {
  'id': id,
  'title': 'Car $id',
  'price': '125000000.00',
  'currency': 'UZS',
  'city': 'Buxoro',
  'images': [
    {'thumbnail_url': '/storage/thumb.jpg'},
  ],
};

void main() {
  late DateTime now;
  late MemoryPublicStore store;
  late PublicCache cache;
  setUp(() {
    now = DateTime.utc(2026, 12, 1);
    store = MemoryPublicStore();
    cache = PublicCache(store: store, now: () => now);
    addTearDown(() => cache.flush());
  });

  MarketplaceApi api(
    Future<http.Response> Function(http.Request) handler, {
    String? baseUrl,
  }) {
    final api = MarketplaceApi(
      client: MockClient(handler),
      cache: cache,
      baseUrl: baseUrl,
    );
    addTearDown(api.close);
    return api;
  }

  test('fresh reads and normalized queries reuse one HTTP request', () async {
    var calls = 0;
    final client = api((_) async {
      calls++;
      return http.Response(jsonEncode(listingPage()), 200);
    });
    await client.listings(query: {'section': 'cars', 'page': '1'});
    await client.listings(query: {'page': '1', 'section': 'cars'});
    expect(calls, 1);
    expect(store.reads, 1);
    await cache.flush();
    expect(store.writes, 1);
  });

  test(
    'simultaneous requests share a network operation, including refresh',
    () async {
      var calls = 0;
      final pending = Completer<http.Response>();
      final started = Completer<void>();
      final client = api((_) {
        calls++;
        if (!started.isCompleted) started.complete();
        return pending.future;
      });
      final first = client.listings();
      final second = client.listings(refresh: true);
      await started.future;
      pending.complete(http.Response(jsonEncode(listingPage()), 200));
      await Future.wait([first, second]);
      expect(calls, 1);
    },
  );

  test('stale data displays first and is replaced by live results', () async {
    var calls = 0;
    final client = api(
      (_) async => http.Response(jsonEncode(listingPage(++calls)), 200),
    );
    await client.listings();
    now = now.add(const Duration(minutes: 2));
    MarketplaceResponse? preview;
    final fresh = await client.listings(onCached: (value) => preview = value);
    expect(preview!.stale, isTrue);
    expect((preview!.data['data'] as List).first['id'], 1);
    expect((fresh.data['data'] as List).first['id'], 2);
    expect(fresh.stale, isFalse);
  });

  test(
    'offline relaunch restores disk cache but expires after 24 hours',
    () async {
      final online = api(
        (_) async => http.Response(jsonEncode(listingPage()), 200),
      );
      await online.listings();
      await cache.flush();
      now = now.add(const Duration(minutes: 2));
      final restored = PublicCache(store: store, now: () => now);
      final offline = MarketplaceApi(
        cache: restored,
        client: MockClient((_) async => throw http.ClientException('offline')),
      );
      addTearDown(offline.close);
      final response = await offline.listings();
      expect(response.offline, isTrue);
      expect(response.stale, isTrue);
      now = now.add(const Duration(days: 1));
      await expectLater(
        offline.listings(),
        throwsA(isA<http.ClientException>()),
      );
    },
  );

  test(
    '404 removes a previously cached listing and does not mask removal',
    () async {
      var status = 200;
      final client = api(
        (_) async =>
            http.Response(jsonEncode({'data': listingData(1)}), status),
      );
      await client.detail(1);
      status = 404;
      await expectLater(
        client.detail(1, refresh: true),
        throwsA(isA<MarketplaceException>()),
      );
      expect(
        await cache.read(
          '${client.baseUri}listings/1',
          const Duration(hours: 1),
        ),
        isNull,
      );
    },
  );

  test(
    'malformed HTTP success never replaces valid cache; retry is possible',
    () async {
      var body = jsonEncode(listingPage());
      final client = api((_) async => http.Response(body, 200));
      await client.listings();
      body = '{"data":null}';
      final fallback = await client.listings(refresh: true);
      expect(fallback.offline, isTrue);
      body = jsonEncode(listingPage(3));
      final recovered = await client.listings(refresh: true);
      expect(recovered.offline, isFalse);
      expect((recovered.data['data'] as List).first['id'], 3);
    },
  );

  test(
    'cache failure does not fail HTTP, and origins have separate entries',
    () async {
      store.fail = true;
      final first = api(
        (_) async => http.Response(jsonEncode(listingPage(1)), 200),
        baseUrl: 'https://first.test/api/v1',
      );
      final second = api(
        (_) async => http.Response(jsonEncode(listingPage(2)), 200),
        baseUrl: 'https://second.test/api/v1',
      );
      await first.listings();
      await cache.flush();
      expect((await second.listings()).data['data'][0]['id'], 2);
    },
  );

  test('LRU cache enforces entry and UTF-8 byte limits', () async {
    final bounded = PublicCache(
      store: store,
      now: () => now,
      maxEntries: 2,
      maxBytes: 1024,
    );
    await bounded.put('a', {'title': 'A'});
    await bounded.put('b', {'title': 'B'});
    await bounded.read('a', const Duration(days: 1));
    await bounded.put('c', {'title': 'C'});
    expect(await bounded.read('b', const Duration(days: 1)), isNull);
    await bounded.put('large', {'title': List.filled(300, 'Ж').join()});
    expect(await bounded.read('large', const Duration(days: 1)), isNull);
    await bounded.flush();
    expect(utf8.encode(store.value!).length, lessThanOrEqualTo(1024));
  });

  test('corrupt storage and future timestamps are not trusted', () async {
    store.value = 'broken';
    expect(await cache.read('x', const Duration(days: 1)), isNull);
    await cache.put('x', {'ok': true});
    now = now.subtract(const Duration(hours: 1));
    expect(await cache.read('x', const Duration(days: 1)), isNull);
  });

  test(
    'catalog is retained longer than listings and refresh bypasses TTL',
    () async {
      var calls = 0;
      final client = api((_) async {
        calls++;
        return http.Response(
          jsonEncode({
            'data': {
              'sections': [
                {'code': 'cars', 'name': 'Cars'},
              ],
            },
          }),
          200,
        );
      });
      await client.catalog();
      now = now.add(const Duration(hours: 23));
      await client.catalog();
      expect(calls, 1);
      await client.catalog(refresh: true);
      expect(calls, 2);
    },
  );

  test('filter parameters match server names, currency and category', () {
    final query = listingQuery(
      const MarketFilters(
        category: MarketCategory.parts,
        parts: PartsFilters(
          partCategory: PartCategory.electrics,
          minPrice: 100,
          seller: SellerType.business,
          region: 'bukhara',
        ),
      ),
      '  fara  ',
    );
    expect(query, {
      'section': 'parts',
      'q': 'fara',
      'seller_type': 'parts_store',
      'currency': 'UZS',
      'price_min': '100',
      'region': 'Buxoro',
      'part_category': 'electrical',
    });
    expect(
      () => listingQuery(
        const MarketFilters(cars: CarsFilters(saleFormat: SaleFormat.auction)),
        '',
      ),
      throwsA(isA<UnsupportedMarketFilter>()),
    );
  });
}
