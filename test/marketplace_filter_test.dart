import 'package:avto_market/filters/market_filters.dart';
import 'package:avto_market/l10n/app_language.dart';
import 'package:avto_market/main.dart';
import 'package:avto_market/screens/marketplace_filter.dart';
import 'package:avto_market/settings/language_controller.dart';
import 'package:avto_market/widgets/category_switch.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

Finder control(String key) => find.byKey(ValueKey(key));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  Future<LanguageController> openApp(
    WidgetTester tester, {
    String language = 'ru',
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await DeviceLanguageStore().writeCode(language);
    final settings = LanguageController(DeviceLanguageStore());
    addTearDown(settings.dispose);
    await tester.pumpWidget(MainApp(languageController: settings));
    await tester.pumpAndSettle();
    return settings;
  }

  Future<void> openFilters(
    WidgetTester tester, {
    String tooltip = 'Фильтры',
  }) async {
    await tester.tap(find.byTooltip(tooltip));
    await tester.pumpAndSettle();
    expect(find.byType(MarketplaceFilterPage), findsOneWidget);
  }

  Future<void> tapControl(WidgetTester tester, String key) async {
    await tester.ensureVisible(control(key));
    await tester.tap(control(key));
    await tester.pumpAndSettle();
  }

  Future<void> choose(
    WidgetTester tester,
    String selector,
    String value,
  ) async {
    await tapControl(tester, selector);
    await tapControl(tester, 'filter-choice-$value');
  }

  Future<void> enter(WidgetTester tester, String key, String value) async {
    await tester.ensureVisible(control(key));
    await tester.enterText(control(key), value);
    await tester.pumpAndSettle();
  }

  String textOf(WidgetTester tester, String key) =>
      tester.widget<TextField>(control(key)).controller!.text;

  MarketFilters reopened(WidgetTester tester) => tester
      .widget<MarketplaceFilterPage>(find.byType(MarketplaceFilterPage))
      .initial;

  Future<void> apply(WidgetTester tester) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tapControl(tester, 'filter-apply');
  }

  testWidgets('home opens the full filter page with both visual categories', (
    tester,
  ) async {
    await openApp(tester);
    await openFilters(tester);
    expect(control('filter-back'), findsOneWidget);
    expect(control('vehicle-type-passenger'), findsOneWidget);
    expect(control('vehicle-type-truck'), findsOneWidget);
    expect(reopened(tester).category, MarketCategory.cars);

    await tapControl(tester, 'filter-category-parts');
    for (final category in PartCategory.values) {
      expect(control('part-category-${category.name}'), findsOneWidget);
    }
    expect(control('filter-part-query'), findsOneWidget);
    expect(control('vehicle-type-truck'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('parts and cars keep independent drafts and apply together', (
    tester,
  ) async {
    await openApp(tester);
    await openFilters(tester);
    await tapControl(tester, 'vehicle-type-truck');
    await tapControl(tester, 'filter-condition-used');
    await tapControl(tester, 'filter-sale-auction');
    await tapControl(tester, 'filter-seller-business');
    await enter(tester, 'filter-min-price', '100000');

    await tapControl(tester, 'filter-category-parts');
    await tapControl(tester, 'part-category-engine');
    await tapControl(tester, 'filter-condition-newItems');
    await tapControl(tester, 'filter-seller-private');
    await enter(tester, 'filter-part-query', 'Cobalt 1.5');
    await enter(tester, 'filter-min-price', '250000');

    await tapControl(tester, 'filter-category-cars');
    expect(textOf(tester, 'filter-min-price'), '100000');
    await tapControl(tester, 'filter-category-parts');
    expect(textOf(tester, 'filter-min-price'), '250000');
    expect(textOf(tester, 'filter-part-query'), 'Cobalt 1.5');
    await apply(tester);
    expect(find.byType(MarketplaceFilterPage), findsNothing);

    await openFilters(tester);
    final selected = reopened(tester);
    expect(selected.category, MarketCategory.parts);
    expect(selected.parts.partCategory, PartCategory.engine);
    expect(selected.parts.condition, ItemCondition.newItems);
    expect(selected.parts.seller, SellerType.private);
    expect(selected.parts.query, 'Cobalt 1.5');
    expect(selected.parts.minPrice, 250000);
    expect(selected.cars.vehicleType, VehicleType.truck);
    expect(selected.cars.condition, ItemCondition.used);
    expect(selected.cars.saleFormat, SaleFormat.auction);
    expect(selected.cars.seller, SellerType.business);
    expect(selected.cars.minPrice, 100000);
  });

  testWidgets(
    'brand changes clear the model and selectors commit their values',
    (tester) async {
      await openApp(tester);
      await openFilters(tester);
      await choose(tester, 'filter-brand', 'Chevrolet');
      await choose(tester, 'filter-model', 'Cobalt');
      await choose(tester, 'filter-brand', 'Kia');
      expect(
        find.descendant(
          of: control('filter-model'),
          matching: find.text('Cobalt'),
        ),
        findsNothing,
      );
      await apply(tester);
      await openFilters(tester);
      expect(reopened(tester).cars.brand, 'Kia');
      expect(reopened(tester).cars.model, isNull);

      await choose(tester, 'filter-model', 'K5');
      await choose(tester, 'filter-min-year', '2020');
      await choose(tester, 'filter-max-year', '2024');
      await choose(tester, 'filter-region', 'tashkent_city');
      await apply(tester);
      await openFilters(tester);
      final selected = reopened(tester).cars;
      expect(selected.brand, 'Kia');
      expect(selected.model, 'K5');
      expect(selected.minYear, 2020);
      expect(selected.maxYear, 2024);
      expect(selected.region, 'tashkent_city');
    },
  );

  testWidgets('reset clears the current tab and keeps the other tab draft', (
    tester,
  ) async {
    await openApp(tester);
    await openFilters(tester);
    await tapControl(tester, 'vehicle-type-passenger');
    await enter(tester, 'filter-min-price', '50000000');
    await tapControl(tester, 'filter-category-parts');
    await tapControl(tester, 'part-category-body');
    await enter(tester, 'filter-part-query', 'Onix');
    await tapControl(tester, 'filter-reset');
    expect(textOf(tester, 'filter-part-query'), isEmpty);
    await tapControl(tester, 'filter-category-cars');
    expect(textOf(tester, 'filter-min-price'), '50000000');
    await apply(tester);
    await openFilters(tester);
    final selected = reopened(tester);
    expect(selected.parts.isActive, isFalse);
    expect(selected.cars.vehicleType, VehicleType.passenger);
    expect(selected.cars.minPrice, 50000000);
  });

  testWidgets('back discards edits made after the last application', (
    tester,
  ) async {
    await openApp(tester);
    await openFilters(tester);
    await tapControl(tester, 'filter-category-parts');
    await tapControl(tester, 'part-category-engine');
    await apply(tester);
    await openFilters(tester);
    await tapControl(tester, 'part-category-body');
    await enter(tester, 'filter-part-query', 'discard this');
    await tapControl(tester, 'filter-back');
    await openFilters(tester);
    expect(reopened(tester).parts.partCategory, PartCategory.engine);
    expect(reopened(tester).parts.query, isEmpty);
    expect(textOf(tester, 'filter-part-query'), isEmpty);
  });

  testWidgets('invalid price range stays in the draft until corrected', (
    tester,
  ) async {
    await openApp(tester);
    await openFilters(tester);
    await enter(tester, 'filter-min-price', '500000');
    await enter(tester, 'filter-max-price', '100000');
    await apply(tester);
    expect(find.byType(MarketplaceFilterPage), findsOneWidget);
    expect(control('filter-validation-error'), findsOneWidget);
    expect(textOf(tester, 'filter-min-price'), '500000');
    await enter(tester, 'filter-max-price', '700000');
    await apply(tester);
    expect(find.byType(MarketplaceFilterPage), findsNothing);
    await openFilters(tester);
    expect(reopened(tester).cars.minPrice, 500000);
    expect(reopened(tester).cars.maxPrice, 700000);
  });

  testWidgets('apply returns to invalid fields in the other category', (
    tester,
  ) async {
    await openApp(tester);
    await openFilters(tester);
    await enter(tester, 'filter-min-price', '1000');
    await enter(tester, 'filter-max-price', '100');
    await tapControl(tester, 'filter-category-parts');
    await apply(tester);
    expect(find.byType(MarketplaceFilterPage), findsOneWidget);
    expect(control('vehicle-type-truck'), findsOneWidget);
    expect(control('filter-part-query'), findsNothing);
    expect(
      find.descendant(
        of: control('filter-validation-error'),
        matching: find.text('Начальная цена не должна быть выше конечной.'),
      ),
      findsOneWidget,
    );

    await enter(tester, 'filter-max-price', '2000');
    await choose(tester, 'filter-min-year', '2024');
    await choose(tester, 'filter-max-year', '2020');
    await tapControl(tester, 'filter-category-parts');
    await apply(tester);
    expect(find.byType(MarketplaceFilterPage), findsOneWidget);
    expect(control('vehicle-type-truck'), findsOneWidget);
    expect(control('filter-part-query'), findsNothing);
    expect(
      find.descendant(
        of: control('filter-validation-error'),
        matching: find.text('Начальный год не должен быть позже конечного.'),
      ),
      findsOneWidget,
    );

    await choose(tester, 'filter-max-year', '2025');
    await apply(tester);
    expect(find.byType(MarketplaceFilterPage), findsNothing);
    await openFilters(tester);
    final selected = reopened(tester).cars;
    expect(selected.minPrice, 1000);
    expect(selected.maxPrice, 2000);
    expect(selected.minYear, 2024);
    expect(selected.maxYear, 2025);
  });

  testWidgets('invalid year range prevents applying until corrected', (
    tester,
  ) async {
    await openApp(tester);
    await openFilters(tester);
    await choose(tester, 'filter-min-year', '2024');
    await choose(tester, 'filter-max-year', '2020');
    await apply(tester);
    expect(find.byType(MarketplaceFilterPage), findsOneWidget);
    expect(control('filter-validation-error'), findsOneWidget);
    await choose(tester, 'filter-max-year', '2025');
    await apply(tester);
    expect(find.byType(MarketplaceFilterPage), findsNothing);
    await openFilters(tester);
    expect(reopened(tester).cars.minYear, 2024);
    expect(reopened(tester).cars.maxYear, 2025);
  });

  testWidgets('small phone scrolls fields and keeps apply above the keyboard', (
    tester,
  ) async {
    await openApp(tester, size: const Size(320, 568));
    await openFilters(tester);
    await tapControl(tester, 'filter-category-parts');
    await enter(tester, 'filter-part-query', 'Cobalt');
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    await tester.ensureVisible(control('filter-min-price'));
    await tester.enterText(control('filter-min-price'), '50000');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester.getBottomRight(control('filter-apply')).dy,
      lessThanOrEqualTo(288),
    );
    await tester.tap(control('filter-apply'));
    await tester.pumpAndSettle();
    expect(find.byType(MarketplaceFilterPage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('filter labels follow Uzbek Russian and English app language', (
    tester,
  ) async {
    final settings = await openApp(tester, language: 'uz');
    await openFilters(tester, tooltip: 'Filtrlar');
    expect(find.text('Transport turi'), findsOneWidget);
    expect(find.text('Natijalarni ko‘rsatish'), findsOneWidget);
    await settings.select(AppLanguage.russian);
    await tester.pumpAndSettle();
    expect(find.text('Тип транспорта'), findsOneWidget);
    expect(find.text('Показать результаты'), findsOneWidget);
    await settings.select(AppLanguage.english);
    await tester.pumpAndSettle();
    expect(find.text('Vehicle type'), findsOneWidget);
    expect(find.text('Show results'), findsOneWidget);
    await tapControl(tester, 'filter-category-parts');
    expect(find.text('All parts'), findsOneWidget);
    expect(find.text('Engine'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
