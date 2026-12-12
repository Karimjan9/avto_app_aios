import 'package:avto_market/main.dart';
import 'package:avto_market/screens/chat_section.dart';
import 'package:avto_market/screens/language_selection.dart';
import 'package:avto_market/screens/marketplace_filter.dart';
import 'package:avto_market/settings/language_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  final platforms = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
  });

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  Future<void> openHome(WidgetTester tester) async {
    await DeviceLanguageStore().writeCode('en');
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
  }

  void phoneSize(WidgetTester tester, Size size) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = const FakeViewPadding(top: 44, bottom: 34);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetPadding);
  }

  testWidgets('first launch and saved language work on both mobile platforms', (
    tester,
  ) async {
    phoneSize(tester, const Size(320, 568));
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    expect(find.byType(LanguageSelectionPage), findsOneWidget);
    await tester.ensureVisible(find.text('English'));
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    expect(find.byType(LanguageSelectionPage), findsNothing);
    expect(find.text('Home'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, variant: platforms);

  testWidgets('filters support the platform back action', (tester) async {
    phoneSize(tester, const Size(390, 844));
    await openHome(tester);
    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    expect(find.byType(MarketplaceFilterPage), findsOneWidget);
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      await tester.dragFrom(const Offset(1, 400), const Offset(320, 0));
    } else {
      await tester.binding.handlePopRoute();
    }
    await tester.pumpAndSettle();
    expect(find.byType(MarketplaceFilterPage), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, variant: platforms);

  testWidgets('chat input stays above the keyboard and phone safe areas', (
    tester,
  ) async {
    phoneSize(tester, const Size(390, 844));
    await openHome(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Chats'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pinned-chat-cobalt')));
    await tester.pumpAndSettle();
    expect(find.byType(ChatConversationPage), findsOneWidget);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    final composer = find.byKey(const ValueKey('message-input'));
    await tester.enterText(composer, 'Mobile keyboard check');
    await tester.pumpAndSettle();
    expect(tester.getBottomRight(composer).dy, lessThanOrEqualTo(544));
    await tester.tap(find.byKey(const ValueKey('send-message')));
    await tester.pumpAndSettle();
    expect(find.text('Mobile keyboard check'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, variant: platforms);
}
