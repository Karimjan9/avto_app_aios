import 'package:avto_market/main.dart';
import 'package:avto_market/screens/profile_section.dart';
import 'package:avto_market/settings/language_controller.dart';
import 'package:avto_market/widgets/category_switch.dart';
import 'package:avto_market/widgets/floating_navigation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  Future<void> openHome(WidgetTester tester, {double width = 390}) async {
    tester.view.physicalSize = Size(width, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await DeviceLanguageStore().writeCode('ru');
    final settings = LanguageController(DeviceLanguageStore());
    addTearDown(settings.dispose);
    await tester.pumpWidget(MainApp(languageController: settings));
    await tester.pumpAndSettle();
  }

  MarketCategory category(WidgetTester tester) =>
      tester.widget<CategorySwitch>(find.byType(CategorySwitch).first).value;

  testWidgets(
    'category taps, dragging and filter confirmation stay connected',
    (tester) async {
      await openHome(tester);
      expect(category(tester), MarketCategory.cars);

      await tester.tap(find.text('Автозапчасти'));
      await tester.pumpAndSettle();
      expect(category(tester), MarketCategory.parts);

      await tester.drag(find.byType(CategorySwitch), const Offset(180, 0));
      await tester.pumpAndSettle();
      expect(category(tester), MarketCategory.cars);

      await tester.tap(find.byTooltip('Фильтры'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('filter-category-parts')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('filter-apply')));
      await tester.pumpAndSettle();
      expect(category(tester), MarketCategory.parts);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('search and every navigation destination retain their behavior', (
    tester,
  ) async {
    await openHome(tester);
    await tester.tap(find.byTooltip('Поиск'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Cobalt');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Закрыть поиск'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);

    await tester.tap(find.byTooltip('Поиск'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );

    await tester.tap(find.widgetWithText(TextButton, 'Корзина'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(
      tester.widget<FloatingNavigation>(find.byType(FloatingNavigation)).value,
      AppDestination.basket,
    );

    await tester.tap(find.widgetWithText(TextButton, 'Профиль'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileSection), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Чаты'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('chat-cobalt')), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Главная'));
    await tester.pumpAndSettle();
    expect(find.byType(CategorySwitch), findsOneWidget);
    expect(
      tester.widget<FloatingNavigation>(find.byType(FloatingNavigation)).value,
      AppDestination.home,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Russian header and navigation fit a narrow phone', (
    tester,
  ) async {
    await openHome(tester, width: 320);
    expect(find.text('Автозапчасти'), findsOneWidget);
    for (final label in ['Главная', 'Чаты', 'Корзина', 'Профиль']) {
      final button = find.widgetWithText(TextButton, label);
      expect(button, findsOneWidget);
      final rect = tester.getRect(button);
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(320));
    }
    final profile = tester.getSize(find.widgetWithText(TextButton, 'Профиль'));
    expect(profile.width, closeTo(profile.height, 1));
    expect(tester.takeException(), isNull);
  });
}
