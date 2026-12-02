import 'dart:convert';

import 'package:avto_market/data/public_cache.dart';
import 'package:avto_market/filters/market_filters.dart';
import 'package:avto_market/home/listing_activity_controller.dart';
import 'package:avto_market/home/marketplace_home.dart';
import 'package:avto_market/main.dart';
import 'package:avto_market/marketplace_api.dart';
import 'package:avto_market/screens/listings_section.dart';
import 'package:avto_market/screens/marketplace_search.dart';
import 'package:avto_market/settings/filter_store.dart';
import 'package:avto_market/settings/language_controller.dart';
import 'package:avto_market/widgets/category_switch.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'marketplace_cache_test.dart' show MemoryPublicStore;

Map<String, Object> _listing(int id) => {
  'id': id,
  'section': id == 1 ? 'cars' : 'parts',
  'title': id == 1 ? 'Chevrolet Cobalt' : 'Шины Cobalt R15',
  'price': id == 1 ? '138000000' : '550000',
  'currency': 'UZS',
  'city': 'Бухара',
  'images': [],
};

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  Future<List<Uri>> openApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final requests = <Uri>[];
    final api = MarketplaceApi(
      cache: PublicCache(store: MemoryPublicStore()),
      client: MockClient((request) async {
        requests.add(request.url);
        final id = int.tryParse(request.url.pathSegments.last);
        return http.Response(
          jsonEncode(
            id != null
                ? {'data': _listing(id)}
                : {
                    'data': [
                      _listing(
                        request.url.queryParameters['section'] == 'parts'
                            ? 2
                            : 1,
                      ),
                    ],
                    'meta': {'current_page': 1, 'last_page': 1},
                  },
          ),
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
        marketplaceApi: api,
        languageController: language,
        showLiveListings: true,
      ),
    );
    await tester.pumpAndSettle();
    return requests;
  }

  testWidgets('home category and region use API filters and persist together', (
    tester,
  ) async {
    final requests = await openApp(tester);
    await tester.tap(find.text('Автозапчасти'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-shortcut-body')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<CategorySwitch>(find.byType(CategorySwitch)).value,
      MarketCategory.parts,
    );
    final picker = find.byKey(const ValueKey('home-region-picker'));
    await tester.scrollUntilVisible(
      picker,
      180,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(picker);
    await tester.pumpAndSettle();
    final bukhara = find.byKey(const ValueKey('home-region-bukhara'));
    await tester.ensureVisible(bukhara);
    await tester.tap(bukhara);
    await tester.pumpAndSettle();
    expect(requests.last.queryParameters, containsPair('section', 'parts'));
    expect(
      requests.last.queryParameters,
      containsPair('part_category', 'body'),
    );
    expect(requests.last.queryParameters, containsPair('region', 'Buxoro'));
    final saved = await FilterStore().read();
    expect(saved.category, MarketCategory.parts);
    expect(saved.parts.partCategory, PartCategory.body);
    expect(saved.parts.region, 'bukhara');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'home and search share hearts and actual opened listing history',
    (tester) async {
      await openApp(tester);
      final favorite = find.byKey(const ValueKey('listing-favorite-1'));
      await tester.ensureVisible(favorite);
      await tester.tap(favorite);
      await tester.pumpAndSettle();
      expect(find.byType(ListingDetailsPage), findsNothing);
      final card = find.byKey(const ValueKey('listing-1'));
      final title = find.descendant(
        of: card,
        matching: find.text('Chevrolet Cobalt'),
      );
      await tester.ensureVisible(title);
      await tester.tap(title);
      await tester.pumpAndSettle();
      expect(find.byType(ListingDetailsPage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      final activity = ListingActivityController();
      addTearDown(activity.dispose);
      await activity.load();
      expect(activity.recent.map((entry) => entry.id), [1]);
      expect(
        tester
            .widget<MarketplaceHomeSection>(find.byType(MarketplaceHomeSection))
            .recent
            .map((entry) => entry.id),
        [1],
      );

      await tester.tap(find.byTooltip('Поиск'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('marketplace-search-field')),
        'Cobalt',
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      final search = tester.widget<MarketplaceSearchPanel>(
        find.byType(MarketplaceSearchPanel),
      );
      expect(search.controller.favoriteIds, contains(1));
      await tester.tap(find.byKey(const ValueKey('search-favorite-1')));
      await tester.pumpAndSettle();
      expect(search.controller.favoriteIds, isNot(contains(1)));
      await tester.tap(find.byTooltip('Закрыть поиск'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<MarketplaceHomeSection>(find.byType(MarketplaceHomeSection))
            .favoriteIds,
        isNot(contains(1)),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
