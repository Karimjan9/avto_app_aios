import '../l10n/app_strings.dart';
import '../widgets/category_switch.dart';

enum PartCategory {
  all,
  engine,
  body,
  tyres,
  suspension,
  electrics;

  AppText get label => switch (this) {
    all => AppText.allParts,
    engine => AppText.engine,
    body => AppText.body,
    tyres => AppText.tyres,
    suspension => AppText.suspension,
    electrics => AppText.electrics,
  };
}

enum ItemCondition { all, newItems, used }

enum SellerType { all, private, business }

enum VehicleType { all, passenger, truck }

enum SaleFormat { all, listing, auction }

const _unchanged = Object();

class MarketFilters {
  const MarketFilters({
    this.category = MarketCategory.cars,
    this.parts = const PartsFilters(),
    this.cars = const CarsFilters(),
  });

  final MarketCategory category;
  final PartsFilters parts;
  final CarsFilters cars;

  int get activeCount => switch (category) {
    MarketCategory.parts => parts.activeCount,
    MarketCategory.cars => cars.activeCount,
  };

  bool get isActive => activeCount > 0;

  MarketFilters copyWith({
    MarketCategory? category,
    PartsFilters? parts,
    CarsFilters? cars,
  }) => MarketFilters(
    category: category ?? this.category,
    parts: parts ?? this.parts,
    cars: cars ?? this.cars,
  );
}

class PartsFilters {
  const PartsFilters({
    this.partCategory = PartCategory.all,
    this.condition = ItemCondition.all,
    this.brand,
    this.model,
    this.query = '',
    this.minPrice,
    this.maxPrice,
    this.region,
    this.seller = SellerType.all,
  });

  final PartCategory partCategory;
  final ItemCondition condition;
  final String? brand;
  final String? model;
  final String query;
  final int? minPrice;
  final int? maxPrice;
  final String? region;
  final SellerType seller;

  int get activeCount =>
      (partCategory != PartCategory.all ? 1 : 0) +
      (condition != ItemCondition.all ? 1 : 0) +
      (brand != null ? 1 : 0) +
      (model != null ? 1 : 0) +
      (query.trim().isNotEmpty ? 1 : 0) +
      (minPrice != null || maxPrice != null ? 1 : 0) +
      (region != null ? 1 : 0) +
      (seller != SellerType.all ? 1 : 0);

  bool get isActive => activeCount > 0;

  PartsFilters copyWith({
    PartCategory? partCategory,
    ItemCondition? condition,
    Object? brand = _unchanged,
    Object? model = _unchanged,
    String? query,
    Object? minPrice = _unchanged,
    Object? maxPrice = _unchanged,
    Object? region = _unchanged,
    SellerType? seller,
  }) => PartsFilters(
    partCategory: partCategory ?? this.partCategory,
    condition: condition ?? this.condition,
    brand: identical(brand, _unchanged) ? this.brand : brand as String?,
    model: identical(model, _unchanged) ? this.model : model as String?,
    query: query ?? this.query,
    minPrice: identical(minPrice, _unchanged)
        ? this.minPrice
        : minPrice as int?,
    maxPrice: identical(maxPrice, _unchanged)
        ? this.maxPrice
        : maxPrice as int?,
    region: identical(region, _unchanged) ? this.region : region as String?,
    seller: seller ?? this.seller,
  );
}

class CarsFilters {
  const CarsFilters({
    this.vehicleType = VehicleType.all,
    this.condition = ItemCondition.all,
    this.saleFormat = SaleFormat.all,
    this.seller = SellerType.all,
    this.brand,
    this.model,
    this.minPrice,
    this.maxPrice,
    this.minYear,
    this.maxYear,
    this.region,
  });

  final VehicleType vehicleType;
  final ItemCondition condition;
  final SaleFormat saleFormat;
  final SellerType seller;
  final String? brand;
  final String? model;
  final int? minPrice;
  final int? maxPrice;
  final int? minYear;
  final int? maxYear;
  final String? region;

  int get activeCount =>
      (vehicleType != VehicleType.all ? 1 : 0) +
      (condition != ItemCondition.all ? 1 : 0) +
      (saleFormat != SaleFormat.all ? 1 : 0) +
      (seller != SellerType.all ? 1 : 0) +
      (brand != null ? 1 : 0) +
      (model != null ? 1 : 0) +
      (minPrice != null || maxPrice != null ? 1 : 0) +
      (minYear != null || maxYear != null ? 1 : 0) +
      (region != null ? 1 : 0);

  bool get isActive => activeCount > 0;

  CarsFilters copyWith({
    VehicleType? vehicleType,
    ItemCondition? condition,
    SaleFormat? saleFormat,
    SellerType? seller,
    Object? brand = _unchanged,
    Object? model = _unchanged,
    Object? minPrice = _unchanged,
    Object? maxPrice = _unchanged,
    Object? minYear = _unchanged,
    Object? maxYear = _unchanged,
    Object? region = _unchanged,
  }) => CarsFilters(
    vehicleType: vehicleType ?? this.vehicleType,
    condition: condition ?? this.condition,
    saleFormat: saleFormat ?? this.saleFormat,
    seller: seller ?? this.seller,
    brand: identical(brand, _unchanged) ? this.brand : brand as String?,
    model: identical(model, _unchanged) ? this.model : model as String?,
    minPrice: identical(minPrice, _unchanged)
        ? this.minPrice
        : minPrice as int?,
    maxPrice: identical(maxPrice, _unchanged)
        ? this.maxPrice
        : maxPrice as int?,
    minYear: identical(minYear, _unchanged) ? this.minYear : minYear as int?,
    maxYear: identical(maxYear, _unchanged) ? this.maxYear : maxYear as int?,
    region: identical(region, _unchanged) ? this.region : region as String?,
  );
}

/// Sample choices for the visual filter flow; listings can supply these later.
abstract final class MarketFilterOptions {
  static const passengerBrands = [
    'Chevrolet',
    'Kia',
    'Hyundai',
    'Toyota',
    'BYD',
  ];

  static const truckBrands = ['Isuzu', 'MAN', 'Mercedes-Benz'];

  static const brandModels = <String, List<String>>{
    'Chevrolet': ['Cobalt', 'Gentra', 'Nexia 3', 'Onix', 'Tracker'],
    'Kia': ['K5', 'Sportage', 'Seltos'],
    'Hyundai': ['Sonata', 'Elantra', 'Tucson'],
    'Toyota': ['Camry', 'Corolla', 'RAV4'],
    'BYD': ['Song Plus', 'Chazor', 'Han'],
    'Isuzu': ['NPR', 'NQR', 'FVR'],
    'MAN': ['TGL', 'TGM', 'TGX'],
    'Mercedes-Benz': ['Atego', 'Actros', 'Arocs'],
  };

  static const regions = <String, AppText>{
    'tashkent_city': AppText.regionTashkentCity,
    'tashkent': AppText.regionTashkent,
    'samarkand': AppText.regionSamarkand,
    'bukhara': AppText.regionBukhara,
    'andijan': AppText.regionAndijan,
    'fergana': AppText.regionFergana,
    'namangan': AppText.regionNamangan,
    'khorezm': AppText.regionKhorezm,
    'kashkadarya': AppText.regionKashkadarya,
    'surkhandarya': AppText.regionSurkhandarya,
    'jizzakh': AppText.regionJizzakh,
    'syrdarya': AppText.regionSyrdarya,
    'navoi': AppText.regionNavoi,
    'karakalpakstan': AppText.regionKarakalpakstan,
  };

  static List<String> brandsFor(VehicleType type) => switch (type) {
    VehicleType.all => [...passengerBrands, ...truckBrands],
    VehicleType.passenger => passengerBrands,
    VehicleType.truck => truckBrands,
  };

  static List<String> modelsFor(String? brand) =>
      brandModels[brand] ?? const [];
}
