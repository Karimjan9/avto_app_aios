import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'vehicle_models.dart';

abstract interface class VehicleStore {
  Future<SavedVehicle?> read();
  Future<void> write(SavedVehicle? vehicle);
}

/// One device-local selection per API. Catalog IDs belong to that API alone.
class PreferencesVehicleStore implements VehicleStore {
  PreferencesVehicleStore({
    required String scope,
    SharedPreferencesAsync? preferences,
  }) : key =
           'avto.my-vehicle.v1.${base64Url.encode(utf8.encode(scope)).replaceAll('=', '')}',
       _preferences = preferences ?? SharedPreferencesAsync();
  final String key;
  final SharedPreferencesAsync _preferences;

  @override
  Future<SavedVehicle?> read() async {
    final raw = await _preferences.getString(key);
    if (raw == null) return null;
    if (raw.length > 8192) throw const FormatException('Invalid saved vehicle');
    final data = jsonDecode(raw);
    if (data is! Map<String, dynamic> ||
        data['version'] != 1 ||
        data['vehicle'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid saved vehicle');
    }
    return SavedVehicle.fromJson(data['vehicle'] as Map<String, dynamic>);
  }

  @override
  Future<void> write(SavedVehicle? vehicle) async {
    if (vehicle == null) {
      await _preferences.remove(key);
    } else {
      await _preferences.setString(
        key,
        jsonEncode({'version': 1, 'vehicle': vehicle.toJson()}),
      );
    }
  }
}
