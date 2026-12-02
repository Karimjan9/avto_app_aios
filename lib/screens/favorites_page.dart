import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../favorites/favorites_controller.dart';
import '../favorites/favorites_text.dart';
import '../l10n/app_strings.dart';
import '../marketplace_api.dart';
import '../search/marketplace_search_controller.dart';
import '../widgets/glass_surface.dart';

const _ink = Color(0xFF171C22);
const _muted = Color(0xFF6A707A);

class FavoritesPage extends StatefulWidget {
  const FavoritesPage({
    super.key,
    required this.favorites,
    required this.api,
    required this.onOpenListing,
    this.onBrowse,
  });
  final MarketplaceSearchController favorites;
  final MarketplaceApi api;
  final ValueChanged<Listing> onOpenListing;
  final VoidCallback? onBrowse;
  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  late FavoritesController _controller;
  @override
  void initState() {
    super.initState();
    _controller = FavoritesController(
      api: widget.api,
      favorites: widget.favorites,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_controller.load());
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) => Scaffold(
      backgroundColor: const Color(0xFFF0F2F7),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF0F2F7),
        title: Text(context.tr(AppText.favorites)),
        actions: [
          IconButton(
            tooltip: FavoritesText.refresh.of(context),
            onPressed: _controller.loading ? null : _controller.refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _controller.refresh,
          child: CustomScrollView(
            key: const ValueKey('favorites-scroll'),
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${context.tr(AppText.favorites)} · ${_controller.count}',
                        key: const ValueKey('favorites-count'),
                        style: const TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          color: _ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        FavoritesText.device.of(context),
                        style: const TextStyle(color: _muted, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ),
              if (_controller.initializing)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(36),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ),
              if (!_controller.initializing && _controller.entries.isEmpty)
                SliverToBoxAdapter(
                  child: _EmptyFavorites(onBrowse: widget.onBrowse),
                ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList.separated(
                  itemCount: _controller.entries.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final entry = _controller.entries[index];
                    return _FavoriteCard(
                      key: ValueKey('favorite-card-${entry.id}'),
                      entry: entry,
                      onRemove: () => _controller.remove(entry.id),
                      onRetry: () => _controller.retry(entry.id),
                      onOpen: entry.canOpen
                          ? () => widget.onOpenListing(entry.listing!)
                          : null,
                    );
                  },
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
                sliver: SliverToBoxAdapter(
                  child: _controller.hasMore
                      ? OutlinedButton(
                          key: const ValueKey('favorites-more'),
                          onPressed: _controller.loading
                              ? null
                              : _controller.loadMore,
                          child: Text(FavoritesText.more.of(context)),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _FavoriteCard extends StatelessWidget {
  const _FavoriteCard({
    super.key,
    required this.entry,
    required this.onRemove,
    required this.onRetry,
    required this.onOpen,
  });
  final FavoriteEntry entry;
  final VoidCallback onRemove, onRetry;
  final VoidCallback? onOpen;
  @override
  Widget build(BuildContext context) {
    final listing = entry.listing;
    return GlassSurface(
      radius: 22,
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (listing != null) ...[
                    _FavoriteImage(listing: listing),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (listing?.section == 'cars' ||
                              listing?.section == 'parts') ...[
                            Text(
                              (listing!.section == 'cars'
                                      ? FavoritesText.cars
                                      : FavoritesText.parts)
                                  .of(context),
                              style: const TextStyle(
                                fontSize: 11,
                                color: _muted,
                              ),
                            ),
                            const SizedBox(height: 4),
                          ],
                          Text(
                            listing?.title ??
                                '${FavoritesText.listing.of(context)} #${entry.id}',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: _ink,
                            ),
                          ),
                          if (listing != null &&
                              entry.failure != FavoriteFailure.unavailable) ...[
                            const SizedBox(height: 7),
                            Text(
                              listing.formattedPrice,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: _ink,
                              ),
                            ),
                            if (listing.city.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                listing.city,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: _muted,
                                ),
                              ),
                            ],
                          ],
                        ],
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 42,
                    child: IconButton(
                      key: ValueKey('favorite-remove-${entry.id}'),
                      tooltip: context.tr(AppText.removeFavorite),
                      onPressed: onRemove,
                      icon: const Icon(
                        Icons.favorite_rounded,
                        color: _ink,
                        size: 24,
                      ),
                    ),
                  ),
                ],
              ),
              if (entry.loading)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: LinearProgressIndicator(
                    minHeight: 2,
                    semanticsLabel: FavoritesText.loading.of(context),
                  ),
                ),
              if (entry.failure != null || entry.stale || entry.offline) ...[
                const SizedBox(height: 10),
                Text(
                  switch (entry.failure) {
                    FavoriteFailure.unavailable => FavoritesText.unavailable.of(
                      context,
                    ),
                    FavoriteFailure.network => FavoritesText.network.of(
                      context,
                    ),
                    null => FavoritesText.cached.of(context),
                  },
                  style: const TextStyle(
                    color: _muted,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
                if (entry.failure != FavoriteFailure.unavailable &&
                    !entry.loading)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      key: ValueKey('favorite-retry-${entry.id}'),
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh, size: 17),
                      label: Text(FavoritesText.retry.of(context)),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FavoriteImage extends StatelessWidget {
  const _FavoriteImage({required this.listing});
  final Listing listing;
  @override
  Widget build(BuildContext context) {
    final fallback = Center(
      child: Icon(
        listing.section == 'cars'
            ? Icons.directions_car_outlined
            : Icons.settings_outlined,
        color: _muted,
        size: 28,
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 78,
        height: 84,
        color: const Color(0xFFE1E4EA),
        child: listing.imageUrl == null
            ? fallback
            : Image.network(
                listing.imageUrl!,
                fit: BoxFit.cover,
                cacheWidth: (78 * MediaQuery.devicePixelRatioOf(context))
                    .round(),
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}

class _EmptyFavorites extends StatelessWidget {
  const _EmptyFavorites({this.onBrowse});
  final VoidCallback? onBrowse;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(28, 40, 28, 30),
    child: Column(
      children: [
        const Icon(Icons.favorite_border_rounded, size: 58, color: _muted),
        const SizedBox(height: 20),
        Text(
          FavoritesText.empty.of(context),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: _ink,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          FavoritesText.emptyHint.of(context),
          textAlign: TextAlign.center,
          style: const TextStyle(color: _muted, height: 1.4),
        ),
        if (onBrowse != null) ...[
          const SizedBox(height: 22),
          FilledButton(
            onPressed: onBrowse,
            style: FilledButton.styleFrom(backgroundColor: _ink),
            child: Text(FavoritesText.browse.of(context)),
          ),
        ],
      ],
    ),
  );
}
