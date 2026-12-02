import 'dart:async';
import 'dart:convert';

import 'package:avto_market/commerce/commerce_api.dart';
import 'package:avto_market/data/public_cache.dart';
import 'package:avto_market/marketplace_api.dart';
import 'package:avto_market/seller/seller_api.dart';
import 'package:avto_market/seller/seller_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'live_chat_test.dart' show ChatTestSessionStore;
import 'marketplace_cache_test.dart' show MemoryPublicStore;

Map<String, dynamic> sellerFixture({
  bool private = false,
  int reviewCount = 0,
}) => {
  'id': private ? 9 : 11,
  'kind': private ? 'private' : 'business',
  'type': private ? 'private' : 'shop',
  'name': private ? 'Rustam' : 'Original Parts',
  'description': 'Seller description',
  'city': 'Tashkent',
  'address': private ? null : 'Published shop address',
  'phone': null,
  'branches': [],
  'listing_count': 2,
  'review_count': reviewCount,
  'rating_average': reviewCount == 0 ? null : 4.0,
  'can_receive_reviews': !private,
};

Map<String, dynamic> sellerListingFixture(int id) => {
  'id': id,
  'title': 'Headlight $id',
  'price': '780000.00',
  'currency': 'UZS',
  'city': 'Tashkent',
  'section': 'parts',
  'images': [],
};

Map<String, dynamic> sellerReviewFixture(int id) => {
  'id': id,
  'rating': 4,
  'comment': 'Fits my car.',
  'author_name': 'Rustam K.',
  'verified_purchase': true,
  'created_at': '2026-12-02T10:00:00Z',
};

Map<String, dynamic> sellerEligibilityFixture({bool eligible = true}) => {
  'can_review': eligible,
  'reason': eligible ? null : 'verified_purchase_required',
  'orders': eligible
      ? [
          {
            'id': 70,
            'created_at': '2026-12-01T10:00:00Z',
            'titles': ['Headlight 42'],
          },
        ]
      : [],
};

http.Response sellerJson(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

class SellerHarness {
  SellerHarness._(this.publicApi, this.commerceApi, this.controller);
  final MarketplaceApi publicApi;
  final CommerceApi commerceApi;
  final SellerProfileController controller;

  static Future<SellerHarness> create({
    bool authenticated = false,
    bool private = false,
    Future<http.Response> Function(http.Request)? publicHandler,
    Future<http.Response> Function(http.Request)? privateHandler,
  }) async {
    final publicApi = MarketplaceApi(
      baseUrl: 'https://market.example/api/v1',
      cache: PublicCache(store: MemoryPublicStore()),
      client: MockClient((request) async {
        expect(request.headers.containsKey('Authorization'), false);
        if (publicHandler != null) return publicHandler(request);
        if (request.url.path.endsWith('/listings')) {
          return sellerJson({
            'data': [sellerListingFixture(42), sellerListingFixture(43)],
            'meta': {'current_page': 1, 'last_page': 1},
          });
        }
        if (request.url.path.endsWith('/reviews')) {
          return sellerJson({
            'data': [],
            'meta': {'current_page': 1, 'last_page': 1},
            'summary': {'review_count': 0, 'rating_average': null},
          });
        }
        return sellerJson({'data': sellerFixture(private: private)});
      }),
    );
    final commerce = CommerceApi(
      baseUrl: 'https://market.example/api/v1',
      sessionStore: ChatTestSessionStore(),
      client: MockClient((request) async {
        if (request.url.path.endsWith('/auth/login')) {
          return sellerJson({
            'token': 'seller-test-token',
            'user': {'id': 8, 'name': 'Buyer', 'email': 'buyer@example.com'},
          });
        }
        if (request.url.path.endsWith('/auth/logout')) {
          return sellerJson({'message': 'OK'});
        }
        expect(request.headers['Authorization'], 'Bearer seller-test-token');
        if (privateHandler != null) return privateHandler(request);
        return sellerJson({
          'data': sellerEligibilityFixture(eligible: !private),
        });
      }),
    );
    if (authenticated) {
      await commerce.login(email: 'buyer@example.com', password: 'password');
    }
    return SellerHarness._(
      publicApi,
      commerce,
      SellerProfileController(
        api: SellerApi(api: publicApi),
        commerceApi: commerce,
        kind: private ? 'private' : 'business',
        sellerId: private ? 9 : 11,
      ),
    );
  }

  void dispose() {
    controller.dispose();
    publicApi.close();
    commerceApi.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'public seller page loads actual shop listings and an honest empty rating',
    () async {
      var privateCalls = 0;
      final app = await SellerHarness.create(
        privateHandler: (request) async {
          privateCalls++;
          return sellerJson({});
        },
      );
      addTearDown(app.dispose);
      await app.controller.load();
      expect(app.controller.profile!.name, 'Original Parts');
      expect(app.controller.profile!.address, 'Published shop address');
      expect(app.controller.profile!.ratingAverage, isNull);
      expect(app.controller.reviews.items, isEmpty);
      expect(app.controller.listings.items.map((item) => item.id), [42, 43]);
      expect(privateCalls, 0);
      expect(app.controller.canWriteReview, false);
    },
  );

  test(
    'listing pagination retry preserves loaded page and deduplicates overlap',
    () async {
      var fail = true;
      final app = await SellerHarness.create(
        publicHandler: (request) async {
          final page = int.parse(request.url.queryParameters['page'] ?? '1');
          if (page == 2 && fail) {
            return sellerJson({'message': 'Temporary failure'}, 503);
          }
          return sellerJson({
            'data': (page == 1 ? [42, 43] : [43, 44])
                .map(sellerListingFixture)
                .toList(),
            'meta': {'current_page': page, 'last_page': 2},
          });
        },
      );
      addTearDown(app.dispose);
      await app.controller.loadListings();
      await app.controller.loadListings(more: true);
      expect(app.controller.listings.items.map((item) => item.id), [42, 43]);
      expect(app.controller.listings.page, 1);
      expect(app.controller.listings.error, isNotNull);
      fail = false;
      await app.controller.loadListings(more: true);
      expect(app.controller.listings.items.map((item) => item.id), [
        42,
        43,
        44,
      ]);
      expect(app.controller.listings.hasMore, false);
    },
  );

  test(
    'review form accepts only server-confirmed eligible completed order',
    () async {
      var posts = 0, saved = false;
      final app = await SellerHarness.create(
        authenticated: true,
        privateHandler: (request) async {
          if (request.method == 'POST') {
            posts++;
            saved = true;
            expect(jsonDecode(request.body), {
              'order_id': 70,
              'rating': 4,
              'comment': 'Fits my car.',
            });
            return sellerJson({'data': sellerReviewFixture(8)}, 201);
          }
          return sellerJson({
            'data': sellerEligibilityFixture(eligible: !saved),
          });
        },
        publicHandler: (request) async {
          if (request.url.path.endsWith('/reviews')) {
            return sellerJson({
              'data': saved ? [sellerReviewFixture(8)] : [],
              'meta': {'current_page': 1, 'last_page': 1},
            });
          }
          return sellerJson({
            'data': sellerFixture(reviewCount: saved ? 1 : 0),
          });
        },
      );
      addTearDown(app.dispose);
      await app.controller.loadEligibility();
      expect(
        await app.controller.submitReview(
          orderId: 999,
          rating: 4,
          comment: 'Other order',
        ),
        false,
      );
      expect(
        await app.controller.submitReview(
          orderId: 70,
          rating: 0,
          comment: 'No stars',
        ),
        false,
      );
      expect(
        await app.controller.submitReview(orderId: 70, rating: 4, comment: ' '),
        false,
      );
      expect(posts, 0);
      expect(
        await app.controller.submitReview(
          orderId: 70,
          rating: 4,
          comment: ' Fits my car. ',
        ),
        true,
      );
      expect(posts, 1);
      expect(app.controller.profile!.reviewCount, 1);
      expect(app.controller.reviews.items.single.verifiedPurchase, true);
      expect(app.controller.canWriteReview, false);
    },
  );

  test('a failed submit never adds a pretend review or rating', () async {
    final app = await SellerHarness.create(
      authenticated: true,
      privateHandler: (request) async {
        if (request.method == 'POST') {
          return sellerJson({'message': 'Unavailable'}, 503);
        }
        return sellerJson({'data': sellerEligibilityFixture()});
      },
    );
    addTearDown(app.dispose);
    await app.controller.load();
    expect(
      await app.controller.submitReview(
        orderId: 70,
        rating: 5,
        comment: 'Good',
      ),
      false,
    );
    expect(app.controller.reviewError, isA<CommerceException>());
    expect(app.controller.profile!.reviewCount, 0);
    expect(app.controller.reviews.items, isEmpty);
    expect(app.controller.canWriteReview, true);
  });

  test(
    'account change ignores outstanding eligibility and clears purchase IDs',
    () async {
      final delayed = Completer<http.Response>();
      final app = await SellerHarness.create(
        authenticated: true,
        privateHandler: (_) => delayed.future,
      );
      addTearDown(app.dispose);
      final loading = app.controller.loadEligibility();
      await app.commerceApi.logout();
      delayed.complete(sellerJson({'data': sellerEligibilityFixture()}));
      await loading;
      expect(app.controller.eligibility, isNull);
      expect(app.controller.canWriteReview, false);
      expect(app.controller.loadingEligibility, false);
    },
  );

  test(
    'server removal clears previously loaded profile and public items',
    () async {
      var removed = false;
      final app = await SellerHarness.create(
        publicHandler: (request) async {
          if (removed) return sellerJson({'message': 'Not found'}, 404);
          if (request.url.path.endsWith('/listings')) {
            return sellerJson({
              'data': [sellerListingFixture(42)],
              'meta': {'current_page': 1, 'last_page': 1},
            });
          }
          return sellerJson({'data': sellerFixture()});
        },
      );
      addTearDown(app.dispose);
      await app.controller.loadProfile();
      await app.controller.loadListings();
      removed = true;
      await app.controller.loadProfile(refresh: true);
      expect(app.controller.profile, isNull);
      expect(app.controller.listings.items, isEmpty);
      expect(app.controller.profileError, isA<MarketplaceException>());
    },
  );

  test(
    'unverified or malformed reviews never enter the public review list',
    () async {
      final app = await SellerHarness.create(
        publicHandler: (request) async => sellerJson({
          'data': [
            {...sellerReviewFixture(3), 'verified_purchase': false},
          ],
          'meta': {'current_page': 1, 'last_page': 1},
        }),
      );
      addTearDown(app.dispose);
      await app.controller.loadReviews();
      expect(app.controller.reviews.items, isEmpty);
      expect(app.controller.reviews.error, isNotNull);
    },
  );

  test(
    'private seller exposes no personal address or unearned review form',
    () async {
      final app = await SellerHarness.create(
        private: true,
        authenticated: true,
      );
      addTearDown(app.dispose);
      await app.controller.load();
      expect(app.controller.profile!.kind, 'private');
      expect(app.controller.profile!.phone, isNull);
      expect(app.controller.profile!.address, isNull);
      expect(app.controller.canWriteReview, false);
    },
  );
}
