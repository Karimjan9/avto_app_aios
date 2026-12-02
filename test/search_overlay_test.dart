import 'dart:convert';

import 'package:avto_market/data/public_cache.dart';
import 'package:avto_market/main.dart';
import 'package:avto_market/marketplace_api.dart';
import 'package:avto_market/home/marketplace_home.dart';
import 'package:avto_market/screens/listings_section.dart'
    show ListingDetailsPage;
import 'package:avto_market/screens/marketplace_search.dart';
import 'package:avto_market/search/marketplace_search_controller.dart';
import 'package:avto_market/settings/language_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'marketplace_cache_test.dart' show MemoryPublicStore;

Map<String, Object> item(int id, {required bool parts}) => {
  'id': id,
  'title': parts ? 'Колодки Cobalt $id' : 'Chevrolet Cobalt $id',
  'price': parts ? '240000.00' : '138000000.00',
  'currency': 'UZS',
  'city': 'Ташкент',
  'description': parts ? 'Запчасти для Cobalt' : 'Автомобиль Cobalt',
  'images': [],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  Future<List<Uri>> openHome(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    bool showLiveListings = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final requests = <Uri>[];
    final api = MarketplaceApi(
      baseUrl: 'https://marketplace.example/api/v1',
      cache: PublicCache(store: MemoryPublicStore()),
      client: MockClient((request) async {
        requests.add(request.url);
        final query = request.url.queryParameters;
        final parts = query['section'] == 'parts';
        final page = int.parse(query['page'] ?? '1');
        final first = parts ? 101 : 1;
        final id = int.tryParse(request.url.pathSegments.last);
        final data = id != null
            ? {'data': item(id, parts: id >= 100)}
            : {
                'data': [
                  item(first + (page - 1) * 3, parts: parts),
                  item(first + (page - 1) * 3 + 1, parts: parts),
                  item(first + (page - 1) * 3 + 2, parts: parts),
                ],
                'meta': {'current_page': page, 'last_page': 2, 'total': 6},
              };
        return http.Response(
          jsonEncode(data),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    addTearDown(api.close);
    await DeviceLanguageStore().writeCode('ru');
    final language = LanguageController(DeviceLanguageStore());
    addTearDown(language.dispose);
    await tester.pumpWidget(
      MainApp(
        languageController: language,
        marketplaceApi: api,
        showLiveListings: showLiveListings,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Поиск'));
    await tester.pumpAndSettle();
    return requests;
  }

  Finder getPanel() => find.byType(MarketplaceSearchPanel);
  Finder field() => find.byKey(const ValueKey('marketplace-search-field'));
  Finder row(int id) => find.byKey(ValueKey('search-listing-$id'));
  MarketplaceSearchController controller(WidgetTester tester) =>
      tester.widget<MarketplaceSearchPanel>(getPanel()).controller;

  Future<void> search(WidgetTester tester) async {
    await tester.enterText(field(), 'Cobalt');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'overlay searches both catalogues and scope only changes results',
    (tester) async {
      final requests = await openHome(tester);
      expect(getPanel(), findsOneWidget);
      expect(controller(tester).history, isEmpty);
      await search(tester);
      final queries = requests.where(
        (uri) => uri.queryParameters['q'] == 'Cobalt',
      );
      expect(queries.map((uri) => uri.queryParameters['section']).toSet(), {
        'cars',
        'parts',
      });
      expect(row(1), findsOneWidget);
      expect(row(101), findsOneWidget);
      expect(row(3), findsNothing);
      await tester.tap(find.byKey(const ValueKey('search-scope-parts')));
      await tester.pumpAndSettle();
      expect(row(1), findsNothing);
      expect(row(101), findsOneWidget);
      expect(tester.widget<TextField>(field()).controller!.text, 'Cobalt');
      await tester.tap(find.byKey(const ValueKey('search-scope-cars')));
      await tester.pumpAndSettle();
      expect(row(1), findsOneWidget);
      expect(row(101), findsNothing);
      await tester.tap(find.byTooltip('Очистить запрос'));
      await tester.pumpAndSettle();
      expect(controller(tester).query, '');
      expect(find.text('Популярное'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('favorites persist and results open the shared listing details', (
    tester,
  ) async {
    await openHome(tester);
    await search(tester);
    await tester.tap(find.byKey(const ValueKey('search-favorite-1')));
    await tester.pumpAndSettle();
    expect(controller(tester).favoriteIds, contains(1));
    expect(
      find.descendant(
        of: getPanel(),
        matching: find.byTooltip('Убрать из избранного'),
      ),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(of: row(1), matching: find.text('Chevrolet Cobalt 1')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ListingDetailsPage), findsOneWidget);
    expect(find.text('Автомобиль Cobalt'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(getPanel(), findsOneWidget);
    expect(tester.widget<TextField>(field()).controller!.text, 'Cobalt');
    await tester.tap(find.byTooltip('Закрыть поиск'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Поиск'));
    await tester.pumpAndSettle();
    expect(find.text('Недавние запросы'), findsOneWidget);
    expect(find.text('Cobalt'), findsOneWidget);
    expect(controller(tester).favoriteIds, contains(1));
    await tester.tap(find.text('Очистить'));
    await tester.pumpAndSettle();
    expect(controller(tester).history, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('all results expand and paginate without losing the query', (
    tester,
  ) async {
    final requests = await openHome(tester);
    await search(tester);
    final all = find.byKey(const ValueKey('search-all-results'));
    await tester.ensureVisible(all);
    await tester.tap(all);
    await tester.pumpAndSettle();
    expect(tester.widget<MarketplaceSearchPanel>(getPanel()).expanded, isTrue);
    expect(row(3), findsOneWidget);
    final more = find.byKey(const ValueKey('search-more-cars'));
    await tester.ensureVisible(more);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(row(4), findsOneWidget);
    expect(
      requests.any(
        (uri) =>
            uri.queryParameters['section'] == 'cars' &&
            uri.queryParameters['page'] == '2' &&
            uri.queryParameters['q'] == 'Cobalt',
      ),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('filter application preserves the open search and its query', (
    tester,
  ) async {
    await openHome(tester);
    await search(tester);
    await tester.tap(find.byTooltip('Фильтры').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('filter-category-parts')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('filter-apply')));
    await tester.pumpAndSettle();
    expect(getPanel(), findsOneWidget);
    expect(tester.widget<TextField>(field()).controller!.text, 'Cobalt');
    expect(controller(tester).scope, SearchScope.parts);
    expect(row(101), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'small phone keeps search above keyboard and back closes overlay',
    (tester) async {
      final requests = await openHome(
        tester,
        size: const Size(320, 568),
        showLiveListings: false,
      );
      expect(requests, isEmpty);
      expect(
        tester
            .widget<MarketplaceHomeSection>(find.byType(MarketplaceHomeSection))
            .listingsEnabled,
        isFalse,
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 230);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(tester.getRect(getPanel()).bottom, lessThanOrEqualTo(338));
      await search(tester);
      await controller(tester).submit();
      await tester.pumpAndSettle();
      expect(requests, isEmpty);
      expect(row(1), findsNothing);
      expect(row(101), findsNothing);
      expect(controller(tester).history.first.query, 'Cobalt');
      expect(tester.takeException(), isNull);
      expect(tester.getRect(field()).right, lessThanOrEqualTo(320));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(getPanel(), findsNothing);
      expect(find.byType(HomePage), findsOneWidget);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Поиск'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Корзина'));
      await tester.pumpAndSettle();
      expect(getPanel(), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
