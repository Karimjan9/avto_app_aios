import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract interface class OrderCartStore {
  Future<List<dynamic>> read(String scope);
  Future<void> write(String scope, List<Map<String, dynamic>> lines);
}

class PreferencesOrderCartStore implements OrderCartStore {
  final _preferences = SharedPreferencesAsync();
  @override
  Future<List<dynamic>> read(String scope) async {
    final value = await _preferences.getString('avto.live-cart.v1.$scope');
    if (value == null) return [];
    final decoded = jsonDecode(value);
    return decoded is List ? decoded : [];
  }

  @override
  Future<void> write(String scope, List<Map<String, dynamic>> lines) =>
      _preferences.setString('avto.live-cart.v1.$scope', jsonEncode(lines));
}

/// Exact idempotent requests contain contact details, so they are kept only in
/// platform secure storage, scoped to the server and signed-in account.
abstract interface class PendingOrderStore {
  Future<Map<String, dynamic>?> read(String scope);
  Future<void> write(String scope, Map<String, dynamic>? pending);
}

class SecurePendingOrderStore implements PendingOrderStore {
  const SecurePendingOrderStore({this._storage = const FlutterSecureStorage()});
  final FlutterSecureStorage _storage;
  @override
  Future<Map<String, dynamic>?> read(String scope) async {
    final value = await _storage.read(key: 'avto.pending-order.v1.$scope');
    if (value == null) return null;
    return Map<String, dynamic>.from(jsonDecode(value) as Map);
  }

  @override
  Future<void> write(String scope, Map<String, dynamic>? pending) =>
      pending == null
      ? _storage.delete(key: 'avto.pending-order.v1.$scope')
      : _storage.write(
          key: 'avto.pending-order.v1.$scope',
          value: jsonEncode(pending),
        );
}
