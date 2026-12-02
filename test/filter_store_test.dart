import 'package:avto_market/filters/market_filters.dart';
import 'package:avto_market/settings/filter_store.dart';
import 'package:avto_market/widgets/category_switch.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  test('filters and category survive reopening the store', () async {
    await FilterStore().write(
      const MarketFilters(
        category: MarketCategory.parts,
        parts: PartsFilters(
          partCategory: PartCategory.body,
          query: 'bumper',
          minPrice: 100,
        ),
        cars: CarsFilters(brand: 'Chevrolet', model: 'Cobalt', minYear: 2020),
      ),
    );
    final restored = await FilterStore().read();
    expect(restored.category, MarketCategory.parts);
    expect(restored.parts.query, 'bumper');
    expect(restored.parts.minPrice, 100);
    expect(restored.parts.partCategory, PartCategory.body);
    expect(restored.cars.brand, 'Chevrolet');
    expect(restored.cars.minYear, 2020);
  });

  test('corrupt preferences fall back to defaults', () async {
    await SharedPreferencesAsync().setString(FilterStore.key, '{broken');
    expect((await FilterStore().read()).isActive, isFalse);
  });
}
