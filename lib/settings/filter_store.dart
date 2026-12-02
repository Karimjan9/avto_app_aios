import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../filters/market_filters.dart';
import '../widgets/category_switch.dart';

/// Small device preferences. Live inventory and prices are never stored here.
class FilterStore {
  FilterStore({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();
  static const key = 'avto.filters.v1';
  final SharedPreferencesAsync _preferences;
  Future<void> _writes = Future.value();

  Future<MarketFilters> read() async {
    try {
      final raw = await _preferences.getString(key);
      if (raw == null || raw.length > 16384) return const MarketFilters();
      final json = jsonDecode(raw) as Map<String, dynamic>;
      if (json['version'] != 1) return const MarketFilters();
      final part = json['parts'] as Map<String, dynamic>;
      final car = json['cars'] as Map<String, dynamic>;
      return MarketFilters(
        category: json['category'] == MarketCategory.parts.name
            ? MarketCategory.parts
            : MarketCategory.cars,
        parts: PartsFilters(
          partCategory: _enum(PartCategory.values, part['category']),
          condition: _enum(ItemCondition.values, part['condition']),
          seller: _enum(SellerType.values, part['seller']),
          brand: _text(part['brand']),
          model: _text(part['model']),
          query: _text(part['query']) ?? '',
          region: _text(part['region']),
          minPrice: _number(part['minPrice']),
          maxPrice: _number(part['maxPrice']),
        ),
        cars: CarsFilters(
          vehicleType: _enum(VehicleType.values, car['vehicleType']),
          condition: _enum(ItemCondition.values, car['condition']),
          saleFormat: _enum(SaleFormat.values, car['saleFormat']),
          seller: _enum(SellerType.values, car['seller']),
          brand: _text(car['brand']),
          model: _text(car['model']),
          region: _text(car['region']),
          minPrice: _number(car['minPrice']),
          maxPrice: _number(car['maxPrice']),
          minYear: _number(car['minYear']),
          maxYear: _number(car['maxYear']),
        ),
      );
    } catch (_) {
      return const MarketFilters();
    }
  }

  Future<void> write(MarketFilters filters) {
    final p = filters.parts;
    final c = filters.cars;
    final value = jsonEncode({
      'version': 1,
      'category': filters.category.name,
      'parts': {
        'category': p.partCategory.name,
        'condition': p.condition.name,
        'seller': p.seller.name,
        'brand': p.brand,
        'model': p.model,
        'query': p.query,
        'region': p.region,
        'minPrice': p.minPrice,
        'maxPrice': p.maxPrice,
      },
      'cars': {
        'vehicleType': c.vehicleType.name,
        'condition': c.condition.name,
        'saleFormat': c.saleFormat.name,
        'seller': c.seller.name,
        'brand': c.brand,
        'model': c.model,
        'region': c.region,
        'minPrice': c.minPrice,
        'maxPrice': c.maxPrice,
        'minYear': c.minYear,
        'maxYear': c.maxYear,
      },
    });
    _writes = _writes.then((_) async {
      try {
        await _preferences.setString(key, value);
      } catch (_) {
        /* Preferences must not block browsing. */
      }
    });
    return _writes;
  }

  static T _enum<T extends Enum>(List<T> values, Object? name) =>
      values.where((value) => value.name == name).firstOrNull ?? values.first;
  static String? _text(Object? value) =>
      value is String && value.length <= 200 ? value : null;
  static int? _number(Object? value) =>
      value is int && value >= 0 ? value : null;
}
