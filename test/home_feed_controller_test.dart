import 'dart:async';
import 'dart:convert';

import 'package:avto_market/data/public_cache.dart';
import 'package:avto_market/home/home_feed_controller.dart';
import 'package:avto_market/marketplace_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'marketplace_cache_test.dart' show MemoryPublicStore;

http.Response page(int id, String section, {int current = 1, int last = 1}) =>
    http.Response(
      jsonEncode({
        'data': [
          {
            'id': id,
            'title': 'Product $id',
            'price': '10000',
            'currency': 'UZS',
            'section': section,
            'condition': 'used',
            'images': [],
          },
        ],
        'meta': {'current_page': current, 'last_page': last},
      }),
      200,
    );

void main() {
  test('a delayed response or error cannot overwrite a changed tab', () async {
    for (final fail in [false, true]) {
      final pending = Completer<http.Response>();
      final started = Completer<void>();
      final api = MarketplaceApi(
        cache: PublicCache(store: MemoryPublicStore()),
        client: MockClient((request) {
          if (request.url.queryParameters['section'] == 'cars') {
            started.complete();
            return pending.future;
          }
          return Future.value(page(2, 'parts'));
        }),
      );
      final feed = HomeFeedController(api);
      final old = feed.configure({'section': 'cars'});
      await started.future;
      await feed.configure({'section': 'parts', 'condition': 'used'});
      expect(feed.items.single.id, 2);
      pending.complete(fail ? http.Response('{}', 500) : page(1, 'cars'));
      await old;
      expect(feed.items.single.id, 2);
      expect(feed.failed, isFalse);
      expect(feed.loading, isFalse);
      feed.dispose();
      api.close();
      await api.cache.flush();
    }
  });

  test('condition change clears old rows, repeated config reuses data, disabled clears', () async {
    final used = Completer<http.Response>();
    var calls = 0;
    final api = MarketplaceApi(
      cache: PublicCache(store: MemoryPublicStore()),
      client: MockClient((request) async {
        calls++;
        return request.url.queryParameters['condition'] == 'used'
            ? used.future
            : page(1, 'parts');
      }),
    );
    final feed = HomeFeedController(api);
    await feed.configure({'section': 'parts', 'condition': 'new'});
    await feed.configure({'condition': 'new', 'section': 'parts'});
    expect(calls, 1);
    final request = feed.configure({'section': 'parts', 'condition': 'used'});
    expect(feed.items, isEmpty);
    used.complete(page(2, 'parts'));
    await request;
    expect(feed.items.single.condition, 'used');
    await feed.configure(null);
    expect(feed.items, isEmpty);
    expect(calls, 2);
    feed.dispose();
    api.close();
    await api.cache.flush();
  });

  test(
    'revalidated pagination does not retain a removed cached product',
    () async {
      var now = DateTime.utc(2026, 12, 2);
      var revalidate = false;
      final started = Completer<void>();
      final fresh = Completer<http.Response>();
      final api = MarketplaceApi(
        cache: PublicCache(store: MemoryPublicStore(), now: () => now),
        client: MockClient((request) async {
          final current = int.parse(request.url.queryParameters['page']!);
          if (current == 2 && revalidate) {
            started.complete();
            return fresh.future;
          }
          return page(current, 'cars', current: current, last: 2);
        }),
      );
      await api.listings(query: {'section': 'cars', 'page': '2'});
      now = now.add(const Duration(minutes: 2));
      revalidate = true;
      final feed = HomeFeedController(api);
      await feed.configure({'section': 'cars'});
      final loading = feed.more();
      await started.future;
      expect(feed.items.map((row) => row.id), [1]);
      fresh.complete(page(3, 'cars', current: 2, last: 2));
      await loading;
      expect(feed.items.map((row) => row.id), [1, 3]);
      feed.dispose();
      api.close();
      await api.cache.flush();
    },
  );

  test('pagination deduplicates and a failed page can be retried', () async {
    var fail = true;
    final api = MarketplaceApi(
      cache: PublicCache(store: MemoryPublicStore()),
      client: MockClient((request) async {
        final current = int.parse(request.url.queryParameters['page']!);
        if (current == 2 && fail) return http.Response('{}', 503);
        return page(current, 'cars', current: current, last: 2);
      }),
    );
    final feed = HomeFeedController(api);
    await feed.configure({'section': 'cars'});
    await feed.more();
    expect(feed.failed, isTrue);
    expect(feed.items.map((row) => row.id), [1]);
    fail = false;
    await feed.more();
    expect(feed.items.map((row) => row.id), [1, 2]);
    expect(feed.hasMore, isFalse);
    feed.dispose();
    api.close();
    await api.cache.flush();
  });
}
