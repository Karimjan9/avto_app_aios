import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/listing_query.dart';
import '../filters/market_filters.dart';
import '../l10n/app_strings.dart';
import '../marketplace_api.dart';
import '../widgets/category_switch.dart';
import 'home_artwork.dart';
import 'home_feed_controller.dart';
import 'home_text.dart';

class HomeCollection {
  const HomeCollection(this.title, this.filters, [this.query = const {}]);
  final String title;
  final MarketFilters filters;
  final Map<String, String> query;
}

class MarketplaceHomeSection extends StatefulWidget {
  const MarketplaceHomeSection({
    super.key,
    required this.api,
    required this.filters,
    this.listingsEnabled = true,
    this.collection = false,
    this.queryOverrides = const {},
    this.recent = const [],
    this.favoriteIds = const {},
    this.onToggleFavorite,
    this.onOpenListing,
    this.onConditionChanged,
    this.onPartCategoryChanged,
    this.onRegionChanged,
    this.onBrowse,
  });

  final MarketplaceApi api;
  final MarketFilters filters;
  final bool listingsEnabled, collection;
  final Map<String, String> queryOverrides;
  final List<Listing> recent;
  final Set<int> favoriteIds;
  final ValueChanged<Listing>? onToggleFavorite, onOpenListing;
  final ValueChanged<ItemCondition>? onConditionChanged;
  final ValueChanged<PartCategory>? onPartCategoryChanged;
  final ValueChanged<String?>? onRegionChanged;
  final ValueChanged<HomeCollection>? onBrowse;

  @override
  State<MarketplaceHomeSection> createState() => _MarketplaceHomeSectionState();
}

class _MarketplaceHomeSectionState extends State<MarketplaceHomeSection> {
  late HomeFeedController _feed;
  bool _unsupported = false;
  bool get _parts => widget.filters.category == MarketCategory.parts;
  ItemCondition get _condition =>
      widget.filters.parts.condition == ItemCondition.all
      ? ItemCondition.newItems
      : widget.filters.parts.condition;
  MarketFilters get _effectiveFilters => _parts
      ? widget.filters.copyWith(
          parts: widget.filters.parts.copyWith(condition: _condition),
        )
      : widget.filters;

  @override
  void initState() {
    super.initState();
    _feed = HomeFeedController(widget.api);
    _configure();
  }

  @override
  void didUpdateWidget(MarketplaceHomeSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.api != widget.api) {
      _feed.dispose();
      _feed = HomeFeedController(widget.api);
    }
    _configure();
  }

  void _configure() {
    _unsupported = false;
    Map<String, String>? query;
    if (widget.listingsEnabled) {
      try {
        query = {
          ...listingQuery(_effectiveFilters, ''),
          'sort': 'newest',
          'per_page': '20',
          ...widget.queryOverrides,
        };
      } on UnsupportedMarketFilter {
        _unsupported = true;
      }
    }
    unawaited(_feed.configure(query));
  }

  @override
  void dispose() {
    _feed.dispose();
    super.dispose();
  }

  void _browse(
    String title, [
    Map<String, String> query = const {},
    MarketFilters? filters,
  ]) => widget.onBrowse?.call(
    HomeCollection(title, filters ?? _effectiveFilters, query),
  );

  void _comingSoon(HomeText title) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: const Color(0xFFF3F5FA),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title.of(context),
              style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Text(HomeText.serviceSoon.of(context), textAlign: TextAlign.center),
            const SizedBox(height: 20),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(HomeText.close.of(context)),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _feed,
    builder: (context, _) => RefreshIndicator(
      onRefresh: _feed.refresh,
      color: const Color(0xFF08758C),
      child: CustomScrollView(
        key: PageStorageKey(
          'market-home-${widget.collection}-${widget.filters.category.name}',
        ),
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          if (!widget.collection)
            SliverToBoxAdapter(
              child: Column(
                children: [
                  if (_parts) ...[
                    _conditionSwitch(),
                    const SizedBox(height: 18),
                  ],
                  _shortcuts(),
                  const SizedBox(height: 24),
                  if (widget.listingsEnabled)
                    _heading(
                      HomeText.arrivals.of(context),
                      onTap: () => _browse(HomeText.arrivals.of(context)),
                    ),
                ],
              ),
            ),
          if (widget.listingsEnabled) ...[
            if (_feed.stale)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    context.tr(AppText.cachedResults),
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF667184),
                    ),
                  ),
                ),
              ),
            if (_feed.loading && _feed.items.isEmpty)
              SliverToBoxAdapter(child: _loadingCards()),
            if ((_unsupported || _feed.items.isEmpty) && !_feed.loading)
              SliverToBoxAdapter(child: _emptyState()),
            if (_feed.items.isNotEmpty)
              _grid(
                widget.collection ? _feed.items : _feed.items.take(2).toList(),
              ),
          ],
          if (!widget.collection) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: _banner(),
              ),
            ),
            if (widget.listingsEnabled && _feed.items.length > 2)
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _heading(
                      (_parts ? HomeText.moreParts : HomeText.moreCars).of(
                        context,
                      ),
                      onTap: () => _browse(
                        (_parts ? HomeText.moreParts : HomeText.moreCars).of(
                          context,
                        ),
                      ),
                    ),
                    _shelf(_feed.items.skip(2).take(12).toList()),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            if (widget.listingsEnabled &&
                widget.recent.any(
                  (row) => row.section == (_parts ? 'parts' : 'cars'),
                ))
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _heading(context.tr(AppText.recentlyViewed)),
                    _shelf(
                      widget.recent
                          .where(
                            (row) => row.section == (_parts ? 'parts' : 'cars'),
                          )
                          .take(10)
                          .toList(),
                      recent: true,
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            if (widget.onRegionChanged != null)
              SliverToBoxAdapter(child: _regionPicker()),
          ],
          if (widget.collection && _feed.items.isNotEmpty && _feed.hasMore)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: _feed.loading
                      ? const CircularProgressIndicator()
                      : TextButton(
                          onPressed: _feed.more,
                          child: Text(
                            context.tr(
                              _feed.failed ? AppText.retry : AppText.loadMore,
                            ),
                          ),
                        ),
                ),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 20)),
        ],
      ),
    ),
  );

  Widget _conditionSwitch() => Center(
    child: SizedBox(
      width: 256,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final entry in [
            (ItemCondition.newItems, HomeText.newItems),
            (ItemCondition.used, HomeText.used),
          ])
            Flexible(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Semantics(
                  selected: _condition == entry.$1,
                  child: _Surface(
                    radius: 28,
                    color: _condition == entry.$1
                        ? const Color(0xFF08758C)
                        : null,
                    child: InkWell(
                      key: ValueKey('home-condition-${entry.$1.name}'),
                      borderRadius: BorderRadius.circular(28),
                      onTap: () => widget.onConditionChanged?.call(entry.$1),
                      child: Container(
                        constraints: const BoxConstraints(
                          minWidth: 94,
                          minHeight: 44,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 10,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          entry.$2.of(context),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                            color: _condition == entry.$1
                                ? Colors.white
                                : const Color(0xFF171C23),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _shortcuts() {
    final entries = _parts
        ? [
            HomeText.brakes,
            HomeText.suspension,
            HomeText.electrical,
            HomeText.filters,
            HomeText.body,
          ]
        : [
            HomeText.leasing,
            HomeText.auctions,
            HomeText.showroom,
            HomeText.listings,
            HomeText.orders,
          ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
        final width = math.max(
          (constraints.maxWidth - 24) / 5,
          64.0 * math.min(scale, 1.35),
        );
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < entries.length; i++)
                Padding(
                  padding: EdgeInsets.only(right: i == 4 ? 0 : 6),
                  child: SizedBox(
                    width: width,
                    child: InkWell(
                      key: ValueKey('home-shortcut-${entries[i].name}'),
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => _shortcut(entries[i]),
                      child: Column(
                        children: [
                          Container(
                            width: width,
                            height: width,
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 1.5,
                              ),
                              color: const Color(0xFFE3E6ED),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x223F4B65),
                                  blurRadius: 5,
                                  offset: Offset(0, 3),
                                ),
                              ],
                            ),
                            child: ClipOval(
                              child: HomeArtwork(index: i + (_parts ? 5 : 0)),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            entries[i].of(context),
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            style: const TextStyle(
                              fontSize: 11,
                              height: 1.15,
                              color: Color(0xFF171C23),
                            ),
                          ),
                          if (!_parts && (i < 2 || i == 4))
                            Text(
                              HomeText.soon.of(context),
                              style: const TextStyle(
                                fontSize: 9,
                                color: Color(0xFF747F8E),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  void _shortcut(HomeText action) {
    switch (action) {
      case HomeText.leasing || HomeText.auctions || HomeText.orders:
        _comingSoon(action);
      case HomeText.showroom:
        _browse(
          action.of(context),
          const {},
          widget.filters.copyWith(
            cars: widget.filters.cars.copyWith(
              condition: ItemCondition.newItems,
              seller: SellerType.business,
              saleFormat: SaleFormat.listing,
            ),
          ),
        );
      case HomeText.listings:
        _browse(action.of(context), {'offer_type': 'sale'});
      case HomeText.brakes:
        _browse(action.of(context), {'part_category': 'brakes'});
      case HomeText.filters:
        _browse(
          action.of(context),
          {'q': HomeText.filterSearch.of(context)},
          _effectiveFilters.copyWith(
            parts: _effectiveFilters.parts.copyWith(
              partCategory: PartCategory.all,
              query: '',
            ),
          ),
        );
      case HomeText.suspension:
        widget.onPartCategoryChanged?.call(PartCategory.suspension);
      case HomeText.electrical:
        widget.onPartCategoryChanged?.call(PartCategory.electrics);
      case HomeText.body:
        widget.onPartCategoryChanged?.call(PartCategory.body);
      default:
        break;
    }
  }

  Widget _heading(String title, {VoidCallback? onTap}) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 20,
              height: 1.15,
              fontWeight: FontWeight.w800,
              letterSpacing: -.4,
            ),
          ),
        ),
        if (onTap != null)
          SizedBox(
            width: 40,
            height: 40,
            child: IconButton(
              tooltip: HomeText.all.of(context),
              onPressed: onTap,
              icon: const Icon(Icons.chevron_right_rounded, size: 25),
            ),
          ),
      ],
    ),
  );

  Widget _grid(List<Listing> items) => SliverLayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final columns = constraints.crossAxisExtent < 340 && scale > 1.35 ? 1 : 2;
      final width =
          (constraints.crossAxisExtent - (columns - 1) * 10) / columns;
      return SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: 10,
          mainAxisSpacing: 12,
          mainAxisExtent: _cardHeight(width, scale),
        ),
        delegate: SliverChildBuilderDelegate(
          (context, i) => _card(items[i]),
          childCount: items.length,
        ),
      );
    },
  );

  double _cardHeight(double width, double scale) =>
      width * .64 + 16 + 64 * scale;

  Widget _shelf(List<Listing> items, {bool recent = false}) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final width = math.max(122.0 * scale, (constraints.maxWidth - 20) / 3);
      return SizedBox(
        height: _cardHeight(width, scale),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, i) => SizedBox(
            width: width,
            child: _card(items[i], recent: recent),
          ),
        ),
      );
    },
  );

  Widget _card(Listing listing, {bool recent = false}) => _Surface(
    key: ValueKey('${recent ? 'recent' : 'listing'}-${listing.id}'),
    radius: 17,
    child: InkWell(
      onTap: () => widget.onOpenListing?.call(listing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1 / .64,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (listing.imageUrl != null)
                  LayoutBuilder(
                    builder: (context, constraints) => Image.network(
                      listing.imageUrl!,
                      fit: BoxFit.contain,
                      cacheWidth:
                          (constraints.maxWidth *
                                  MediaQuery.devicePixelRatioOf(context))
                              .ceil()
                              .clamp(120, 900),
                      excludeFromSemantics: true,
                      errorBuilder: (_, _, _) => _photoPlaceholder(),
                    ),
                  )
                else
                  _photoPlaceholder(),
                Positioned(
                  top: 0,
                  right: 0,
                  child: IconButton(
                    key: ValueKey(
                      '${recent ? 'recent' : 'listing'}-favorite-${listing.id}',
                    ),
                    tooltip: context.tr(
                      widget.favoriteIds.contains(listing.id)
                          ? AppText.removeFavorite
                          : AppText.addFavorite,
                    ),
                    onPressed: () => widget.onToggleFavorite?.call(listing),
                    iconSize: 21,
                    icon: Icon(
                      widget.favoriteIds.contains(listing.id)
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: widget.favoriteIds.contains(listing.id)
                          ? const Color(0xFF08758C)
                          : const Color(0xFF171C23),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 2, 8, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (listing.condition == 'new' || listing.condition == 'used')
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: listing.condition == 'new'
                          ? const Color(0xFFCDEBF3)
                          : const Color(0xFFE4E6EB),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      (listing.condition == 'new'
                              ? HomeText.newItems
                              : HomeText.used)
                          .of(context),
                      style: const TextStyle(
                        fontSize: 10,
                        height: 1.15,
                        color: Color(0xFF145C70),
                      ),
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  listing.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, height: 1.2),
                ),
                const SizedBox(height: 4),
                Text(
                  listing.formattedPrice.replaceAll(
                    'so‘m',
                    HomeText.sum.of(context),
                  ),
                  maxLines: 2,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _photoPlaceholder() => ColoredBox(
    color: const Color(0xFFF0F2F7),
    child: Center(
      child: Icon(
        _parts ? Icons.settings_outlined : Icons.directions_car_outlined,
        color: const Color(0xFFA5AEBD),
        size: 45,
      ),
    ),
  );

  Widget _banner() => _Surface(
    radius: 14,
    color: const Color(0xFF687482),
    child: InkWell(
      key: ValueKey(_parts ? 'home-parts-banner' : 'home-cars-banner'),
      onTap: () => _parts
          ? _browse(HomeText.maintenance.of(context), {
              'part_category': 'engine',
            })
          : _comingSoon(HomeText.auctions),
      child: LayoutBuilder(
        builder: (context, constraints) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 100),
          child: Stack(
            children: [
              Positioned.fill(
                child: Image.asset(
                  'assets/images/home/${_parts ? 'parts' : 'cars'}-banner.webp',
                  fit: BoxFit.cover,
                  cacheWidth: 1100,
                  excludeFromSemantics: true,
                ),
              ),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0x70212B39), Color(0x00212B39)],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(13),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: constraints.maxWidth * .52,
                      child: Text(
                        (_parts ? HomeText.maintenance : HomeText.auctionBanner)
                            .of(context),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          height: 1.05,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Container(
                          width: 34,
                          height: 25,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .24),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Icon(
                            Icons.arrow_forward_rounded,
                            color: Colors.white,
                            size: 21,
                          ),
                        ),
                        if (!_parts) ...[
                          const SizedBox(width: 7),
                          Text(
                            HomeText.soon.of(context),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _loadingCards() => Semantics(
    label: context.tr(AppText.loadingListings),
    child: Row(
      children: [
        for (var i = 0; i < 2; i++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: i == 0 ? 10 : 0),
              child: _Surface(
                radius: 17,
                child: const SizedBox(
                  height: 205,
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _emptyState() => _Surface(
    radius: 17,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        children: [
          Icon(
            _parts ? Icons.settings_outlined : Icons.directions_car_outlined,
            size: 36,
            color: const Color(0xFF798697),
          ),
          const SizedBox(height: 12),
          Text(
            _unsupported
                ? context.tr(AppText.unsupportedFilter)
                : _feed.failed
                ? context.tr(AppText.listingLoadError)
                : HomeText.empty.of(context),
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          if (_feed.failed)
            TextButton(
              onPressed: _feed.refresh,
              child: Text(context.tr(AppText.retry)),
            )
          else
            Text(
              HomeText.emptyHint.of(context),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Color(0xFF747F8E)),
            ),
        ],
      ),
    ),
  );

  Widget _regionPicker() {
    final region = _parts
        ? widget.filters.parts.region
        : widget.filters.cars.region;
    return _Surface(
      radius: 16,
      child: ListTile(
        key: const ValueKey('home-region-picker'),
        leading: const Icon(Icons.location_on_outlined, size: 21),
        title: Text(
          context.tr(AppText.listingsInRegion),
          style: const TextStyle(fontSize: 13),
        ),
        subtitle: Text(
          context.tr(MarketFilterOptions.regions[region] ?? AppText.allRegions),
          style: const TextStyle(fontSize: 12),
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => showModalBottomSheet<void>(
          context: context,
          showDragHandle: true,
          builder: (context) => SafeArea(
            child: ListView(
              children: [
                ListTile(
                  title: Text(context.tr(AppText.allRegions)),
                  onTap: () {
                    Navigator.pop(context);
                    widget.onRegionChanged?.call(null);
                  },
                ),
                for (final entry in MarketFilterOptions.regions.entries)
                  ListTile(
                    key: ValueKey('home-region-${entry.key}'),
                    title: Text(context.tr(entry.value)),
                    selected: region == entry.key,
                    onTap: () {
                      Navigator.pop(context);
                      widget.onRegionChanged?.call(entry.key);
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The glass appearance uses a gradient, avoiding a blur layer per product.
class _Surface extends StatelessWidget {
  const _Surface({
    super.key,
    required this.child,
    required this.radius,
    this.color,
  });
  final Widget child;
  final double radius;
  final Color? color;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0D485875),
          blurRadius: 8,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: Material(
      color: color ?? Colors.transparent,
      borderRadius: BorderRadius.circular(radius),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: Colors.white.withValues(alpha: .9)),
          gradient: color == null
              ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xBCFFFFFF),
                    Color(0x52FFFFFF),
                    Color(0x94FFFFFF),
                  ],
                )
              : null,
        ),
        child: child,
      ),
    ),
  );
}
