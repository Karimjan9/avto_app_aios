import 'package:avto_market/screens/seller_profile.dart';
import 'package:avto_market/search/marketplace_search_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'seller_profile_test.dart'
    show
        SellerHarness,
        sellerJson,
        sellerFixture,
        sellerReviewFixture,
        sellerListingFixture,
        sellerEligibilityFixture;

class _SellerFavorites implements SearchFavoritesStore {
  Set<int> ids = {};
  @override
  Future<Set<int>> read() async => ids;
  @override
  Future<void> write(Set<int> ids) async {
    this.ids = {...ids};
  }
}

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  testWidgets(
    '320px seller cards open real listings and share marketplace favorites',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final app = await SellerHarness.create();
      addTearDown(app.dispose);
      final favorites = MarketplaceSearchController(
        api: app.publicApi,
        favoritesStore: _SellerFavorites(),
      );
      addTearDown(favorites.dispose);
      var opened = 0;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
          home: SellerProfilePage(
            controller: app.controller,
            favorites: favorites,
            ensureAuthenticated: () async => false,
            onOpenListing: (listing) {
              opened = listing.id;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Original Parts'), findsOneWidget);
      expect(find.text('Published shop address'), findsOneWidget);
      expect(find.text('No reviews yet'), findsOneWidget);
      expect(find.text('4.8'), findsNothing);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('seller-favorite-42')),
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('seller-favorite-42')));
      await tester.pumpAndSettle();
      expect(favorites.favoriteIds, contains(42));
      expect(opened, 0);
      await tester.ensureVisible(find.text('Headlight 42'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Headlight 42'));
      expect(opened, 42);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'only API verified reviews show buyer badge; signed-out seller page offers login',
    (tester) async {
      final app = await SellerHarness.create(
        publicHandler: (request) async {
          if (request.url.path.endsWith('/reviews')) {
            return sellerJson({
              'data': [sellerReviewFixture(2)],
              'meta': {'current_page': 1, 'last_page': 1},
            });
          }
          if (request.url.path.endsWith('/listings')) {
            return sellerJson({
              'data': [sellerListingFixture(42)],
              'meta': {'current_page': 1, 'last_page': 1},
            });
          }
          return sellerJson({'data': sellerFixture(reviewCount: 1)});
        },
      );
      addTearDown(app.dispose);
      var logins = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: SellerProfilePage(
            controller: app.controller,
            ensureAuthenticated: () async {
              logins++;
              return false;
            },
            onOpenListing: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('seller-reviews-tab')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Sign in'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      expect(logins, 1);
      await tester.scrollUntilVisible(
        find.text('Verified purchase'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Verified purchase'), findsOneWidget);
      expect(find.text('Rustam K.'), findsOneWidget);
      expect(find.byKey(const ValueKey('seller-write-review')), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'eligible review form survives failed request and fits above narrow keyboard',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      var posts = 0;
      final app = await SellerHarness.create(
        authenticated: true,
        privateHandler: (request) async {
          if (request.method == 'POST') {
            posts++;
            return sellerJson({'message': 'Unavailable'}, 503);
          }
          return sellerJson({'data': sellerEligibilityFixture()});
        },
      );
      addTearDown(app.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: SellerProfilePage(
            controller: app.controller,
            ensureAuthenticated: () async => true,
            onOpenListing: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('seller-reviews-tab')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('seller-write-review')),
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('seller-write-review')));
      await tester.pumpAndSettle();
      expect(find.textContaining('№70'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('seller-review-rating-4')));
      await tester.enterText(
        find.byKey(const ValueKey('seller-review-comment')),
        'Fits my car.',
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 230);
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('seller-review-submit')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('seller-review-submit')));
      await tester.pumpAndSettle();
      expect(posts, 1);
      expect(
        find.text('Your review was not saved. Please try again.'),
        findsOneWidget,
      );
      expect(find.text('Fits my car.'), findsOneWidget);
      expect(app.controller.reviews.items, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
