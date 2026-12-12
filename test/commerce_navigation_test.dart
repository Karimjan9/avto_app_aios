import 'dart:convert';

import 'package:avto_market/commerce/commerce_api.dart';
import 'package:avto_market/data/public_cache.dart';
import 'package:avto_market/main.dart';
import 'package:avto_market/marketplace_api.dart';
import 'package:avto_market/screens/chat_section.dart';
import 'package:avto_market/screens/commerce_account.dart';
import 'package:avto_market/screens/live_cart.dart';
import 'package:avto_market/screens/live_chat_conversation.dart';
import 'package:avto_market/screens/listings_section.dart';
import 'package:avto_market/settings/language_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'live_chat_test.dart'
    show ChatTestSessionStore, chatJson, chatTestThread;
import 'marketplace_cache_test.dart' show MemoryPublicStore;

Map<String, dynamic> product({bool parts = false, int sellerId = 12}) => {
  'id': 42,
  'title': parts ? 'Cobalt headlight' : 'Chevrolet Cobalt',
  'section': parts ? 'parts' : 'cars',
  'status': 'published',
  'price': parts ? '780000' : '138000000',
  'currency': 'UZS',
  'city': 'Tashkent',
  'seller': {'id': sellerId, 'name': 'Actual seller'},
  'business_id': parts ? 3 : null,
  'business_branch_id': parts ? 5 : null,
  'details': {
    'stock_quantity': 6,
    'delivery_available': true,
    'pickup_available': true,
  },
  'images': [],
};

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  Future<void> mount(
    WidgetTester tester, {
    required Map<String, dynamic> listing,
    required CommerceApi commerce,
    bool app = false,
    bool previewChats = false,
    Future<bool> Function(Listing)? add,
    Future<void> Function(Listing)? contact,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = MarketplaceApi(
      baseUrl: 'https://market.example/api/v1',
      cache: PublicCache(store: MemoryPublicStore()),
      client: MockClient(
        (request) async => chatJson(
          request.url.path.endsWith('/42')
              ? {'data': listing}
              : {
                  'data': [listing],
                  'meta': {'current_page': 1, 'last_page': 1},
                },
        ),
      ),
    );
    addTearDown(api.close);
    await DeviceLanguageStore().writeCode('en');
    final settings = LanguageController(DeviceLanguageStore());
    addTearDown(settings.dispose);
    if (app) {
      await tester.pumpWidget(
        MainApp(
          showLiveListings: true,
          previewChats: previewChats,
          marketplaceApi: api,
          commerceApi: commerce,
          languageController: settings,
        ),
      );
    } else {
      await settings.load();
      await tester.pumpWidget(
        LanguageScope(
          controller: settings,
          child: MaterialApp(
            home: ListingDetailsPage(
              api: api,
              id: 42,
              account: commerce,
              onContactSeller: contact ?? (_) async {},
              onAddToCart: add ?? (_) async => true,
            ),
          ),
        ),
      );
    }
    await tester.pumpAndSettle();
  }

  testWidgets('preview inbox opens and sends locally with live listings', (
    tester,
  ) async {
    final requests = <http.Request>[];
    final commerce = CommerceApi(
      baseUrl: 'https://market.example/api/v1',
      sessionStore: ChatTestSessionStore(),
      client: MockClient((request) async {
        requests.add(request);
        return chatJson({'data': []});
      }),
    );
    addTearDown(commerce.dispose);
    await mount(
      tester,
      listing: product(),
      commerce: commerce,
      app: true,
      previewChats: true,
    );

    await tester.tap(find.widgetWithText(TextButton, 'Chats'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pinned-chat-cobalt')));
    await tester.pumpAndSettle();
    expect(find.byType(ChatConversationPage), findsOneWidget);
    expect(find.byType(CommerceLoginPage), findsNothing);

    const message = 'Preview message';
    await tester.enterText(
      find.byKey(const ValueKey('message-input')),
      message,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('send-message')));
    await tester.pumpAndSettle();
    expect(find.text(message), findsOneWidget);
    expect(requests, isEmpty);
  });

  testWidgets('car detail signs in and opens the listing seller conversation', (
    tester,
  ) async {
    final requests = <http.Request>[];
    final commerce = CommerceApi(
      baseUrl: 'https://market.example/api/v1',
      sessionStore: ChatTestSessionStore(),
      client: MockClient((request) async {
        requests.add(request);
        final path = request.url.path;
        if (path.endsWith('/auth/login')) {
          return chatJson({
            'token': 'buyer-token',
            'user': {'id': 9, 'name': 'Buyer', 'email': 'buyer@example.com'},
          });
        }
        expect(request.headers['Authorization'], 'Bearer buyer-token');
        if (path.endsWith('/me/conversations') && request.method == 'POST') {
          expect(jsonDecode(request.body), {'listing_id': 42});
          return chatJson({
            'data': {...chatTestThread(), 'listing': product()},
          });
        }
        if (path.endsWith('/messages')) {
          return chatJson({
            'data': [],
            'meta': {'has_more': false},
            'conversation': {...chatTestThread(), 'listing': product()},
          });
        }
        return chatJson({
          'data': [],
          'meta': {'current_page': 1, 'last_page': 1},
        });
      }),
    );
    addTearDown(commerce.dispose);
    await mount(tester, listing: product(), commerce: commerce, app: true);
    final card = find.byKey(const ValueKey('listing-42'));
    await tester.ensureVisible(card);
    await tester.tap(
      find.descendant(of: card, matching: find.text('Chevrolet Cobalt')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ListingDetailsPage), findsOneWidget);
    expect(find.byKey(const ValueKey('listing-add-to-cart')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('listing-contact-seller')));
    await tester.pumpAndSettle();
    expect(find.byType(CommerceLoginPage), findsOneWidget);
    expect(requests, isEmpty);
    await tester.enterText(
      find.byKey(const ValueKey('account-email')),
      'buyer@example.com',
    );
    await tester.enterText(
      find.byKey(const ValueKey('account-password')),
      'password123',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('account-submit')));
    await tester.tap(find.byKey(const ValueKey('account-submit')));
    await tester.pumpAndSettle();
    expect(find.byType(LiveChatConversationPage), findsOneWidget);
    expect(find.text('Actual seller'), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('parts from detail enter the real cart and keep their seller', (
    tester,
  ) async {
    final commerce = CommerceApi(
      baseUrl: 'https://market.example/api/v1',
      sessionStore: ChatTestSessionStore(),
      client: MockClient((_) async => chatJson({})),
    );
    addTearDown(commerce.dispose);
    await mount(
      tester,
      listing: product(parts: true),
      commerce: commerce,
      app: true,
    );
    await tester.tap(find.text('Parts'));
    await tester.pumpAndSettle();
    final card = find.byKey(const ValueKey('listing-42'));
    await tester.scrollUntilVisible(
      card,
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(
      find.descendant(of: card, matching: find.text('Cobalt headlight')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('listing-add-to-cart')));
    await tester.pumpAndSettle();
    expect(find.text('Added to cart'), findsOneWidget);
    await tester.tap(find.text('Open cart'));
    await tester.pumpAndSettle();
    final cart = tester.widget<LiveCartSection>(find.byType(LiveCartSection));
    expect(cart.controller.count, 1);
    expect(cart.controller.lines.single.listing.sellerId, 12);
    expect(find.text('Cobalt headlight'), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('own listings cannot be ordered or contacted', (tester) async {
    final commerce = CommerceApi(
      baseUrl: 'https://market.example/api/v1',
      sessionStore: ChatTestSessionStore(),
      client: MockClient(
        (_) async => chatJson({
          'token': 'own-token',
          'user': {'id': 12, 'name': 'Seller'},
        }),
      ),
    );
    addTearDown(commerce.dispose);
    await commerce.login(email: 'seller@example.com', password: 'password123');
    await mount(tester, listing: product(parts: true), commerce: commerce);
    expect(find.byKey(const ValueKey('listing-add-to-cart')), findsNothing);
    expect(
      tester
          .widget<OutlinedButton>(
            find.byKey(const ValueKey('listing-contact-seller')),
          )
          .onPressed,
      isNull,
    );
    expect(find.text('This is your listing'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
