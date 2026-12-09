import 'package:avto_market/l10n/app_language.dart';
import 'package:avto_market/main.dart';
import 'package:avto_market/screens/language_selection.dart';
import 'package:avto_market/screens/profile_section.dart';
import 'package:avto_market/settings/language_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class FailingLanguageStore implements LanguageStore {
  String? code;
  bool failRead = false;
  bool failWrite = true;

  @override
  Future<String?> readCode() async {
    if (failRead) throw StateError('Storage unavailable');
    return code;
  }

  @override
  Future<void> writeCode(String value) async {
    if (failWrite) throw StateError('Storage unavailable');
    code = value;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  LanguageController controller() {
    final value = LanguageController(DeviceLanguageStore());
    addTearDown(value.dispose);
    return value;
  }

  testWidgets('first choice is saved and the next launch skips the chooser', (
    tester,
  ) async {
    await tester.pumpWidget(MainApp(languageController: controller()));
    await tester.pumpAndSettle();
    expect(find.byType(LanguageSelectionPage), findsOneWidget);
    for (final language in AppLanguage.values) {
      expect(find.text(language.nativeName), findsOneWidget);
    }
    expect(find.byType(FilledButton), findsNothing);

    await tester.ensureVisible(find.text('Русский'));
    await tester.tap(find.text('Русский'));
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
    expect(await DeviceLanguageStore().readCode(), 'ru');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(MainApp(languageController: controller()));
    await tester.pumpAndSettle();
    expect(find.byType(LanguageSelectionPage), findsNothing);
    expect(find.text('Главная'), findsOneWidget);
    expect(find.text('Автотранспорт'), findsOneWidget);
  });

  testWidgets('profile changes the whole app language and persists it', (
    tester,
  ) async {
    await DeviceLanguageStore().writeCode('uz');
    await tester.pumpWidget(MainApp(languageController: controller()));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Profil'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(ListTile, 'Ilova tili'));
    await tester.tap(find.widgetWithText(ListTile, 'Ilova tili'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('English'));
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileSection), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'App language'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.byType(LanguagePicker), findsNothing);
    expect(await DeviceLanguageStore().readCode(), 'en');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(MainApp(languageController: controller()));
    await tester.pumpAndSettle();
    expect(find.byType(LanguageSelectionPage), findsNothing);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Vehicles'), findsOneWidget);
  });

  testWidgets('unknown stored code requires an explicit valid choice', (
    tester,
  ) async {
    await DeviceLanguageStore().writeCode('unknown');
    await tester.pumpWidget(MainApp(languageController: controller()));
    await tester.pumpAndSettle();
    expect(find.byType(LanguageSelectionPage), findsOneWidget);
    await tester.ensureVisible(find.text('O‘zbekcha'));
    await tester.tap(find.text('O‘zbekcha'));
    await tester.pumpAndSettle();
    expect(find.text('Asosiy'), findsOneWidget);
    expect(find.text('Avtotransport'), findsOneWidget);
    expect(await DeviceLanguageStore().readCode(), 'uz');
  });

  testWidgets('failed save keeps the chooser open and can be retried', (
    tester,
  ) async {
    final store = FailingLanguageStore();
    final settings = LanguageController(store);
    addTearDown(settings.dispose);
    await tester.pumpWidget(MainApp(languageController: settings));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('English'));
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.byType(LanguageSelectionPage), findsOneWidget);
    expect(
      find.text('Could not save your language. Please try again.'),
      findsOneWidget,
    );
    expect(settings.language, isNull);

    store.failWrite = false;
    await tester.ensureVisible(find.text('English'));
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
    expect(store.code, 'en');
  });

  testWidgets('read failure retries without replacing a saved language', (
    tester,
  ) async {
    final store = FailingLanguageStore()
      ..code = 'ru'
      ..failRead = true;
    final settings = LanguageController(store);
    addTearDown(settings.dispose);
    await tester.pumpWidget(MainApp(languageController: settings));
    await tester.pumpAndSettle();
    expect(find.byType(LanguageSelectionPage), findsNothing);
    expect(find.text('Sozlamalarni yuklab bo‘lmadi.'), findsOneWidget);
    store.failRead = false;
    await tester.tap(find.widgetWithText(FilledButton, 'Qayta urinish'));
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.text('Главная'), findsOneWidget);
    expect(store.code, 'ru');
  });

  testWidgets('language chooser fits a small phone', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MainApp(languageController: controller()));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('English'));
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
