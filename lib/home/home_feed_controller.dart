import 'package:flutter/foundation.dart';

import '../marketplace_api.dart';

/// Uses the shared bounded API cache; never mixes responses from different tabs.
class HomeFeedController extends ChangeNotifier {
  HomeFeedController(this.api);

  final MarketplaceApi api;
  Map<String, String>? _query;
  List<Listing> items = const [];
  bool loading = false, stale = false, failed = false;
  int _generation = 0, _page = 0, _lastPage = 1;
  bool _disposed = false;

  bool get hasMore => _page < _lastPage;

  Future<void> configure(Map<String, String>? query) async {
    if (mapEquals(_query, query)) return;
    _generation++;
    _query = query == null ? null : Map.unmodifiable(query);
    items = const [];
    _page = 0;
    _lastPage = 1;
    failed = stale = loading = false;
    if (query == null) {
      notifyListeners();
      return;
    }
    await _load(1);
  }

  Future<void> refresh() =>
      _query == null ? Future.value() : _load(1, refresh: true);
  Future<void> more() =>
      loading || !hasMore || _query == null ? Future.value() : _load(_page + 1);

  Future<void> _load(int page, {bool refresh = false}) async {
    final query = _query!;
    final generation = ++_generation;
    loading = true;
    failed = false;
    notifyListeners();
    bool current() => !_disposed && generation == _generation;
    void accept(MarketplaceResponse response) {
      if (!current()) return;
      final section = query['section'];
      final rows = (response.data['data'] as List)
          .map(
            (row) => Listing.fromJson(
              Map<String, dynamic>.from(row as Map),
              api.baseUri,
            ),
          )
          .where((row) => row.section == null || row.section == section);
      final byId = {
        if (page > 1)
          for (final row in items) row.id: row,
      };
      for (final row in rows) {
        byId[row.id] = row;
      }
      items = List.unmodifiable(byId.values);
      final meta = response.data['meta'] as Map?;
      _page = page;
      _lastPage = (meta?['last_page'] as num?)?.toInt() ?? page;
      stale = response.stale;
      notifyListeners();
    }

    try {
      final response = await api.listings(
        query: {...query, 'page': '$page'},
        refresh: refresh,
        // A stale extra page must not leave removed products in the fresh list.
        onCached: page == 1 ? accept : null,
      );
      accept(response);
    } catch (_) {
      if (!current()) return;
      failed = true;
      // A server rejection must not leave a cached, withdrawn listing visible.
      if (page == 1) {
        items = const [];
        stale = false;
      }
    } finally {
      if (current()) {
        loading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    super.dispose();
  }
}
