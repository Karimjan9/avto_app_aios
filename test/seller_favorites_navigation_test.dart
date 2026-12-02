import 'package:avto_market/commerce/commerce_api.dart';
import 'package:avto_market/data/public_cache.dart';
import 'package:avto_market/main.dart';
import 'package:avto_market/marketplace_api.dart';
import 'package:avto_market/screens/commerce_account.dart';
import 'package:avto_market/screens/favorites_page.dart';
import 'package:avto_market/screens/marketplace_search.dart';
import 'package:avto_market/screens/seller_profile.dart';
import 'package:avto_market/search/search_favorites_store.dart';
import 'package:avto_market/settings/language_controller.dart';
import 'package:avto_market/widgets/floating_navigation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'live_chat_test.dart' show ChatTestSessionStore, chatJson;
import 'marketplace_cache_test.dart' show MemoryPublicStore;

Map<String, dynamic> _listing(int id, {bool shop = false}) => {
  'id': id,
  'title': id == 1 ? 'Chevrolet Cobalt' : 'Фара Cobalt',
  'section': id == 1 ? 'cars' : 'parts',
  'status': 'published',
  'price': id == 1 ? '138000000' : '780000',
  'currency': 'UZS',
  'city': 'Ташкент',
  'seller': {'id': 12, 'name': 'Реальный продавец'},
  if (shop) 'business_id': 3,
  if (shop) 'business': {'name': 'Cobalt Parts'},
  'images': [],
};

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  Future<List<Uri>> mount(WidgetTester tester, {bool shop = false}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final requests = <Uri>[];
    final api = MarketplaceApi(
      baseUrl: 'https://market.example/api/v1',
      cache: PublicCache(store: MemoryPublicStore()),
      client: MockClient((request) async {
        requests.add(request.url);
        expect(request.headers.containsKey('Authorization'), isFalse);
        final path = request.url.path;
        if (path.contains('/sellers/')) {
          if (path.endsWith('/reviews')) {
            return chatJson({
              'data': [],
              'meta': {'current_page': 1, 'last_page': 1},
              'summary': {'review_count': 0, 'rating_average': null},
            });
          }
          if (path.endsWith('/listings')) {
            return chatJson({
              'data': [_listing(1, shop: shop)],
              'meta': {'current_page': 1, 'last_page': 1},
            });
          }
          return chatJson({
            'data': {
              'id': shop ? 3 : 12,
              'kind': shop ? 'business' : 'private',
              'type': shop ? 'shop' : 'private',
              'name': shop ? 'Cobalt Parts' : 'Реальный продавец',
              'description': '',
              'city': 'Ташкент',
              'address': shop ? 'Улица Навои, 10' : null,
              'branches': [],
              'listing_count': 1,
              'review_count': 0,
              'rating_average': null,
              'can_receive_reviews': shop,
            },
          });
        }
        if (path.endsWith('/listings/1')) {
          return chatJson({'data': _listing(1, shop: shop)});
        }
        if (path.endsWith('/listings/2')) {
          return chatJson({'data': _listing(2, shop: shop)});
        }
        return chatJson({
          'data': [
            _listing(
              request.url.queryParameters['section'] == 'parts' ? 2 : 1,
              shop: shop,
            ),
          ],
          'meta': {'current_page': 1, 'last_page': 1, 'total': 1},
        });
      }),
    );
    final commerce = CommerceApi(
      baseUrl: 'https://market.example/api/v1',
      sessionStore: ChatTestSessionStore(),
      client: MockClient(
        (_) async => throw StateError('Guest sent a private request'),
      ),
    );
    addTearDown(api.close);
    addTearDown(commerce.dispose);
    await DeviceLanguageStore().writeCode('ru');
    final language = LanguageController(DeviceLanguageStore());
    addTearDown(language.dispose);
    await tester.pumpWidget(
      MainApp(
        showLiveListings: true,
        marketplaceApi: api,
        commerceApi: commerce,
        languageController: language,
      ),
    );
    await tester.pumpAndSettle();
    return requests;
  }

  Future<void> search(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Поиск'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('marketplace-search-field')),
      'Cobalt',
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }

  Future<void> navigate(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byType(FloatingNavigation),
        matching: find.text(label),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'search hearts appear in guest profile and removals return to search',
    (tester) async {
      await mount(tester);
      await search(tester);
      await tester.tap(find.byKey(const ValueKey('search-favorite-1')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('search-favorite-2')),
      );
      await tester.tap(find.byKey(const ValueKey('search-favorite-2')));
      await tester.pumpAndSettle();
      await navigate(tester, 'Профиль');
      expect(
        tester
            .widget<CommerceAccountSection>(find.byType(CommerceAccountSection))
            .favoriteCount,
        2,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('account-favorites')),
      );
      await tester.tap(find.byKey(const ValueKey('account-favorites')));
      await tester.pumpAndSettle();
      expect(find.byType(FavoritesPage), findsOneWidget);
      expect(find.text('Chevrolet Cobalt'), findsOneWidget);
      expect(find.text('Фара Cobalt'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('favorite-remove-1')));
      await tester.pumpAndSettle();
      expect(find.text('Chevrolet Cobalt'), findsNothing);
      expect(await PreferencesSearchFavoritesStore().read(), {2});
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<CommerceAccountSection>(find.byType(CommerceAccountSection))
            .favoriteCount,
        1,
      );
      await navigate(tester, 'Главная');
      await search(tester);
      final panel = tester.widget<MarketplaceSearchPanel>(
        find.byType(MarketplaceSearchPanel),
      );
      expect(panel.controller.favoriteIds, {2});
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final shop in [false, true]) {
    testWidgets(
      'detail opens ${shop ? 'business' : 'private'} identity and its public listings',
      (tester) async {
        final requests = await mount(tester, shop: shop);
        await search(tester);
        await tester.tap(find.byKey(const ValueKey('search-listing-1')));
        await tester.pumpAndSettle();
        final seller = find.byKey(const ValueKey('listing-seller-profile'));
        await tester.scrollUntilVisible(
          seller,
          200,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.tap(seller);
        await tester.pumpAndSettle();
        expect(find.byType(SellerProfilePage), findsOneWidget);
        final identity = shop ? 'business/3' : 'private/12';
        expect(
          requests.any((uri) => uri.path.endsWith('/sellers/$identity')),
          isTrue,
        );
        expect(
          requests.any(
            (uri) => uri.path.endsWith('/sellers/$identity/listings'),
          ),
          isTrue,
        );
        expect(
          requests.any(
            (uri) => uri.path.endsWith('/sellers/$identity/reviews'),
          ),
          isTrue,
        );
        expect(
          find.text(shop ? 'Cobalt Parts' : 'Реальный продавец'),
          findsWidgets,
        );
        if (shop) expect(find.textContaining('Улица Навои, 10'), findsWidgets);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
