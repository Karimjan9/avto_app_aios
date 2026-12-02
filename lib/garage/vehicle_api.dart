import '../marketplace_api.dart';
import 'vehicle_models.dart';

class VehicleCatalogApi {
  VehicleCatalogApi({required this.api});
  final MarketplaceApi api;
  Uri get baseUri => api.baseUri;

  Future<List<Map<String, dynamic>>> _all(String kind, {int? parentId}) async {
    final result = <Map<String, dynamic>>[];
    final ids = <int>{};
    var page = 1;
    while (true) {
      final response = await api.vehicleCatalog(
        kind,
        parentId: parentId,
        page: page,
      );
      if (response.stale || response.offline) {
        throw StateError('Vehicle catalog is unavailable');
      }
      final json = response.data;
      final current = json['current_page'] as int;
      final last = json['last_page'] as int;
      if (current != page || last < current || last > 1000) {
        throw const FormatException('Invalid catalog pagination');
      }
      final items = json['data'] as List;
      if (items.isEmpty && page < last) {
        throw const FormatException('Incomplete catalog page');
      }
      for (final item in items) {
        final value = Map<String, dynamic>.from(item as Map);
        if (!ids.add(positiveId(value['id']))) {
          throw const FormatException('Duplicate catalog identifier');
        }
        final parentKey = switch (kind) {
          'models' => 'vehicle_make_id',
          'generations' => 'vehicle_model_id',
          'variants' => 'vehicle_generation_id',
          _ => null,
        };
        if (parentKey != null && value[parentKey] != parentId) {
          throw const FormatException('Catalog parent mismatch');
        }
        if (kind == 'models' && value['section'] != 'cars') {
          throw const FormatException('Invalid vehicle section');
        }
        result.add(value);
      }
      if (page == last) return result;
      page++;
    }
  }

  Future<List<VehicleMake>> makes() async =>
      (await _all('makes')).map(VehicleMake.fromJson).toList();
  Future<List<VehicleModel>> models(int makeId) async => (await _all(
    'models',
    parentId: makeId,
  )).map(VehicleModel.fromJson).toList();
  Future<List<VehicleGeneration>> generations(int modelId) async => (await _all(
    'generations',
    parentId: modelId,
  )).map(VehicleGeneration.fromJson).toList();
  Future<List<VehicleVariant>> variants(int generationId) async => (await _all(
    'variants',
    parentId: generationId,
  )).map(VehicleVariant.fromJson).toList();

  Future<GaragePartsPage> parts(SavedVehicle vehicle, {int page = 1}) async {
    final response = await api.vehicleParts(
      vehicle.id,
      vehicle.year,
      page: page,
    );
    if (response.stale || response.offline) {
      throw StateError('Fitment could not be verified');
    }
    final meta = response.data['meta'] as Map;
    if (meta['current_page'] != page) {
      throw const FormatException('Invalid parts page');
    }
    return GaragePartsPage(
      items: (response.data['data'] as List)
          .map(
            (item) =>
                CompatiblePart.fromJson(Map<String, dynamic>.from(item as Map)),
          )
          .toList(),
      currentPage: meta['current_page'] as int,
      lastPage: meta['last_page'] as int,
    );
  }

  Future<MarketplaceResponse> offers(int partId, {int page = 1}) =>
      api.partOffers(partId, page: page);
}
