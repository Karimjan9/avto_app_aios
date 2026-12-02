import 'dart:convert';

import 'package:avto_market/data/public_cache.dart';
import 'package:avto_market/filters/market_filters.dart';
import 'package:avto_market/l10n/app_language.dart';
import 'package:avto_market/marketplace_api.dart';
import 'package:avto_market/screens/listings_section.dart';
import 'package:avto_market/settings/language_controller.dart';
import 'package:avto_market/widgets/category_switch.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'marketplace_cache_test.dart' show MemoryPublicStore;

Map<String, dynamic> listing(int id) => {
  'id': id,
  'title': 'Chevrolet Cobalt $id',
  'price': '138000000.00',
  'currency': 'UZS',
  'city': 'Tashkent',
  'section': 'cars',
  'images': [],
};

void main() {
  late MarketplaceApi api;
  late LanguageController language;
  late List<Uri> requests;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    requests = [];
    api = MarketplaceApi(
      cache: PublicCache(store: MemoryPublicStore()),
      client: MockClient((request) async {
        requests.add(request.url);
        return http.Response(
          jsonEncode({
            'data': [listing(1), listing(2)],
            'meta': {'current_page': 1, 'last_page': 1},
          }),
          200,
        );
      }),
    );
    language = LanguageController(DeviceLanguageStore())
      ..language = AppLanguage.english;
  });

  tearDown(() {
    api.close();
    language.dispose();
  });

  Widget page(Widget child, {double textScale = 1}) => LanguageScope(
    controller: language,
    child: MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(body: child),
    ),
  );

  testWidgets(
    'preview makes no requests and shortcuts work across categories',
    (tester) async {
      PartCategory? category;
      var filters = const MarketFilters();
      Widget catalog() => page(
        ListingsSection(
          api: api,
          filters: filters,
          listingsEnabled: false,
          onPartCategoryChanged: (value) => category = value,
        ),
      );
      await tester.pumpWidget(catalog());
      await tester.pumpAndSettle();
      expect(requests, isEmpty);
      for (final name in ['engine', 'body', 'tyres', 'electrics']) {
        expect(find.byKey(ValueKey('home-category-$name')), findsOneWidget);
      }
      await tester.tap(find.byKey(const ValueKey('home-category-tyres')));
      expect(category, PartCategory.tyres);
      filters = const MarketFilters(
        category: MarketCategory.parts,
        parts: PartsFilters(partCategory: PartCategory.tyres),
      );
      await tester.pumpWidget(catalog());
      await tester.tap(find.byKey(const ValueKey('home-category-tyres')));
      expect(category, PartCategory.all);
      expect(requests, isEmpty);
      expect(find.byKey(const ValueKey('home-recent-listings')), findsNothing);
    },
  );

  testWidgets(
    'region picker supports a concrete region and clearing selection',
    (tester) async {
      final selections = <String?>[];
      await tester.pumpWidget(
        page(
          ListingsSection(
            api: api,
            filters: const MarketFilters(
              cars: CarsFilters(region: 'tashkent_city'),
            ),
            listingsEnabled: false,
            onRegionChanged: selections.add,
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('home-region-picker')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home-region-bukhara')));
      await tester.pumpAndSettle();
      expect(selections, ['bukhara']);
      await tester.tap(find.byKey(const ValueKey('home-region-picker')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home-region-all')));
      await tester.pumpAndSettle();
      expect(selections, ['bukhara', null]);
      expect(requests, isEmpty);
    },
  );

  testWidgets(
    'catalog cards expose real price location and independent hearts',
    (tester) async {
      final opened = <int>[];
      final favorites = <int>[];
      await tester.pumpWidget(
        page(
          ListingsSection(
            api: api,
            filters: const MarketFilters(),
            favoriteIds: const {1},
            onOpenListing: (item) => opened.add(item.id),
            onToggleFavorite: (item) => favorites.add(item.id),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('listing-1')));
      await tester.pumpAndSettle();
      expect(find.text('138 000 000 UZS'), findsNWidgets(2));
      expect(find.text('Tashkent'), findsNWidgets(2));
      final heart = find.byKey(const ValueKey('listing-favorite-1'));
      expect(tester.getSize(heart).width, greaterThanOrEqualTo(44));
      expect(tester.getSize(heart).height, greaterThanOrEqualTo(44));
      await tester.tap(heart);
      expect(favorites, [1]);
      expect(opened, isEmpty);
      await tester.tap(find.text('Chevrolet Cobalt 1'));
      expect(opened, [1]);
      expect(requests.single.queryParameters['section'], 'cars');
    },
  );

  testWidgets('recent cards and grid fit narrow screens with enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final opened = <int>[];
    final favorites = <int>[];
    await tester.pumpWidget(
      page(
        ListingsSection(
          api: api,
          filters: const MarketFilters(),
          recent: [Listing.fromJson(listing(3), api.baseUri)],
          onOpenListing: (item) => opened.add(item.id),
          onToggleFavorite: (item) => favorites.add(item.id),
        ),
        textScale: 1.7,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byKey(const ValueKey('recent-favorite-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('recent-favorite-3')));
    expect(favorites, [3]);
    expect(opened, isEmpty);
    await tester.ensureVisible(find.text('Chevrolet Cobalt 3'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chevrolet Cobalt 3'));
    expect(opened, [3]);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('listing-1')),
      250,
      scrollable: find
          .descendant(
            of: find.byKey(const PageStorageKey('marketplace-listings')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('138 000 000 UZS'), findsWidgets);
  });
}
