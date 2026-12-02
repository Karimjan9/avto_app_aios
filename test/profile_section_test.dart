import 'dart:convert';

import 'package:avto_market/l10n/app_language.dart';
import 'package:avto_market/l10n/app_strings.dart';
import 'package:avto_market/main.dart';
import 'package:avto_market/marketplace_api.dart';
import 'package:avto_market/screens/language_selection.dart';
import 'package:avto_market/screens/profile_section.dart';
import 'package:avto_market/settings/language_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  Finder key(String name) => find.byKey(ValueKey(name));

  Future<void> tap(WidgetTester tester, String name) async {
    final target = key(name);
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<LanguageController> openProfile(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.uzbek,
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await DeviceLanguageStore().writeCode(language.code);
    final settings = LanguageController(DeviceLanguageStore());
    final api = MarketplaceApi(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'data': <Map<String, dynamic>>[],
            'meta': {'current_page': 1, 'last_page': 1},
          }),
          200,
          headers: {'content-type': 'application/json'},
        ),
      ),
    );
    addTearDown(settings.dispose);
    addTearDown(api.close);
    await tester.pumpWidget(
      MainApp(languageController: settings, marketplaceApi: api),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(TextButton, AppText.profile.inLanguage(language)),
    );
    await tester.pumpAndSettle();
    return settings;
  }

  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
  }

  String? counter(WidgetTester tester, String name) =>
      tester.widget<Text>(key('profile-count-$name')).data;

  testWidgets('profile shows four activity cards and each opens its own list', (
    tester,
  ) async {
    await openProfile(tester);
    expect(find.byType(ProfileSection), findsOneWidget);
    expect(find.text('Aziz Karimov'), findsOneWidget);
    expect(key('profile-edit'), findsOneWidget);
    expect(key('profile-new-listing'), findsOneWidget);
    expect(counter(tester, 'listings'), '6');
    expect(counter(tester, 'purchases'), '2');
    expect(counter(tester, 'favorites'), '12');
    expect(counter(tester, 'savedSearches'), '3');

    for (final activity in [
      ('listings', AppText.myListings),
      ('purchases', AppText.myPurchases),
      ('favorites', AppText.favorites),
      ('savedSearches', AppText.savedSearches),
    ]) {
      await tap(tester, 'profile-activity-${activity.$1}');
      expect(
        find.text(activity.$2.inLanguage(AppLanguage.uzbek)),
        findsWidgets,
      );
      expect(find.byType(BackButton), findsOneWidget);
      expect(tester.takeException(), isNull);
      await back(tester);
    }
    for (final setting in ['notifications', 'security', 'help']) {
      expect(key('profile-$setting'), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  for (final language in AppLanguage.values) {
    testWidgets('profile uses saved ${language.code} labels on launch', (
      tester,
    ) async {
      await openProfile(tester, language: language);
      expect(find.byType(LanguageSelectionPage), findsNothing);
      for (final label in [
        AppText.editProfile,
        AppText.createListing,
        AppText.myListings,
        AppText.myPurchases,
        AppText.favorites,
        AppText.savedSearches,
        AppText.language,
      ]) {
        expect(find.text(label.inLanguage(language)), findsOneWidget);
      }
      expect(find.text(language.nativeName), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'profile language selection saves immediately and updates labels',
    (tester) async {
      await openProfile(tester);
      final languageRow = find.widgetWithText(ListTile, 'Ilova tili');
      await tester.ensureVisible(languageRow);
      await tester.tap(languageRow);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('English'));
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
      expect(find.byType(LanguagePicker), findsNothing);
      expect(find.widgetWithText(ListTile, 'App language'), findsOneWidget);
      expect(find.text('Edit profile'), findsOneWidget);
      expect(find.text('Create listing'), findsOneWidget);
      expect(find.text('My listings'), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Home'), findsOneWidget);
      expect(await DeviceLanguageStore().readCode(), 'en');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('editing a name survives navigation and a fresh app launch', (
    tester,
  ) async {
    await openProfile(tester);
    await tap(tester, 'profile-edit');
    await tester.enterText(key('profile-name-field'), 'Madina Usmonova');
    await tap(tester, 'profile-save');
    expect(find.text('Madina Usmonova'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Asosiy'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Profil'));
    await tester.pumpAndSettle();
    expect(find.text('Madina Usmonova'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await openProfile(tester);
    expect(find.text('Madina Usmonova'), findsOneWidget);
    expect(find.text('Aziz Karimov'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a valid local draft appears in listings and survives relaunch', (
    tester,
  ) async {
    await openProfile(tester);
    await tap(tester, 'profile-new-listing');
    await tester.enterText(
      key('listing-title-field'),
      'Cobalt original farasi',
    );
    await tester.enterText(key('listing-price-field'), '900000');
    await tap(tester, 'listing-save-draft');
    expect(counter(tester, 'listings'), '7');
    await tap(tester, 'profile-activity-listings');
    expect(find.text('Cobalt original farasi'), findsOneWidget);
    expect(find.text(AppText.draft.uz), findsWidgets);
    await back(tester);

    await tester.pumpWidget(const SizedBox.shrink());
    await openProfile(tester);
    expect(counter(tester, 'listings'), '7');
    await tap(tester, 'profile-activity-listings');
    expect(find.text('Cobalt original farasi'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('notification preference survives reopening and app restart', (
    tester,
  ) async {
    await openProfile(tester);
    await tap(tester, 'profile-notifications');
    expect(
      tester.widget<SwitchListTile>(key('profile-notifications-switch')).value,
      isTrue,
    );
    await tap(tester, 'profile-notifications-switch');
    expect(
      tester.widget<SwitchListTile>(key('profile-notifications-switch')).value,
      isFalse,
    );
    await back(tester);
    await tap(tester, 'profile-notifications');
    expect(
      tester.widget<SwitchListTile>(key('profile-notifications-switch')).value,
      isFalse,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await openProfile(tester);
    await tap(tester, 'profile-notifications');
    expect(
      tester.widget<SwitchListTile>(key('profile-notifications-switch')).value,
      isFalse,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('security and help open useful content and return to profile', (
    tester,
  ) async {
    await openProfile(tester);
    await tap(tester, 'profile-security');
    expect(find.text(AppText.localProfileInfo.uz), findsOneWidget);
    expect(find.text(AppText.securityAdvice.uz), findsOneWidget);
    await back(tester);
    expect(find.byType(ProfileSection), findsOneWidget);
    await tap(tester, 'profile-help');
    expect(find.text(AppText.faqLanguageQuestion.uz), findsOneWidget);
    await tester.tap(find.text(AppText.faqLanguageQuestion.uz));
    await tester.pumpAndSettle();
    expect(find.text(AppText.faqLanguageAnswer.uz), findsOneWidget);
    await back(tester);
    expect(find.byType(ProfileSection), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'small profile scrolls and name editing fits above the keyboard',
    (tester) async {
      await openProfile(tester, size: const Size(320, 568));
      expect(tester.takeException(), isNull);
      await tap(tester, 'profile-help');
      expect(tester.takeException(), isNull);
      await back(tester);
      await tap(tester, 'profile-edit');
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      await tester.enterText(key('profile-name-field'), 'Ali Valiyev');
      await tap(tester, 'profile-save');
      expect(find.text('Ali Valiyev'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
