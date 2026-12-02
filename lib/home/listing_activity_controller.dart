import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../marketplace_api.dart';

/// Only listings actually opened by this visitor, newest first.
/// Favorites are deliberately owned by the shared search controller.
class ListingActivityController extends ChangeNotifier {
  ListingActivityController({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const storageKey = 'avto.recent-listings.v1';
  static const maxEntries = 20;
  static const maxBytes = 512 * 1024;

  final SharedPreferencesAsync _preferences;
  List<Listing> _recent = const [];
  Future<void>? _loading;
  Future<void> _operations = Future.value();
  bool _disposed = false;

  List<Listing> get recent => _recent;

  Future<void> load() => _loading ??= _restore();

  Future<void> _restore() async {
    try {
      final raw = await _preferences.getString(storageKey);
      if (raw == null || utf8.encode(raw).length > maxBytes) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map ||
          decoded['version'] != 1 ||
          decoded['entries'] is! List) {
        return;
      }
      final restored = <Listing>[];
      final seen = <int>{};
      for (final entry in decoded['entries'] as List) {
        if (entry is! Map<String, dynamic>) continue;
        try {
          final listing = Listing.fromJson(entry, Uri());
          if (!_valid(listing) || !seen.add(listing.id)) continue;
          restored.add(listing);
          if (restored.length == maxEntries) break;
        } catch (_) {
          // One corrupt listing must not discard the remaining history.
        }
      }
      _recent = List.unmodifiable(restored);
      if (!_disposed && restored.isNotEmpty) notifyListeners();
    } catch (_) {
      // An optional local history must never block browsing.
    }
  }

  /// Enqueue before loading so rapid opens cannot race with restored history.
  /// Each returned future completes after its snapshot has been saved.
  Future<void> record(Listing listing) {
    if (_disposed || !_valid(listing)) return Future.value();
    _operations = _operations.then((_) async {
      await load();
      final entries = [
        listing,
        ..._recent.where((entry) => entry.id != listing.id),
      ].take(maxEntries).toList();
      var encoded = _encode(entries);
      while (entries.length > 1 && utf8.encode(encoded).length > maxBytes) {
        entries.removeLast();
        encoded = _encode(entries);
      }
      _recent = List.unmodifiable(entries);
      if (!_disposed) notifyListeners();
      try {
        await _preferences.setString(storageKey, encoded);
      } catch (_) {
        // Keep this session's browsing history if device storage is unavailable.
      }
    });
    return _operations;
  }

  Future<void> flush() => _operations;

  static String _encode(List<Listing> entries) => jsonEncode({
    'version': 1,
    'entries': entries.map((entry) => entry.toJson()).toList(),
  });

  static bool _valid(Listing listing) =>
      listing.id > 0 &&
      listing.title.trim().isNotEmpty &&
      listing.title.length <= 500 &&
      listing.currency.trim().isNotEmpty &&
      listing.currency.length <= 12 &&
      listing.city.length <= 250 &&
      listing.description.length <= 20000 &&
      (listing.section == null || listing.section!.length <= 32) &&
      (listing.imageUrl == null || listing.imageUrl!.length <= 4096);

  @override
  void dispose() {
    _disposed = true;
    unawaited(flush());
    super.dispose();
  }
}
