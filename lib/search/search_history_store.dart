import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'search_models.dart';

abstract interface class SearchHistoryStore {
  Future<List<SearchHistoryEntry>> read();
  Future<void> write(List<SearchHistoryEntry> entries);
}

class PreferencesSearchHistoryStore implements SearchHistoryStore {
  PreferencesSearchHistoryStore({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const key = 'avto.search-history.v1';
  static const maxEntries = 10;
  final SharedPreferencesAsync _preferences;
  Future<void> _writes = Future.value();

  @override
  Future<List<SearchHistoryEntry>> read() async {
    try {
      final raw = await _preferences.getString(key);
      if (raw == null || raw.length > 16384) return const [];
      final json = jsonDecode(raw);
      if (json is! Map || json['version'] != 1 || json['entries'] is! List) {
        return const [];
      }
      final result = <SearchHistoryEntry>[];
      final seen = <String>{};
      for (final item in json['entries'] as List) {
        if (item is! Map || item['query'] is! String) continue;
        final query = normalizeSearchQuery(item['query'] as String);
        if (query.isEmpty || seen.contains(query.toLowerCase())) continue;
        final scope = SearchScope.values
            .where((value) => value.name == item['scope'])
            .firstOrNull;
        if (scope == null) continue;
        seen.add(query.toLowerCase());
        result.add(SearchHistoryEntry(query: query, scope: scope));
        if (result.length == maxEntries) break;
      }
      return result;
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> write(List<SearchHistoryEntry> entries) {
    final value = jsonEncode({
      'version': 1,
      'entries': entries
          .take(maxEntries)
          .map((entry) => {'query': entry.query, 'scope': entry.scope.name})
          .toList(),
    });
    _writes = _writes.then((_) async {
      try {
        await _preferences.setString(key, value);
      } catch (_) {
        // History is optional; a storage failure must not block live search.
      }
    });
    return _writes;
  }
}

String normalizeSearchQuery(String value) => String.fromCharCodes(
  value.trim().replaceAll(RegExp(r'\s+'), ' ').runes.take(100),
);
