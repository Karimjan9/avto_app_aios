import 'dart:convert';

import 'package:avto_market/data/listing_query.dart';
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

  test('catalog categories use supported server codes and retain region', () {
    const categories = {
      PartCategory.engine: 'engine',
      PartCategory.body: 'body',
      PartCategory.tyres: 'tyres',
      PartCategory.suspension: 'suspension',
      PartCategory.electrics: 'electrical',
    };
    for (final entry in categories.entries) {
      final query = listingQuery(
        MarketFilters(
          category: MarketCategory.parts,
          parts: PartsFilters(partCategory: entry.key, region: 'bukhara'),
        ),
        '',
      );
      expect(query, {
        'section': 'parts',
        'part_category': entry.value,
        'region': 'Buxoro',
      });
    }
    expect(
      listingQuery(
        const MarketFilters(category: MarketCategory.parts),
        '',
      ).containsKey('part_category'),
      isFalse,
    );
  });

  test(
    'tyres and region persist by name alongside independent car filters',
    () async {
      await FilterStore().write(
        const MarketFilters(
          category: MarketCategory.parts,
          parts: PartsFilters(
            partCategory: PartCategory.tyres,
            region: 'tashkent_city',
          ),
          cars: CarsFilters(region: 'samarkand'),
        ),
      );
      final raw = jsonDecode(
        (await SharedPreferencesAsync().getString(FilterStore.key))!,
      ) as Map<String, dynamic>;
      expect(raw['parts']['category'], 'tyres');
      final restored = await FilterStore().read();
      expect(restored.parts.partCategory, PartCategory.tyres);
      expect(restored.parts.region, 'tashkent_city');
      expect(restored.cars.region, 'samarkand');
      expect(listingQuery(restored, '')['region'], 'Toshkent shahri');
      expect(
        listingQuery(
          restored.copyWith(category: MarketCategory.cars),
          '',
        )['region'],
        'Samarqand',
      );
    },
  );
}
