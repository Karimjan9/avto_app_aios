import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

abstract interface class PublicCacheStore {
  Future<String?> read();
  Future<void> write(String value);
}

class PreferencesPublicCacheStore implements PublicCacheStore {
  PreferencesPublicCacheStore({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const key = 'avto.public-cache.v1';
  final SharedPreferencesAsync _preferences;

  @override
  Future<String?> read() => _preferences.getString(key);
  @override
  Future<void> write(String value) => _preferences.setString(key, value);
}

class CachedJson {
  CachedJson(this.data, this.savedAt);
  final Map<String, dynamic> data;
  final DateTime savedAt;
  Map<String, dynamic> toJson() => {
    'savedAt': savedAt.millisecondsSinceEpoch,
    'data': data,
  };
}

/// Bounded public responses only. Never store tokens, chat or account data here.
class PublicCache {
  PublicCache({
    PublicCacheStore? store,
    DateTime Function()? now,
    this.maxEntries = 24,
    this.maxBytes = 1024 * 1024,
  }) : _store = store ?? PreferencesPublicCacheStore(),
       now = now ?? DateTime.now;

  final PublicCacheStore _store;
  final DateTime Function() now;
  final int maxEntries, maxBytes;
  final _entries = <String, CachedJson>{};
  Future<void>? _loading;
  Future<void> _writes = Future.value();
  Timer? _timer;
  bool _dirty = false;
  String? _lastPersisted;

  Future<void> _load() => _loading ??= _restore();

  Future<void> _restore() async {
    try {
      final raw = await _store.read();
      if (raw == null || utf8.encode(raw).length > maxBytes) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map || decoded['version'] != 1) return;
      final entries = decoded['entries'];
      if (entries is! Map || entries.length > maxEntries) return;
      for (final entry in entries.entries) {
        final value = entry.value;
        if (entry.key is! String ||
            value is! Map ||
            value['savedAt'] is! int ||
            value['data'] is! Map<String, dynamic>) {
          continue;
        }
        final savedAt = DateTime.fromMillisecondsSinceEpoch(value['savedAt']);
        final age = now().difference(savedAt);
        if (age.isNegative || age > const Duration(days: 7)) continue;
        _entries[entry.key] = CachedJson(value['data'], savedAt);
      }
    } catch (_) {
      // Cache corruption or storage failure must never prevent a live fetch.
      _entries.clear();
    }
  }

  Future<CachedJson?> read(String key, Duration maxAge) async {
    await _load();
    final entry = _entries.remove(key);
    if (entry == null) return null;
    final age = now().difference(entry.savedAt);
    if (age.isNegative || age > maxAge) {
      _scheduleWrite();
      return null;
    }
    _entries[key] = entry;
    return entry;
  }

  Future<void> put(String key, Map<String, dynamic> data) async {
    await _load();
    _entries.remove(key);
    final entry = CachedJson(data, now());
    // A single large response must not crowd out the entire working set.
    if (utf8.encode(jsonEncode(entry.toJson())).length <= maxBytes ~/ 4) {
      _entries[key] = entry;
    }
    while (_entries.isNotEmpty &&
        (_entries.length > maxEntries ||
            utf8.encode(_encode()).length > maxBytes)) {
      _entries.remove(_entries.keys.first);
    }
    _scheduleWrite();
  }

  Future<void> remove(String key) async {
    await _load();
    if (_entries.remove(key) != null) _scheduleWrite();
  }

  String _encode() => jsonEncode({
    'version': 1,
    'entries': _entries.map((key, value) => MapEntry(key, value.toJson())),
  });

  void _scheduleWrite() {
    _dirty = true;
    // One write per burst; do not postpone forever during a busy session.
    _timer ??= Timer(const Duration(milliseconds: 250), () {
      _timer = null;
      unawaited(flush());
    });
  }

  Future<void> flush() {
    _timer?.cancel();
    _timer = null;
    if (_dirty) {
      _dirty = false;
      _writes = _writes.then((_) async {
        try {
          final encoded = _encode();
          if (encoded != _lastPersisted) {
            await _store.write(encoded);
            _lastPersisted = encoded;
          }
        } catch (_) {
          // Evictable cache: in-memory results still work if the disk is full.
        }
      });
    }
    return _writes;
  }
}
