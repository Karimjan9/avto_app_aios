import 'dart:async';

import 'package:avto_market/filters/market_filters.dart';
import 'package:avto_market/marketplace_api.dart';
import 'package:avto_market/search/marketplace_search_controller.dart';
import 'package:avto_market/widgets/category_switch.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

typedef _SearchHandler = Future<MarketplaceResponse> Function(
  Map<String, String> query,
);

class _FakeApi extends MarketplaceApi {
  _FakeApi(this.handler) : super(baseUrl: 'https://market.test/api/v1');
  final _SearchHandler handler;
  final requests = <Map<String, String>>[];
  final refreshes = <bool>[];
  bool closed = false;

  @override
  void close() {
    closed = true;
    super.close();
  }

  @override
  Future<MarketplaceResponse> listings({
    Map<String, String> query = const {},
    bool refresh = false,
    void Function(MarketplaceResponse)? onCached,
  }) {
    requests.add(Map.of(query));
    refreshes.add(refresh);
    return handler(query);
  }
}

class _MemoryHistory implements SearchHistoryStore {
  List<SearchHistoryEntry> entries = [];
  @override
  Future<List<SearchHistoryEntry>> read() async => List.of(entries);
  @override
  Future<void> write(List<SearchHistoryEntry> value) async {
    entries = List.of(value);
  }
}

MarketplaceResponse _response(
  int id,
  String title, {
  int page = 1,
  int lastPage = 1,
}) => MarketplaceResponse({
  'data': [
    {
      'id': id,
      'title': title,
      'price': 100000,
      'currency': 'UZS',
      'city': 'Toshkent',
      'images': [],
    },
  ],
  'meta': {'current_page': page, 'last_page': lastPage, 'total': lastPage},
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  MarketplaceSearchController controller(
    _FakeApi api, {
    MarketFilters? filters,
  }) {
    final value = MarketplaceSearchController(
      api: api,
      filters: filters ?? const MarketFilters(),
      historyStore: _MemoryHistory(),
      debounce: const Duration(milliseconds: 20),
    );
    addTearDown(value.dispose);
    addTearDown(api.close);
    return value;
  }

  test(
    'new search has no invented history and makes no empty requests',
    () async {
      final api = _FakeApi((query) async => _response(1, 'Result'));
      final search = controller(api);
      await search.loadHistory();
      await search.submit('  ');
      expect(search.history, isEmpty);
      expect(search.query, '  ');
      expect(search.cars.items, isEmpty);
      expect(search.parts.items, isEmpty);
      expect(api.requests, isEmpty);
    },
  );

  testWidgets('typing debounces both categories without recording prefixes', (
    tester,
  ) async {
    final api = _FakeApi(
      (query) async =>
          _response(query['section'] == 'cars' ? 1 : 2, query['q']!),
    );
    final search = controller(api);
    search.setQuery('Co');
    await tester.pump(const Duration(milliseconds: 5));
    search.setQuery('Cobalt');
    await tester.pump(const Duration(milliseconds: 19));
    expect(api.requests, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    expect(api.requests, hasLength(2));
    expect(api.requests.map((query) => query['section']).toSet(), {
      'cars',
      'parts',
    });
    expect(api.requests.every((query) => query['q'] == 'Cobalt'), isTrue);
    expect(search.cars.items.single.title, 'Cobalt');
    expect(search.parts.items.single.title, 'Cobalt');
    expect(search.history, isEmpty);
  });

  test(
    'late responses cannot replace a newer query or a cleared search',
    () async {
      final pending = <String, Completer<MarketplaceResponse>>{};
      final api = _FakeApi((query) {
        final result = Completer<MarketplaceResponse>();
        pending['${query['q']}:${query['section']}'] = result;
        return result.future;
      });
      final search = controller(api);
      final old = search.submit('Gentra');
      final current = search.submit('Cobalt');
      pending['Cobalt:cars']!.complete(_response(2, 'Cobalt car'));
      pending['Cobalt:parts']!.complete(_response(3, 'Cobalt part'));
      await current;
      pending['Gentra:cars']!.complete(_response(4, 'Old car'));
      pending['Gentra:parts']!.complete(_response(5, 'Old part'));
      await old;
      expect(search.cars.items.single.title, 'Cobalt car');
      expect(search.parts.items.single.title, 'Cobalt part');

      final clearing = search.submit('Kia');
      search.clear();
      pending['Kia:cars']!.complete(_response(6, 'Kia'));
      pending['Kia:parts']!.complete(_response(7, 'Kia part'));
      await clearing;
      expect(search.query, isEmpty);
      expect(search.cars.items, isEmpty);
      expect(search.parts.items, isEmpty);
      expect(search.cars.loading, isFalse);
    },
  );

  test('one category may fail and retry without losing the other', () async {
    var partsFail = true;
    final api = _FakeApi((query) async {
      if (query['section'] == 'parts' && partsFail) {
        throw const MarketplaceException(503);
      }
      return _response(query['section'] == 'cars' ? 10 : 20, 'Cobalt');
    });
    final search = controller(api);
    await search.submit('Cobalt');
    expect(search.cars.items.single.id, 10);
    expect(search.cars.error, isNull);
    expect(search.parts.error, SearchFailure.load);
    partsFail = false;
    await search.retry(MarketCategory.parts);
    expect(search.parts.items.single.id, 20);
    expect(search.parts.error, isNull);
    expect(search.cars.items.single.id, 10);
    expect(api.requests, hasLength(3));
    expect(api.requests.last['section'], 'parts');
    expect(api.refreshes.last, isTrue);
  });

  test('global query respects the separate car and parts filters', () async {
    final api = _FakeApi((query) async => _response(1, query['section']!));
    final search = controller(
      api,
      filters: const MarketFilters(
        category: MarketCategory.parts,
        cars: CarsFilters(brand: 'Chevrolet', minYear: 2020),
        parts: PartsFilters(
          partCategory: PartCategory.electrics,
          query: 'OEM',
          minPrice: 100000,
          region: 'tashkent_city',
        ),
      ),
    );
    search.setScope(SearchScope.parts);
    await search.submit('Cobalt');
    final car = api.requests.singleWhere((item) => item['section'] == 'cars');
    final part = api.requests.singleWhere((item) => item['section'] == 'parts');
    expect(car['q'], 'Cobalt');
    expect(car['brand'], 'Chevrolet');
    expect(car['year_min'], '2020');
    expect(car.containsKey('price_min'), isFalse);
    expect(part['q'], 'OEM Cobalt');
    expect(part['part_category'], 'electrical');
    expect(part['price_min'], '100000');
    expect(part['region'], 'Toshkent shahri');
    expect(part.containsKey('brand'), isFalse);
    search.setScope(SearchScope.cars);
    expect(api.requests, hasLength(2));
    expect(search.scope, SearchScope.cars);
  });

  test('unsupported filters affect only their own category', () async {
    final api = _FakeApi((query) async => _response(1, 'Part'));
    final search = controller(
      api,
      filters: const MarketFilters(
        cars: CarsFilters(vehicleType: VehicleType.truck),
      ),
    );
    await search.submit('Cobalt');
    expect(search.cars.error, SearchFailure.unsupportedFilter);
    expect(search.cars.loading, isFalse);
    expect(search.parts.items.single.title, 'Part');
    expect(api.requests.single['section'], 'parts');
  });

  test('pagination appends one category while retaining the other', () async {
    final api = _FakeApi((query) async {
      final page = int.parse(query['page']!);
      return _response(
        query['section'] == 'cars' ? page : 20,
        'Page $page',
        page: page,
        lastPage: 2,
      );
    });
    final search = controller(api);
    await search.submit('Cobalt');
    expect(search.cars.hasMore, isTrue);
    await search.loadMore(MarketCategory.cars);
    expect(search.cars.items.map((item) => item.id), [1, 2]);
    expect(search.cars.hasMore, isFalse);
    expect(search.parts.items.single.id, 20);
    expect(api.requests.last['page'], '2');
    await search.loadMore(MarketCategory.cars);
    expect(api.requests, hasLength(3));
  });

  test(
    'retrying a failed third page retains both previously loaded pages',
    () async {
      var thirdPageFails = true;
      final api = _FakeApi((query) async {
        final page = int.parse(query['page']!);
        if (query['section'] == 'cars' && page == 3 && thirdPageFails) {
          throw const MarketplaceException(503);
        }
        return _response(
          query['section'] == 'cars' ? page : 20,
          'Page $page',
          page: page,
          lastPage: 3,
        );
      });
      final search = controller(api);
      await search.submit('Cobalt');
      await search.loadMore(MarketCategory.cars);
      await search.loadMore(MarketCategory.cars);
      expect(search.cars.items.map((item) => item.id), [1, 2]);
      expect(search.cars.error, SearchFailure.load);
      thirdPageFails = false;
      await search.retry(MarketCategory.cars);
      expect(api.requests.last['page'], '3');
      expect(api.refreshes.last, isTrue);
      expect(search.cars.items.map((item) => item.id), [1, 2, 3]);
      expect(search.cars.error, isNull);
      expect(search.cars.hasMore, isFalse);
      expect(search.parts.items.single.id, 20);
    },
  );

  test(
    'history persists, deduplicates by query and clears on reopening',
    () async {
      final api = _FakeApi((query) async => _response(1, 'Listing'));
      addTearDown(api.close);
      final search = MarketplaceSearchController(api: api);
      addTearDown(search.dispose);
      await search.submit('  Cobalt  ');
      search.setScope(SearchScope.parts);
      await search.submit('cobalt');
      await search.submit('Фара   Cobalt');
      expect(search.history.map((entry) => entry.query), [
        'Фара Cobalt',
        'cobalt',
      ]);
      expect(search.history.last.scope, SearchScope.parts);
      final reopened = MarketplaceSearchController(api: api);
      addTearDown(reopened.dispose);
      await reopened.loadHistory();
      expect(reopened.history.map((entry) => entry.query), [
        'Фара Cobalt',
        'cobalt',
      ]);
      await reopened.selectRecent(reopened.history.last);
      expect(reopened.query, 'cobalt');
      expect(reopened.scope, SearchScope.parts);
      await reopened.clearHistory();
      expect(reopened.history, isEmpty);
      expect(await PreferencesSearchHistoryStore().read(), isEmpty);
    },
  );

  test('corrupt saved history is discarded safely', () async {
    await SharedPreferencesAsync().setString(
      PreferencesSearchHistoryStore.key,
      '{broken',
    );
    expect(await PreferencesSearchHistoryStore().read(), isEmpty);
  });

  test('real listing favorites survive reopening and rapid toggles', () async {
    final api = _FakeApi((query) async => _response(42, 'Cobalt'));
    addTearDown(api.close);
    final search = MarketplaceSearchController(api: api);
    addTearDown(search.dispose);
    final item = Listing.fromJson({
      'id': 42,
      'title': 'Cobalt',
      'price': 100,
      'currency': 'UZS',
    }, api.baseUri);
    await search.loadFavorites();
    expect(search.favoriteIds, isEmpty);
    await search.toggleFavorite(item);
    expect(search.favoriteIds, {42});
    final reopened = MarketplaceSearchController(api: api);
    addTearDown(reopened.dispose);
    await reopened.loadFavorites();
    expect(reopened.favoriteIds, {42});
    await Future.wait([
      reopened.toggleFavorite(item),
      reopened.toggleFavorite(item),
    ]);
    await reopened.flush();
    expect(await PreferencesSearchFavoritesStore().read(), {42});
    await reopened.toggleFavorite(item);
    expect(await PreferencesSearchFavoritesStore().read(), isEmpty);
  });

  test('history is bounded to ten actual submissions', () async {
    final api = _FakeApi((query) async => _response(1, 'Listing'));
    final search = controller(api);
    for (var index = 0; index < 13; index++) {
      await search.submit('Query $index');
    }
    expect(search.history, hasLength(10));
    expect(search.history.first.query, 'Query 12');
    expect(search.history.last.query, 'Query 3');
  });

  testWidgets(
    'disposing cancels a pending debounce and never closes the shared API',
    (tester) async {
      final api = _FakeApi((query) async => _response(1, 'Result'));
      addTearDown(api.close);
      final search = MarketplaceSearchController(
        api: api,
        historyStore: _MemoryHistory(),
        debounce: const Duration(milliseconds: 20),
      );
      search.setQuery('Cobalt');
      search.dispose();
      await tester.pump(const Duration(milliseconds: 40));
      expect(api.requests, isEmpty);
      expect(api.closed, isFalse);
    },
  );
}
