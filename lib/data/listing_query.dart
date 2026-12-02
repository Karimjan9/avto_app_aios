import '../filters/market_filters.dart';
import '../widgets/category_switch.dart';

class UnsupportedMarketFilter implements Exception {}

Map<String, String> listingQuery(MarketFilters filters, String search) {
  final parts = filters.category == MarketCategory.parts;
  final car = filters.cars;
  final part = filters.parts;
  // These controls exist in the mockup, but have no matching server contract.
  if ((!parts &&
          (car.vehicleType != VehicleType.all ||
              car.saleFormat == SaleFormat.auction)) ||
      (parts && (part.brand != null || part.model != null))) {
    throw UnsupportedMarketFilter();
  }
  final condition = parts ? part.condition : car.condition;
  final seller = parts ? part.seller : car.seller;
  final minimum = parts ? part.minPrice : car.minPrice;
  final maximum = parts ? part.maxPrice : car.maxPrice;
  final region = parts ? part.region : car.region;
  final query = [
    if (parts) part.query.trim(),
    search.trim(),
  ].where((value) => value.isNotEmpty).join(' ');
  return {
    'section': parts ? 'parts' : 'cars',
    if (query.isNotEmpty) 'q': String.fromCharCodes(query.runes.take(100)),
    if (condition != ItemCondition.all)
      'condition': condition == ItemCondition.newItems ? 'new' : 'used',
    if (seller != SellerType.all)
      'seller_type': seller == SellerType.private
          ? 'private'
          : parts
          ? 'parts_store'
          : 'car_dealership',
    if (minimum != null || maximum != null) 'currency': 'UZS',
    if (minimum != null) 'price_min': '$minimum',
    if (maximum != null) 'price_max': '$maximum',
    if (region != null) 'region': _regions[region] ?? region,
    if (!parts && car.brand != null) 'brand': car.brand!,
    if (!parts && car.model != null) 'model': car.model!,
    if (!parts && car.minYear != null) 'year_min': '${car.minYear}',
    if (!parts && car.maxYear != null) 'year_max': '${car.maxYear}',
    if (!parts && car.saleFormat == SaleFormat.listing) 'offer_type': 'sale',
    if (parts && part.partCategory != PartCategory.all)
      'part_category': switch (part.partCategory) {
        PartCategory.engine => 'engine',
        PartCategory.body => 'body',
        PartCategory.tyres => 'tyres',
        PartCategory.suspension => 'suspension',
        PartCategory.electrics => 'electrical',
        PartCategory.all => throw StateError('All parts have no category code'),
      },
  };
}

const _regions = {
  'tashkent_city': 'Toshkent shahri',
  'tashkent': 'Toshkent',
  'samarkand': 'Samarqand',
  'bukhara': 'Buxoro',
  'andijan': 'Andijon',
  'fergana': 'Farg‘ona',
  'namangan': 'Namangan',
  'khorezm': 'Xorazm',
  'kashkadarya': 'Qashqadaryo',
  'surkhandarya': 'Surxondaryo',
  'jizzakh': 'Jizzax',
  'syrdarya': 'Sirdaryo',
  'navoi': 'Navoiy',
  'karakalpakstan': 'Qoraqalpog‘iston',
};
