import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:avto_market/commerce/commerce_api.dart';
import 'package:avto_market/data/public_cache.dart';
import 'package:avto_market/favorites/favorites_controller.dart';
import 'package:avto_market/marketplace_api.dart';
import 'package:avto_market/screens/commerce_account.dart';
import 'package:avto_market/screens/favorites_page.dart';
import 'package:avto_market/search/marketplace_search_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'marketplace_cache_test.dart' show MemoryPublicStore;

class _FavoriteStore implements SearchFavoritesStore {
  _FavoriteStore(Iterable<int> initial) : ids = Set.of(initial);
  Set<int> ids;
  @override
  Future<Set<int>> read() async => Set.of(ids);
  @override
  Future<void> write(Set<int> value) async {
    ids = Set.of(value);
  }
}

Map<String, dynamic> _listing(int id, {String status = 'published'}) => {
  'id': id,
  'title': 'Chevrolet Cobalt $id',
  'price': '240000.00',
  'currency': 'UZS',
  'section': id.isEven ? 'cars' : 'parts',
  'status': status,
  'city': 'Tashkent',
  'images': [],
};
http.Response _response(int id, {String status = 'published'}) => http.Response(
  jsonEncode({'data': _listing(id, status: status)}),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

class _FavoriteFixture {
  _FavoriteFixture(
    Iterable<int> ids, {
    Future<http.Response> Function(http.Request)? handler,
    int pageSize = 20,
    int concurrent = 4,
  }) : store = _FavoriteStore(ids) {
    api = MarketplaceApi(
      baseUrl: 'https://favorites.example/api/v1',
      cache: PublicCache(store: MemoryPublicStore()),
      client: MockClient((request) async {
        requests.add(request.url);
        return handler == null
            ? _response(int.parse(request.url.pathSegments.last))
            : handler(request);
      }),
    );
    shared = MarketplaceSearchController(api: api, favoritesStore: store);
    page = FavoritesController(
      api: api,
      favorites: shared,
      pageSize: pageSize,
      maxConcurrent: concurrent,
    );
  }
  final _FavoriteStore store;
  late final MarketplaceApi api;
  late final MarketplaceSearchController shared;
  late final FavoritesController page;
  final List<Uri> requests = [];
  void close() {
    page.dispose();
    shared.dispose();
    api.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  test(
    'favorites fetch bounded pages with a globally limited request pool',
    () async {
      var active = 0, peak = 0;
      final fixture = _FavoriteFixture(
        List.generate(14, (index) => index + 1),
        pageSize: 6,
        concurrent: 2,
        handler: (request) async {
          active++;
          peak = max(peak, active);
          await Future<void>.delayed(const Duration(milliseconds: 1));
          active--;
          return _response(int.parse(request.url.pathSegments.last));
        },
      );
      addTearDown(fixture.close);
      await fixture.page.load();
      expect(fixture.requests, hasLength(6));
      expect(fixture.page.entries, hasLength(6));
      expect(fixture.page.count, 14);
      expect(fixture.page.hasMore, true);
      await fixture.page.loadMore();
      expect(fixture.requests, hasLength(12));
      await fixture.page.loadMore();
      expect(fixture.requests, hasLength(14));
      expect(fixture.page.hasMore, false);
      expect(peak, lessThanOrEqualTo(2));
    },
  );

  test(
    'missing/unpublished listings stay distinct from retriable network errors',
    () async {
      var recovered = false;
      final fixture = _FavoriteFixture(
        [1, 2, 3, 4],
        handler: (request) async {
          final id = int.parse(request.url.pathSegments.last);
          if (id == 2 && !recovered) throw http.ClientException('offline');
          if (id == 3) return http.Response('{}', 404);
          return _response(id, status: id == 4 ? 'draft' : 'published');
        },
      );
      addTearDown(fixture.close);
      await fixture.page.load();
      FavoriteEntry entry(int id) =>
          fixture.page.entries.singleWhere((item) => item.id == id);
      expect(entry(1).canOpen, true);
      expect(entry(2).failure, FavoriteFailure.network);
      expect(entry(3).failure, FavoriteFailure.unavailable);
      expect(entry(4).failure, FavoriteFailure.unavailable);
      expect(entry(4).canOpen, false);
      expect(fixture.shared.favoriteIds, {1, 2, 3, 4});
      recovered = true;
      await fixture.page.retry(2);
      expect(entry(2).failure, isNull);
      await fixture.page.remove(3);
      expect(fixture.shared.favoriteIds, {1, 2, 4});
      expect(fixture.store.ids, {1, 2, 4});
    },
  );

  test('offline cached listing is explicitly stale rather than erased or treated as fresh', () async {
    var offline = false;
    final fixture = _FavoriteFixture(
      [1],
      handler: (request) async {
        if (offline) throw http.ClientException('offline');
        return _response(1);
      },
    );
    addTearDown(fixture.close);
    await fixture.api.detail(1);
    offline = true;
    await fixture.page.load();
    final entry = fixture.page.entries.single;
    expect(entry.listing?.id, 1);
    expect(entry.offline, true);
    expect(entry.stale, true);
    expect(fixture.shared.favoriteIds, {1});
  });

  test(
    'external favorite changes and page removals share the same persisted IDs',
    () async {
      final fixture = _FavoriteFixture([1]);
      addTearDown(fixture.close);
      await fixture.page.load();
      final actual = Listing.fromJson(_listing(2), fixture.api.baseUri);
      await fixture.shared.toggleFavorite(actual);
      expect(fixture.page.count, 2);
      expect(fixture.page.entries.map((entry) => entry.id), [2, 1]);
      await fixture.page.remove(2);
      expect(fixture.page.count, 1);
      expect(fixture.shared.favoriteIds, {1});
      await fixture.shared.flush();
      expect(fixture.store.ids, {1});
    },
  );

  test(
    'unavailable listings remain blocked until a fresh published response',
    () async {
      final retryStarted = Completer<void>();
      final retryResponse = Completer<http.Response>();
      var retrying = false;
      final fixture = _FavoriteFixture(
        [1],
        handler: (_) {
          if (!retrying) return Future.value(_response(1, status: 'draft'));
          retryStarted.complete();
          return retryResponse.future;
        },
      );
      addTearDown(fixture.close);
      await fixture.page.load();
      expect(fixture.page.entries.single.canOpen, false);
      retrying = true;
      final refresh = fixture.page.refresh();
      await retryStarted.future;
      expect(fixture.page.entries.single.loading, true);
      expect(fixture.page.entries.single.failure, FavoriteFailure.unavailable);
      expect(fixture.page.entries.single.canOpen, false);
      retryResponse.complete(_response(1));
      await refresh;
      expect(fixture.page.entries.single.canOpen, true);
      expect(fixture.page.entries.single.failure, isNull);
    },
  );

  test(
    'removed favorite cannot reappear when an old detail request completes',
    () async {
      final started = Completer<void>();
      final response = Completer<http.Response>();
      final fixture = _FavoriteFixture(
        [1],
        handler: (_) {
          started.complete();
          return response.future;
        },
      );
      addTearDown(fixture.close);
      final loading = fixture.page.load();
      await started.future;
      await fixture.shared.removeFavorite(1);
      response.complete(_response(1));
      await loading;
      expect(fixture.page.entries, isEmpty);
      expect(fixture.page.count, 0);
    },
  );

  test('overlapping refreshes retain request bounds and disposal leaves shared API usable', () async {
    var active = 0, peak = 0;
    final fixture = _FavoriteFixture(
      [1, 2, 3, 4],
      concurrent: 2,
      handler: (request) async {
        active++;
        peak = max(active, peak);
        await Future<void>.delayed(const Duration(milliseconds: 2));
        active--;
        return _response(int.parse(request.url.pathSegments.last));
      },
    );
    await fixture.page.load();
    await Future.wait([fixture.page.refresh(), fixture.page.refresh()]);
    expect(peak, lessThanOrEqualTo(2));
    fixture.page.dispose();
    expect((await fixture.api.detail(99)).data['data']['id'], 99);
    fixture.shared.dispose();
    fixture.api.close();
  });

  testWidgets(
    'guest profile opens device favorites and updates its count after a heart removal',
    (tester) async {
      final fixture = _FavoriteFixture([1]);
      addTearDown(fixture.close);
      await fixture.shared.loadFavorites();
      final account = CommerceApi(
        client: MockClient((_) async => http.Response('{}', 500)),
      );
      addTearDown(account.dispose);
      var authCalls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ListenableBuilder(
                listenable: fixture.shared,
                builder: (context, _) => CommerceAccountSection(
                  api: account,
                  ensureAuthenticated: () async {
                    authCalls++;
                    return false;
                  },
                  onOrders: () {},
                  onChats: () {},
                  favoriteCount: fixture.shared.favoriteIds.length,
                  onFavorites: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => FavoritesPage(
                        favorites: fixture.shared,
                        api: fixture.api,
                        onOpenListing: (_) {},
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('1'), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const ValueKey('account-favorites')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('account-favorites')));
      await tester.pumpAndSettle();
      expect(find.byType(FavoritesPage), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('favorite-remove-1')));
      await tester.pumpAndSettle();
      expect(fixture.shared.favoriteIds, isEmpty);
      expect(find.text('Your favorites will appear here'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('0'), findsOneWidget);
      expect(authCalls, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'favorites fit 320px with large text, open real items and remove unavailable IDs',
    (tester) async {
      final fixture = _FavoriteFixture(
        [1, 2],
        handler: (request) async => request.url.path.endsWith('/2')
            ? http.Response('{}', 404)
            : _response(1),
      );
      addTearDown(fixture.close);
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Listing? opened;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: FavoritesPage(
            favorites: fixture.shared,
            api: fixture.api,
            onOpenListing: (item) => opened = item,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('favorite-card-2')));
      expect(opened, isNull);
      await tester.tap(find.byKey(const ValueKey('favorite-remove-2')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('favorite-card-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('favorite-card-1')));
      expect(opened?.id, 1);
      expect(fixture.shared.favoriteIds, {1});
      expect(tester.takeException(), isNull);
    },
  );
}
