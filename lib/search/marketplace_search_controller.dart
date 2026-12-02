import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/listing_query.dart';
import '../filters/market_filters.dart';
import '../marketplace_api.dart';
import '../widgets/category_switch.dart';
import 'search_favorites_store.dart';
import 'search_history_store.dart';
import 'search_models.dart';

export 'search_favorites_store.dart';
export 'search_history_store.dart';
export 'search_models.dart';

/// Global search keeps each category independent, including failures and pages.
/// The shared API belongs to the app and is never closed by this controller.
class MarketplaceSearchController extends ChangeNotifier {
  MarketplaceSearchController({
    required this._api,
    this._filters = const MarketFilters(),
    SearchHistoryStore? historyStore,
    SearchFavoritesStore? favoritesStore,
    this.debounce = const Duration(milliseconds: 250),
    this.listingsEnabled = true,
  }) : _historyStore = historyStore ?? PreferencesSearchHistoryStore(),
       _favoritesStore = favoritesStore ?? PreferencesSearchFavoritesStore();

  final MarketplaceApi _api;
  final SearchHistoryStore _historyStore;
  final SearchFavoritesStore _favoritesStore;
  final Duration debounce;

  /// Keeps local search history available while live listings are hidden.
  final bool listingsEnabled;
  MarketFilters _filters;
  Timer? _timer;
  int _generation = 0;
  bool _disposed = false;
  final _requests = {MarketCategory.cars: 0, MarketCategory.parts: 0};
  final _pages = {MarketCategory.cars: 1, MarketCategory.parts: 1};
  final _failedAppends = {
    MarketCategory.cars: false,
    MarketCategory.parts: false,
  };

  String _query = '';
  SearchScope _scope = SearchScope.all;
  SearchResults _cars = const SearchResults();
  SearchResults _parts = const SearchResults();
  List<SearchHistoryEntry> _history = const [];
  Future<void>? _historyLoad;
  Future<void>? _favoritesLoad;
  Future<void> _writes = Future.value();
  bool _loadingHistory = false;
  bool _favoritesLoaded = false;
  bool _loadingFavorites = false;
  Set<int> _favoriteIds = const {};

  String get query => _query;
  SearchScope get scope => _scope;
  SearchResults get cars => _cars;
  SearchResults get parts => _parts;
  List<SearchHistoryEntry> get history => _history;
  bool get loadingHistory => _loadingHistory;
  Set<int> get favoriteIds => _favoriteIds;
  bool get favoritesLoaded => _favoritesLoaded;
  bool get loadingFavorites => _loadingFavorites;

  SearchResults resultsFor(MarketCategory category) =>
      category == MarketCategory.cars ? _cars : _parts;

  Future<void> loadHistory() => _historyLoad ??= _readHistory();

  Future<void> loadFavorites() => _favoritesLoad ??= _readFavorites();

  Future<void> _readFavorites() async {
    _loadingFavorites = true;
    try {
      final ids = await _favoritesStore.read();
      if (!_disposed) {
        _favoriteIds = Set.unmodifiable(ids);
        _emit();
      }
    } catch (_) {
      // Optional preferences never block live listings.
    } finally {
      _favoritesLoaded = true;
      _loadingFavorites = false;
      _emit();
    }
  }

  Future<void> toggleFavorite(Listing item) async {
    if (_disposed || item.id <= 0) return;
    await loadFavorites();
    if (_disposed) return;
    final ids = Set<int>.of(_favoriteIds);
    if (!ids.remove(item.id)) ids.add(item.id);
    _favoriteIds = Set.unmodifiable(ids);
    _emit();
    return _queueWrite(() => _favoritesStore.write(ids));
  }

  /// Removing an unavailable listing needs only its saved ID, not a stale card.
  Future<void> removeFavorite(int id) async {
    if (_disposed || id <= 0) return;
    await loadFavorites();
    if (_disposed || !_favoriteIds.contains(id)) return;
    final ids = Set<int>.of(_favoriteIds)..remove(id);
    _favoriteIds = Set.unmodifiable(ids);
    _emit();
    return _queueWrite(() => _favoritesStore.write(ids));
  }

  /// Pending preference writes may finish after the overlay or app is hidden.
  Future<void> flush() async {
    await Future.wait([?_historyLoad, ?_favoritesLoad]);
    await _writes;
  }

  Future<void> _queueWrite(Future<void> Function() write) {
    _writes = _writes.then((_) async {
      try {
        await write();
      } catch (_) {
        // Preserve browsing if device preferences are temporarily unavailable.
      }
    });
    return _writes;
  }

  Future<void> _readHistory() async {
    _loadingHistory = true;
    _emit();
    try {
      final entries = await _historyStore.read();
      if (!_disposed) _history = List.unmodifiable(entries);
    } catch (_) {
      // History failure does not affect results.
    } finally {
      _loadingHistory = false;
      _emit();
    }
  }

  void setQuery(String value) {
    if (_disposed || value == _query) return;
    _configureQuery(value);
    if (!listingsEnabled || normalizeSearchQuery(value).isEmpty) return;
    _timer = Timer(debounce, () => unawaited(_search()));
  }

  void _configureQuery(String value) {
    _query = value;
    _generation++;
    _timer?.cancel();
    _timer = null;
    _pages.updateAll((_, _) => 1);
    _failedAppends.updateAll((_, _) => false);
    final loading = listingsEnabled && normalizeSearchQuery(value).isNotEmpty;
    _cars = SearchResults(loading: loading);
    _parts = SearchResults(loading: loading);
    _emit();
  }

  /// Explicit submission records actual usage; typing never fills history with
  /// partial prefixes. Both categories are requested together for every scope.
  Future<void> submit([String? value]) async {
    if (_disposed) return;
    if (value != null && value != _query) _configureQuery(value);
    _timer?.cancel();
    _timer = null;
    final query = normalizeSearchQuery(_query);
    if (query.isEmpty) return;
    final entry = SearchHistoryEntry(query: query, scope: _scope);
    final search = _search();
    await _remember(entry);
    await search;
  }

  void setScope(SearchScope value) {
    if (_disposed || _scope == value) return;
    _scope = value;
    _emit();
  }

  void updateFilters(MarketFilters filters) {
    if (_disposed) return;
    _filters = filters;
    if (normalizeSearchQuery(_query).isEmpty) return;
    _configureQuery(_query);
    unawaited(_search());
  }

  Future<void> selectRecent(SearchHistoryEntry entry) {
    setScope(entry.scope);
    return submit(entry.query);
  }

  Future<void> _remember(SearchHistoryEntry entry) async {
    await loadHistory();
    if (_disposed) return;
    final key = entry.query.toLowerCase();
    _history = List.unmodifiable(
      [
        entry,
        ..._history.where((item) => item.query.toLowerCase() != key),
      ].take(PreferencesSearchHistoryStore.maxEntries),
    );
    _emit();
    final snapshot = _history;
    await _queueWrite(() => _historyStore.write(snapshot));
  }

  Future<void> clearHistory() async {
    await loadHistory();
    if (_disposed) return;
    _history = const [];
    _emit();
    await _queueWrite(() => _historyStore.write(const []));
  }

  void clear() {
    if (!_disposed) _configureQuery('');
  }

  Future<void> _search() async {
    if (_disposed || normalizeSearchQuery(_query).isEmpty) return;
    _failedAppends.updateAll((_, _) => false);
    final generation = _generation;
    await Future.wait([
      _load(MarketCategory.cars, generation: generation),
      _load(MarketCategory.parts, generation: generation),
    ]);
  }

  Future<void> retry(MarketCategory category) => _load(
    category,
    generation: _generation,
    refresh: true,
    more: _failedAppends[category]!,
  );

  Future<void> loadMore(MarketCategory category) =>
      _load(category, generation: _generation, more: true);

  Future<void> _load(
    MarketCategory category, {
    required int generation,
    bool refresh = false,
    bool more = false,
  }) async {
    if (_disposed || !listingsEnabled || normalizeSearchQuery(_query).isEmpty) {
      return;
    }
    final previous = resultsFor(category);
    if (more && (previous.loading || !previous.hasMore)) return;
    final request = _requests.update(category, (value) => value + 1);
    bool current() =>
        !_disposed &&
        generation == _generation &&
        request == _requests[category];
    final page = more ? _pages[category]! + 1 : 1;
    _setResults(category, previous.copyWith(loading: true));
    try {
      final query = listingQuery(
        _filters.copyWith(category: category),
        normalizeSearchQuery(_query),
      );
      void accept(MarketplaceResponse response) {
        if (!current()) return;
        final rows = (response.data['data'] as List)
            .map(
              (json) =>
                  Listing.fromJson(json as Map<String, dynamic>, _api.baseUri),
            )
            .toList();
        final meta = response.data['meta'] as Map;
        final items = {
          for (final item in [if (more) ...previous.items, ...rows])
            item.id: item,
        }.values.toList();
        _pages[category] = page;
        _failedAppends[category] = false;
        _setResults(
          category,
          SearchResults(
            items: List.unmodifiable(items),
            loading: true,
            hasMore: page < (meta['last_page'] as int),
            total: meta['total'] is int ? meta['total'] as int : null,
            stale: response.stale || (more && previous.stale),
            offline: response.offline || (more && previous.offline),
          ),
        );
      }

      accept(
        await _api.listings(
          query: {...query, 'page': '$page', 'per_page': '6'},
          refresh: refresh,
          onCached: more ? null : accept,
        ),
      );
    } on UnsupportedMarketFilter {
      if (current()) {
        _failedAppends[category] = false;
        _setResults(
          category,
          const SearchResults(error: SearchFailure.unsupportedFilter),
        );
      }
    } catch (_) {
      if (current()) {
        _failedAppends[category] = more;
        _setResults(
          category,
          resultsFor(category)
              .copyWith(loading: false, error: SearchFailure.load),
        );
      }
    } finally {
      if (current()) {
        final result = resultsFor(category);
        _setResults(
          category,
          result.copyWith(loading: false, error: result.error),
        );
      }
    }
  }

  void _setResults(MarketCategory category, SearchResults value) {
    if (category == MarketCategory.cars) {
      _cars = value;
    } else {
      _parts = value;
    }
    _emit();
  }

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _timer?.cancel();
    super.dispose();
  }
}
