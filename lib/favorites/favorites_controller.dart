import 'dart:async';
import 'dart:collection';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../marketplace_api.dart';
import '../search/marketplace_search_controller.dart';

enum FavoriteFailure { unavailable, network }

@immutable
class FavoriteEntry {
  const FavoriteEntry(
    this.id, {
    this.listing,
    this.loading = false,
    this.failure,
    this.stale = false,
    this.offline = false,
  });
  final int id;
  final Listing? listing;
  final bool loading, stale, offline;
  final FavoriteFailure? failure;
  bool get canOpen => listing != null && failure != FavoriteFailure.unavailable;
}

class _FavoriteJob {
  _FavoriteJob(this.id, this.version);
  final int id, version;
  final done = Completer<void>();
}

/// Read-only detail state for the IDs owned by the app's shared favorites.
/// The page never creates a second favorites store or a second selection set.
class FavoritesController extends ChangeNotifier {
  FavoritesController({
    required this.api,
    required this.favorites,
    this.pageSize = 20,
    this.maxConcurrent = 4,
  }) : assert(pageSize > 0),
       assert(maxConcurrent > 0),
       _limit = pageSize {
    favorites.addListener(_sharedChanged);
  }
  final MarketplaceApi api;
  final MarketplaceSearchController favorites;
  final int pageSize, maxConcurrent;
  final _states = <int, FavoriteEntry>{};
  final _versions = <int, int>{};
  final Queue<_FavoriteJob> _queue = Queue();
  List<int> _ids = const [];
  int _limit, _active = 0;
  bool _disposed = false, _started = false, initializing = true;
  Future<void>? _load;

  int get count => favorites.favoriteIds.length;
  List<FavoriteEntry> get entries => List.unmodifiable(
    _ids
        .take(_limit)
        .map((id) => _states[id] ?? FavoriteEntry(id, loading: true)),
  );
  bool get hasMore => _ids.length > _limit;
  bool get loading => initializing || entries.any((entry) => entry.loading);

  Future<void> load() => _load ??= _initialize();
  Future<void> _initialize() async {
    _started = true;
    await favorites.loadFavorites();
    if (_disposed) return;
    initializing = false;
    _sync();
    await _waitVisible();
  }

  void _sharedChanged() {
    if (_started && !initializing && !_disposed) _sync();
  }

  void _sync() {
    final next = favorites.favoriteIds.toList().reversed.toList();
    if (!listEquals(_ids, next)) {
      final removed = _ids.where((id) => !favorites.favoriteIds.contains(id));
      for (final id in removed) {
        _versions[id] = (_versions[id] ?? 0) + 1;
        _states.remove(id);
      }
      _ids = next;
    }
    for (final id in _ids.take(_limit)) {
      if (!_states.containsKey(id)) _enqueue(id);
    }
    _emit();
  }

  Future<void> _waitVisible() async {
    // load() waits for the jobs it started; later favorite changes remain live
    // through the shared listener without holding the initial page open.
    final pending = <Future<void>>[];
    for (final job in _jobs.values) {
      if (_ids.take(_limit).contains(job.id)) pending.add(job.done.future);
    }
    await Future.wait(pending);
  }

  final _jobs = <int, _FavoriteJob>{};
  Future<void> refresh() async {
    await load();
    if (_disposed) return;
    final ids = _ids.take(_limit).toList();
    final work = ids.map(_enqueue).toList();
    _emit();
    await Future.wait(work);
  }

  Future<void> retry(int id) async {
    if (_disposed || !favorites.favoriteIds.contains(id)) return;
    final work = _enqueue(id);
    _emit();
    await work;
  }

  Future<void> loadMore() async {
    if (_disposed || initializing || !hasMore || loading) return;
    _limit = min(_ids.length, _limit + pageSize);
    _sync();
    await _waitVisible();
  }

  Future<void> remove(int id) => favorites.removeFavorite(id);

  Future<void> _enqueue(int id) {
    final previous = _states[id];
    final version = (_versions[id] ?? 0) + 1;
    _versions[id] = version;
    _states[id] = FavoriteEntry(
      id,
      listing: previous?.listing,
      loading: true,
      failure: previous?.failure == FavoriteFailure.unavailable
          ? FavoriteFailure.unavailable
          : null,
      stale: previous?.stale ?? false,
      offline: previous?.offline ?? false,
    );
    final job = _FavoriteJob(id, version);
    _jobs[id] = job;
    _queue.add(job);
    _pump();
    return job.done.future;
  }

  bool _current(_FavoriteJob job) =>
      !_disposed &&
      favorites.favoriteIds.contains(job.id) &&
      _versions[job.id] == job.version;
  void _pump() {
    while (!_disposed && _active < maxConcurrent && _queue.isNotEmpty) {
      final job = _queue.removeFirst();
      if (!_current(job)) {
        if (_jobs[job.id] == job) _jobs.remove(job.id);
        if (!job.done.isCompleted) job.done.complete();
        continue;
      }
      _active++;
      unawaited(_run(job));
    }
  }

  Future<void> _run(_FavoriteJob job) async {
    try {
      final response = await api.detail(
        job.id,
        refresh: true,
        onCached: (cached) {
          if (!_current(job)) return;
          try {
            final listing = _listing(cached, job.id);
            _states[job.id] = FavoriteEntry(
              job.id,
              listing: listing,
              loading: true,
              failure:
                  (listing.status != null && listing.status != 'published') ||
                      _states[job.id]?.failure == FavoriteFailure.unavailable
                  ? FavoriteFailure.unavailable
                  : null,
              stale: true,
            );
            _emit();
          } catch (_) {
            /* Invalid old cache never replaces a fresh response. */
          }
        },
      );
      if (!_current(job)) return;
      final listing = _listing(response, job.id);
      final unavailable =
          (listing.status != null && listing.status != 'published') ||
          (response.stale &&
              _states[job.id]?.failure == FavoriteFailure.unavailable);
      _states[job.id] = FavoriteEntry(
        job.id,
        listing: listing,
        failure: unavailable ? FavoriteFailure.unavailable : null,
        stale: response.stale,
        offline: response.offline,
      );
    } catch (error) {
      if (!_current(job)) return;
      final unavailable =
          (error is MarketplaceException &&
              [403, 404, 410].contains(error.statusCode)) ||
          _states[job.id]?.failure == FavoriteFailure.unavailable;
      _states[job.id] = FavoriteEntry(
        job.id,
        listing: _states[job.id]?.listing,
        failure: unavailable
            ? FavoriteFailure.unavailable
            : FavoriteFailure.network,
        stale: _states[job.id]?.listing != null,
      );
    } finally {
      _active--;
      if (_jobs[job.id] == job) _jobs.remove(job.id);
      if (!job.done.isCompleted) job.done.complete();
      _pump();
      _emit();
    }
  }

  Listing _listing(MarketplaceResponse response, int expectedId) {
    final listing = Listing.fromJson(
      Map<String, dynamic>.from(response.data['data'] as Map),
      api.baseUri,
    );
    if (listing.id != expectedId) {
      throw const FormatException('Listing ID mismatch');
    }
    return listing;
  }

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    favorites.removeListener(_sharedChanged);
    for (final job in _queue) {
      if (!job.done.isCompleted) job.done.complete();
    }
    _queue.clear();
    super.dispose();
  }
}
