import 'package:avto_market/commerce/chat_controller.dart';
import 'package:avto_market/commerce/chat_models.dart';
import 'package:avto_market/main.dart';
import 'package:avto_market/screens/seller_profile.dart';
import 'package:avto_market/seller/seller_api.dart';
import 'package:avto_market/seller/seller_phone.dart';
import 'package:avto_market/settings/language_controller.dart';
import 'package:avto_market/widgets/chat_phone_button.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'live_chat_test.dart' show chatTestThread, chatTestListing;
import 'seller_profile_test.dart'
    show SellerHarness, sellerFixture, sellerJson, sellerListingFixture;

void main() {
  const launcher = MethodChannel('plugins.flutter.io/url_launcher');
  final callButton = find.byKey(const ValueKey('chat-call-seller'));
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );
  for (final shop in [false, true]) {
    final identity = shop ? 'business/11' : 'private/9';
    testWidgets('live inbox opens $identity and skips the chat listing', (
      tester,
    ) async {
      final launches = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(launcher, (
        call,
      ) async {
        launches.add(call);
        return true;
      });
      final thread = {
        ...chatTestThread(),
        'seller': {'id': 9, 'name': 'Rustam'},
        'other_user': {'id': 9, 'name': 'Rustam'},
        'unread_count': 0,
      };
      final app = await SellerHarness.create(
        authenticated: true,
        publicHandler: (request) async {
          final path = request.url.path;
          if (path.endsWith('/listings/42')) {
            return sellerJson({
              'data': {
                ...sellerListingFixture(42),
                'seller': thread['seller'],
                if (!shop) 'contact_phone': '+998 (90) 123-45-67',
                if (shop) 'business_id': 11,
              },
            });
          }
          if (path.endsWith('/sellers/$identity')) {
            return sellerJson({
              'data': {
                ...sellerFixture(private: !shop),
                if (shop) 'phone': '+998 91 234 56 78',
              },
            });
          }
          return sellerJson({
            'data': [
              if (path.endsWith('/sellers/$identity/listings')) ...[
                sellerListingFixture(42),
                sellerListingFixture(43),
              ],
            ],
            'meta': {'current_page': 1, 'last_page': 1},
          });
        },
        privateHandler: (request) async {
          final path = request.url.path;
          if (path.endsWith('/stream')) return sellerJson({}, 503);
          if (path.endsWith('/me/conversations')) {
            return sellerJson({
              'data': [thread],
            });
          }
          return sellerJson({
            'data': [],
            'meta': {'has_more': false},
            'conversation': thread,
          });
        },
      );
      addTearDown(app.dispose);
      await DeviceLanguageStore().writeCode('en');
      final language = LanguageController(DeviceLanguageStore());
      addTearDown(language.dispose);
      await tester.pumpWidget(
        MainApp(
          showLiveListings: true,
          marketplaceApi: app.publicApi,
          commerceApi: app.commerceApi,
          languageController: language,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Chats'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('live-thread-7')));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.phone_outlined), findsOneWidget);
      expect(
        tester.getCenter(callButton).dx,
        lessThan(tester.getCenter(find.text('Rustam')).dx),
      );
      await tester.tap(callButton);
      await tester.pumpAndSettle();
      expect(launches.single.method, 'launch');
      expect(
        launches.single.arguments['url'],
        shop ? 'tel:+998912345678' : 'tel:+998901234567',
      );
      expect(launches.single.arguments['useWebView'], isFalse);
      expect(launches.single.arguments['useSafariVC'], isFalse);
      await tester.tap(find.byKey(const ValueKey('chat-seller-listings')));
      await tester.pumpAndSettle();
      expect(find.byType(SellerProfilePage), findsOneWidget);
      expect(find.text(shop ? 'Original Parts' : 'Rustam'), findsOneWidget);
      expect(find.text('Other listings'), findsOneWidget);
      expect(find.text('Headlight 43'), findsOneWidget);
      expect(find.text('Headlight 42'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('live-chat-input')), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  test(
    'the seller side cannot dial its own number next to the buyer name',
    () async {
      final app = await SellerHarness.create(authenticated: true);
      addTearDown(app.dispose);
      final controller = LiveChatController(api: app.commerceApi);
      addTearDown(controller.dispose);
      final thread = LiveChatThread.fromJson({
        ...chatTestThread(),
        'listing': {...chatTestListing(), 'contact_phone': '+998901234567'},
        'seller': {'id': app.commerceApi.userId},
        'other_user': {'id': 17, 'name': 'Buyer'},
      }, app.publicApi.baseUri);
      expect(await controller.sellerPhone(thread), isNull);
    },
  );

  test('invalid or absent numbers cannot issue dial commands', () {
    for (final value in [
      null,
      ' ',
      '123',
      '*123#',
      '+998900000000;1',
      'tel:123456789',
    ]) {
      expect(sellerPhoneNumber(value), isNull);
    }
    expect(sellerPhoneNumber('90 123-45-67'), '901234567');
  });

  testWidgets('a device without a dialer offers the number for copying', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      launcher,
      (_) async => false,
    );
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: ChatPhoneButton(phone: '+998901234567')),
      ),
    );
    await tester.tap(callButton);
    await tester.pumpAndSettle();
    expect(find.textContaining('+998901234567'), findsOneWidget);
    expect(find.text('Copy phone'), findsOneWidget);
  });

  test(
    'a changed listing owner cannot replace the original chat seller',
    () async {
      final app = await SellerHarness.create(
        publicHandler: (_) async => sellerJson({
          'data': {
            ...sellerListingFixture(42),
            'seller': {'id': 19},
            'business_id': 33,
          },
        }),
      );
      addTearDown(app.dispose);
      final thread = LiveChatThread.fromJson({
        ...chatTestThread(),
        'seller': {'id': 9},
        'other_user': {'id': 8, 'name': 'Buyer'},
      }, app.publicApi.baseUri);
      final listing = await SellerApi(api: app.publicApi)
          .resolveChatListing(thread.withReceipts(5, 4).listing!);
      expect(listing?.sellerId, 9);
      expect(listing?.businessId, isNull);
    },
  );
}
