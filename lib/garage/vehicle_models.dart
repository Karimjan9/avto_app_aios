class VehicleMake {
  const VehicleMake({required this.id, required this.name});
  final int id;
  final String name;
  factory VehicleMake.fromJson(Map<String, dynamic> json) =>
      VehicleMake(id: positiveId(json['id']), name: requiredText(json['name']));
}

class VehicleModel {
  const VehicleModel({required this.id, required this.name});
  final int id;
  final String name;
  factory VehicleModel.fromJson(Map<String, dynamic> json) => VehicleModel(
    id: positiveId(json['id']),
    name: requiredText(json['name']),
  );
}

class VehicleGeneration {
  const VehicleGeneration({
    required this.id,
    required this.modelId,
    required this.name,
    required this.yearFrom,
    this.yearTo,
  });
  final int id, modelId, yearFrom;
  final int? yearTo;
  final String name;
  factory VehicleGeneration.fromJson(Map<String, dynamic> json) {
    final from = vehicleYear(json['year_from']);
    final to = json['year_to'] == null ? null : vehicleYear(json['year_to']);
    if (to != null && to < from) {
      throw const FormatException('Invalid year range');
    }
    return VehicleGeneration(
      id: positiveId(json['id']),
      modelId: positiveId(json['vehicle_model_id']),
      name: requiredText(json['name']),
      yearFrom: from,
      yearTo: to,
    );
  }
}

class VehicleVariant {
  const VehicleVariant({
    required this.id,
    required this.makeId,
    required this.makeName,
    required this.modelId,
    required this.modelName,
    required this.generationId,
    required this.generationName,
    required this.yearFrom,
    this.yearTo,
    required this.engineLabel,
  });
  final int id, makeId, modelId, generationId, yearFrom;
  final int? yearTo;
  final String makeName, modelName, generationName, engineLabel;
  bool get isDemo =>
      '$generationName $engineLabel'.toUpperCase().contains('DEMO');
  bool includesYear(int year) =>
      year >= yearFrom && year <= (yearTo ?? DateTime.now().year + 1);

  factory VehicleVariant.fromJson(Map<String, dynamic> json) {
    final generation = Map<String, dynamic>.from(json['generation'] as Map);
    final parsedGeneration = VehicleGeneration.fromJson(generation);
    final model = Map<String, dynamic>.from(generation['model'] as Map);
    final make = Map<String, dynamic>.from(model['make'] as Map);
    if (model['section'] != 'cars' ||
        json['vehicle_generation_id'] != parsedGeneration.id ||
        generation['vehicle_model_id'] != model['id'] ||
        model['vehicle_make_id'] != make['id']) {
      throw const FormatException('Invalid vehicle hierarchy');
    }
    final name = requiredText(json['name']);
    final cc = json['engine_cc'];
    if (cc != null && (cc is! int || cc <= 0 || cc > 20000)) {
      throw const FormatException('Invalid engine displacement');
    }
    final fuel = requiredText(json['fuel_type']);
    final fuelName = switch (fuel) {
      'gasoline' => 'Бензин',
      'diesel' => 'Дизель',
      'electric' => 'Электро',
      'hybrid' => 'Гибрид',
      'lpg' => 'Пропан',
      'cng' => 'Метан',
      _ => fuel,
    };
    final code = json['engine_code'] as String?;
    final details = <String>[
      if (cc != null) '${(cc / 1000).toStringAsFixed(1)} л',
      fuelName,
      if (code != null && code.trim().isNotEmpty) code.trim(),
      name,
    ];
    return VehicleVariant(
      id: positiveId(json['id']),
      makeId: positiveId(make['id']),
      makeName: requiredText(make['name']),
      modelId: positiveId(model['id']),
      modelName: requiredText(model['name']),
      generationId: parsedGeneration.id,
      generationName: parsedGeneration.name,
      yearFrom: parsedGeneration.yearFrom,
      yearTo: parsedGeneration.yearTo,
      engineLabel: details.join(' · '),
    );
  }
}

class SavedVehicle extends VehicleVariant {
  const SavedVehicle({
    required super.id,
    required super.makeId,
    required super.makeName,
    required super.modelId,
    required super.modelName,
    required super.generationId,
    required super.generationName,
    required super.yearFrom,
    super.yearTo,
    required super.engineLabel,
    required this.year,
  });
  final int year;
  String get displayName => '$makeName $modelName';
  int get variantId => id;

  factory SavedVehicle.fromVariant(VehicleVariant variant, int year) {
    if (!variant.includesYear(year)) {
      throw const FormatException('Invalid vehicle year');
    }
    return SavedVehicle(
      id: variant.id,
      makeId: variant.makeId,
      makeName: variant.makeName,
      modelId: variant.modelId,
      modelName: variant.modelName,
      generationId: variant.generationId,
      generationName: variant.generationName,
      yearFrom: variant.yearFrom,
      yearTo: variant.yearTo,
      engineLabel: variant.engineLabel,
      year: year,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'make_id': makeId,
    'make_name': makeName,
    'model_id': modelId,
    'model_name': modelName,
    'generation_id': generationId,
    'generation_name': generationName,
    'year_from': yearFrom,
    'year_to': yearTo,
    'engine_label': engineLabel,
    'year': year,
  };

  factory SavedVehicle.fromJson(Map<String, dynamic> json) {
    final value = SavedVehicle(
      id: positiveId(json['id']),
      makeId: positiveId(json['make_id']),
      makeName: requiredText(json['make_name']),
      modelId: positiveId(json['model_id']),
      modelName: requiredText(json['model_name']),
      generationId: positiveId(json['generation_id']),
      generationName: requiredText(json['generation_name']),
      yearFrom: vehicleYear(json['year_from']),
      yearTo: json['year_to'] == null ? null : vehicleYear(json['year_to']),
      engineLabel: requiredText(json['engine_label']),
      year: vehicleYear(json['year']),
    );
    if (!value.includesYear(value.year)) {
      throw const FormatException('Invalid saved vehicle');
    }
    return value;
  }
}

class CompatiblePart {
  const CompatiblePart({
    required this.id,
    required this.name,
    this.imageUrl,
    this.brand,
  });
  final int id;
  final String name;
  final String? imageUrl, brand;
  factory CompatiblePart.fromJson(Map<String, dynamic> json) => CompatiblePart(
    id: positiveId(json['id']),
    name: requiredText(json['title']),
    brand: json['manufacturer'] as String?,
  );
}

class GaragePartsPage {
  const GaragePartsPage({
    required this.items,
    required this.currentPage,
    required this.lastPage,
  });
  final List<CompatiblePart> items;
  final int currentPage, lastPage;
}

int positiveId(Object? value) {
  if (value is! int || value <= 0) {
    throw const FormatException('Invalid identifier');
  }
  return value;
}

int vehicleYear(Object? value) {
  if (value is! int || value < 1900 || value > DateTime.now().year + 1) {
    throw const FormatException('Invalid vehicle year');
  }
  return value;
}

String requiredText(Object? value) {
  if (value is! String || value.trim().isEmpty || value.length > 500) {
    throw const FormatException('Invalid vehicle text');
  }
  return value;
}
