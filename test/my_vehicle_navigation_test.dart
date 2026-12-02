import 'package:avto_market/commerce/commerce_api.dart';
import 'package:avto_market/data/public_cache.dart';
import 'package:avto_market/main.dart';
import 'package:avto_market/marketplace_api.dart';
import 'package:avto_market/screens/my_vehicle.dart';
import 'package:avto_market/settings/language_controller.dart';
import 'package:avto_market/widgets/floating_navigation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'live_chat_test.dart' show ChatTestSessionStore, chatJson;
import 'marketplace_cache_test.dart' show MemoryPublicStore;

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  for (final live in [false, true]) {
    testWidgets('my vehicle opens from ${live ? 'live' : 'preview'} profile', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final catalogRequests = <Uri>[];
      final api = MarketplaceApi(
        baseUrl: 'https://market.example/api/v1',
        cache: PublicCache(store: MemoryPublicStore()),
        client: MockClient((request) async {
          if (request.url.path.contains('/catalog/vehicles/')) {
            catalogRequests.add(request.url);
            expect(request.headers.containsKey('Authorization'), isFalse);
            return chatJson({'data': [], 'current_page': 1, 'last_page': 1});
          }
          if (request.url.path.endsWith('/catalog')) {
            return chatJson({
              'data': {'sections': []},
            });
          }
          return chatJson({
            'data': [],
            'meta': {'current_page': 1, 'last_page': 1, 'total': 0},
          });
        }),
      );
      final commerce = CommerceApi(
        baseUrl: 'https://market.example/api/v1',
        sessionStore: ChatTestSessionStore(),
        client: MockClient(
          (_) async => throw StateError('Guest private request'),
        ),
      );
      await DeviceLanguageStore().writeCode('ru');
      final language = LanguageController(DeviceLanguageStore());
      addTearDown(api.close);
      addTearDown(commerce.dispose);
      addTearDown(language.dispose);
      await tester.pumpWidget(
        MainApp(
          showLiveListings: live,
          marketplaceApi: api,
          commerceApi: commerce,
          languageController: language,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(FloatingNavigation),
          matching: find.text('Профиль'),
        ),
      );
      await tester.pumpAndSettle();
      expect(catalogRequests, isEmpty);
      final card = find.byType(MyVehicleCard);
      await tester.ensureVisible(card);
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(find.byType(MyVehiclePage), findsOneWidget);
      expect(catalogRequests, hasLength(1));
      expect(catalogRequests.single.path, '/api/v1/catalog/vehicles/makes');
      expect(catalogRequests.single.queryParameters['section'], 'cars');
      expect(tester.takeException(), isNull);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(MyVehiclePage), findsNothing);
      expect(find.byType(MyVehicleCard), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
