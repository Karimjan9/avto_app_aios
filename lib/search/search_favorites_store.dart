import 'package:shared_preferences/shared_preferences.dart';

abstract interface class SearchFavoritesStore {
  Future<Set<int>> read();
  Future<void> write(Set<int> ids);
}

/// Actual marketplace listing IDs, kept separately from sample profile cards.
class PreferencesSearchFavoritesStore implements SearchFavoritesStore {
  PreferencesSearchFavoritesStore({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const key = 'avto.listing-favorites.v1';
  static const maxEntries = 5000;
  final SharedPreferencesAsync _preferences;
  Future<void> _writes = Future.value();

  @override
  Future<Set<int>> read() async {
    try {
      final values = await _preferences.getStringList(key);
      if (values == null || values.length > maxEntries) return {};
      return {
        for (final value in values)
          if (int.tryParse(value) case final int id when id > 0) id,
      };
    } catch (_) {
      return {};
    }
  }

  @override
  Future<void> write(Set<int> ids) {
    final values = ids
        .where((id) => id > 0)
        .take(maxEntries)
        .map((id) => '$id')
        .toList();
    _writes = _writes.then((_) async {
      try {
        await _preferences.setStringList(key, values);
      } catch (_) {
        // Saving an optional favorite must not interrupt shopping.
      }
    });
    return _writes;
  }
}
