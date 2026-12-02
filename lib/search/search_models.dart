import '../marketplace_api.dart';

enum SearchScope { all, parts, cars }

enum SearchFailure { load, unsupportedFilter }

class SearchHistoryEntry {
  const SearchHistoryEntry({required this.query, this.scope = SearchScope.all});

  final String query;
  final SearchScope scope;
}

class SearchResults {
  const SearchResults({
    this.items = const [],
    this.loading = false,
    this.error,
    this.hasMore = false,
    this.total,
    this.stale = false,
    this.offline = false,
  });

  final List<Listing> items;
  final bool loading;
  final SearchFailure? error;
  final bool hasMore;
  final int? total;
  final bool stale;
  final bool offline;

  SearchResults copyWith({bool? loading, SearchFailure? error}) =>
      SearchResults(
        items: items,
        loading: loading ?? this.loading,
        error: error,
        hasMore: hasMore,
        total: total,
        stale: stale,
        offline: offline,
      );
}
