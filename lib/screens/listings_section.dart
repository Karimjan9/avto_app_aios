import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../commerce/commerce_api.dart';
import '../commerce/commerce_text.dart';
import '../data/listing_query.dart';
import '../filters/market_filters.dart';
import '../l10n/app_strings.dart';
import '../marketplace_api.dart';
import '../search/marketplace_search_controller.dart';
import '../widgets/category_switch.dart';
import '../widgets/filter_icon.dart';
import '../widgets/glass_surface.dart';
import '../widgets/line_icon.dart';
import '../widgets/marketplace_icon.dart';

class ListingsSection extends StatefulWidget {
  const ListingsSection({
    super.key,
    required this.api,
    required this.filters,
    this.search = '',
    this.onPartCategoryChanged,
    this.onRegionChanged,
    this.recent = const [],
    this.favoriteIds = const {},
    this.onToggleFavorite,
    this.onOpenListing,
    this.listingsEnabled = true,
  });
  final MarketplaceApi api;
  final MarketFilters filters;
  final String search;
  final ValueChanged<PartCategory>? onPartCategoryChanged;
  final ValueChanged<String?>? onRegionChanged;
  final List<Listing> recent;
  final Set<int> favoriteIds;
  final ValueChanged<Listing>? onToggleFavorite;
  final ValueChanged<Listing>? onOpenListing;
  final bool listingsEnabled;

  @override
  State<ListingsSection> createState() => _ListingsSectionState();
}

class _ListingsSectionState extends State<ListingsSection> {
  List<Listing> _items = const [];
  Map<String, String> _query = const {};
  Timer? _debounce;
  int _generation = 0, _page = 1, _lastPage = 1;
  bool _loading = true, _stale = false;
  AppText? _error;

  @override
  void initState() {
    super.initState();
    _configure();
  }

  @override
  void didUpdateWidget(ListingsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.api != widget.api ||
        oldWidget.listingsEnabled != widget.listingsEnabled) {
      _query = const {};
    }
    _configure(debounce: oldWidget.search != widget.search);
  }

  void _configure({bool debounce = false}) {
    if (!widget.listingsEnabled) {
      _generation++;
      _debounce?.cancel();
      _query = const {};
      _items = const [];
      _loading = false;
      _stale = false;
      _error = null;
      return;
    }
    Map<String, String> query;
    try {
      query = listingQuery(widget.filters, widget.search);
    } on UnsupportedMarketFilter {
      _generation++;
      _debounce?.cancel();
      _query = const {};
      _items = const [];
      _loading = false;
      _error = AppText.unsupportedFilter;
      return;
    }
    if (mapEquals(query, _query)) return;
    _query = query;
    _generation++;
    _debounce?.cancel();
    _items = const [];
    _page = _lastPage = 1;
    _loading = true;
    _stale = false;
    _error = null;
    if (debounce) {
      _debounce = Timer(
        const Duration(milliseconds: 300),
        () => unawaited(_load()),
      );
    } else {
      unawaited(_load());
    }
  }

  Future<void> _load({bool refresh = false, bool more = false}) async {
    if (!widget.listingsEnabled || _query.isEmpty) return;
    _debounce?.cancel();
    final generation = ++_generation;
    final page = more ? _page + 1 : 1;
    setState(() {
      _loading = true;
      _error = null;
    });
    void accept(MarketplaceResponse response) {
      if (!mounted || generation != _generation) return;
      final rows = (response.data['data'] as List)
          .map(
            (item) => Listing.fromJson(
              item as Map<String, dynamic>,
              widget.api.baseUri,
            ),
          )
          .toList();
      setState(() {
        final previous = more ? _items : <Listing>[];
        _items = {
          for (final item in [...previous, ...rows]) item.id: item,
        }.values.toList();
        _page = page;
        _lastPage = (response.data['meta'] as Map)['last_page'] as int;
        _stale = response.stale || (more && _stale);
      });
    }

    try {
      final response = await widget.api.listings(
        query: {..._query, 'page': '$page'},
        refresh: refresh,
        // Do not append a stale page twice while pagination revalidates.
        onCached: more ? null : accept,
      );
      accept(response);
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() {
          if (!more) _items = const [];
          _error = AppText.listingLoadError;
        });
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  void dispose() {
    _generation++;
    _debounce?.cancel();
    super.dispose();
  }

  String? get _region => widget.filters.category == MarketCategory.parts
      ? widget.filters.parts.region
      : widget.filters.cars.region;

  void _openListing(Listing item) {
    if (widget.onOpenListing != null) {
      widget.onOpenListing!(item);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ListingDetailsPage(api: widget.api, id: item.id),
      ),
    );
  }

  Future<void> _chooseRegion() async {
    // A record distinguishes selecting all regions from dismissing the sheet.
    final selection = await showModalBottomSheet<({String? region})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF0F2F7),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * .68,
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFBFC4CE),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 8, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: _CatalogHeading(context.tr(AppText.chooseRegion)),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(sheetContext),
                      tooltip: MaterialLocalizations.of(sheetContext)
                          .closeButtonTooltip,
                      icon: const Icon(Icons.close, size: 22),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
                  children: [
                    for (final entry in <String?, AppText>{
                      null: AppText.allRegions,
                      ...MarketFilterOptions.regions,
                    }.entries)
                      ListTile(
                        key: ValueKey('home-region-${entry.key ?? 'all'}'),
                        title: Text(context.tr(entry.value)),
                        selected: _region == entry.key,
                        selectedColor: const Color(0xFF191D24),
                        trailing: _region == entry.key
                            ? const FilterIcon(FilterIconType.check, size: 24)
                            : null,
                        onTap: () =>
                            Navigator.pop(sheetContext, (region: entry.key)),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted && selection != null) {
      widget.onRegionChanged?.call(selection.region);
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
      final imageHeight = ((constraints.maxWidth - 10) / 2 * .76).clamp(
        96.0,
        220.0,
      );
      final cardHeight = imageHeight + 40 + 91 * textScale;
      final regionLabel = context.tr(
        MarketFilterOptions.regions[_region] ?? AppText.allRegions,
      );
      return RefreshIndicator(
        onRefresh: () => _load(refresh: true),
        child: CustomScrollView(
          key: const PageStorageKey('marketplace-listings'),
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(2, 4, 2, 14),
                child: _CatalogHeading(context.tr(AppText.catalogCategories)),
              ),
            ),
            SliverToBoxAdapter(child: _categoryShortcuts(context)),
            if (widget.listingsEnabled && widget.recent.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(2, 22, 2, 12),
                  child: _CatalogHeading(context.tr(AppText.recentlyViewed)),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 112 + 40 + 91 * textScale,
                  child: ListView.separated(
                    key: const ValueKey('home-recent-listings'),
                    scrollDirection: Axis.horizontal,
                    itemCount: widget.recent.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      final item = widget.recent[index];
                      return SizedBox(
                        width: 164,
                        child: _CatalogCard(
                          key: ValueKey('recent-listing-${item.id}'),
                          item: item,
                          imageHeight: 112,
                          favorite: widget.favoriteIds.contains(item.id),
                          favoriteKey: ValueKey('recent-favorite-${item.id}'),
                          onTap: () => _openListing(item),
                          onFavorite: widget.onToggleFavorite == null
                              ? null
                              : () => widget.onToggleFavorite!(item),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(2, 22, 2, 10),
                child: _CatalogHeading(context.tr(AppText.listingsInRegion)),
              ),
            ),
            SliverToBoxAdapter(
              child: GlassSurface(
                radius: 18,
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    key: const ValueKey('home-region-picker'),
                    borderRadius: BorderRadius.circular(18),
                    onTap: widget.onRegionChanged == null
                        ? null
                        : _chooseRegion,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          const FilterIcon(FilterIconType.location, size: 22),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              regionLabel,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF282C33),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const FilterIcon(
                            FilterIconType.chevronDown,
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (widget.listingsEnabled) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(2, 20, 2, 12),
                  child: _CatalogHeading(context.tr(AppText.freshListings)),
                ),
              ),
              if (_stale && _items.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      context.tr(AppText.cachedResults),
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF6F7582),
                      ),
                    ),
                  ),
                ),
              SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 12,
                  mainAxisExtent: cardHeight,
                ),
                delegate: SliverChildBuilderDelegate((context, index) {
                  final item = _items[index];
                  return _CatalogCard(
                    key: ValueKey('listing-${item.id}'),
                    item: item,
                    imageHeight: imageHeight,
                    favorite: widget.favoriteIds.contains(item.id),
                    favoriteKey: ValueKey('listing-favorite-${item.id}'),
                    onTap: () => _openListing(item),
                    onFavorite: widget.onToggleFavorite == null
                        ? null
                        : () => widget.onToggleFavorite!(item),
                  );
                }, childCount: _items.length),
              ),
              SliverToBoxAdapter(child: _loadStatus(context)),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 16)),
          ],
        ),
      );
    },
  );

  Widget _categoryShortcuts(BuildContext context) {
    const icons = <PartCategory, FilterIconType>{
      PartCategory.engine: FilterIconType.engine,
      PartCategory.body: FilterIconType.body,
      PartCategory.tyres: FilterIconType.tyres,
      PartCategory.electrics: FilterIconType.electrics,
    };
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
        final columns = constraints.maxWidth < 340 || scale > 1.25 ? 2 : 4;
        final width = (constraints.maxWidth - (columns - 1) * 8) / columns;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final entry in icons.entries)
              SizedBox(
                width: width,
                child: _CategoryShortcut(
                  category: entry.key,
                  icon: entry.value,
                  selected:
                      widget.filters.category == MarketCategory.parts &&
                      widget.filters.parts.partCategory == entry.key,
                  onTap: widget.onPartCategoryChanged == null
                      ? null
                      : () => widget.onPartCategoryChanged!(
                          widget.filters.category == MarketCategory.parts &&
                                  widget.filters.parts.partCategory == entry.key
                              ? PartCategory.all
                              : entry.key,
                        ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _loadStatus(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 10),
    child: Column(
      children: [
        if (_loading)
          Text(
            context.tr(AppText.loadingListings),
            style: const TextStyle(color: Color(0xFF6F7582)),
          ),
        if (_error != null) ...[
          Text(context.tr(_error!), textAlign: TextAlign.center),
          if (_error != AppText.unsupportedFilter)
            TextButton(
              onPressed: () => _load(
                refresh: true,
                more: _items.isNotEmpty && _page < _lastPage,
              ),
              child: Text(context.tr(AppText.retry)),
            ),
        ],
        if (!_loading && _error == null && _items.isEmpty)
          Text(context.tr(AppText.noResults)),
        if (!_loading && _error == null && _page < _lastPage)
          TextButton(
            onPressed: () => _load(more: true),
            child: Text(context.tr(AppText.loadMore)),
          ),
      ],
    ),
  );
}

class _CatalogHeading extends StatelessWidget {
  const _CatalogHeading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontSize: 18,
      height: 1.2,
      fontWeight: FontWeight.w700,
      letterSpacing: -.35,
      color: Color(0xFF191D24),
    ),
  );
}

class _CategoryShortcut extends StatelessWidget {
  const _CategoryShortcut({
    required this.category,
    required this.icon,
    required this.selected,
    this.onTap,
  });
  final PartCategory category;
  final FilterIconType icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: GlassSurface(
      highlighted: selected,
      radius: 18,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: ValueKey('home-category-${category.name}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FilterIcon(
                  icon,
                  size: 32,
                  color: selected
                      ? const Color(0xFF111619)
                      : const Color(0xFF4C535E),
                ),
                const SizedBox(height: 9),
                Text(
                  context.tr(category.label),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.2,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: const Color(0xFF313640),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _CatalogCard extends StatelessWidget {
  const _CatalogCard({
    super.key,
    required this.item,
    required this.imageHeight,
    required this.favorite,
    required this.favoriteKey,
    required this.onTap,
    this.onFavorite,
  });
  final Listing item;
  final double imageHeight;
  final bool favorite;
  final Key favoriteKey;
  final VoidCallback onTap;
  final VoidCallback? onFavorite;

  String _price(BuildContext context) {
    if (item.currency != 'UZS') return item.formattedPrice;
    final amount = item.formattedPrice.substring(
      0,
      item.formattedPrice.lastIndexOf(' '),
    );
    return '$amount ${context.tr(AppText.sumCurrency)}';
  }

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      color: Colors.white.withValues(alpha: .62),
      border: Border.all(color: Colors.white.withValues(alpha: .94)),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: imageHeight,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _CatalogPhoto(item: item),
                    Positioned(
                      top: 3,
                      right: 3,
                      child: Semantics(
                        toggled: favorite,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .86),
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            key: favoriteKey,
                            tooltip: context.tr(
                              favorite
                                  ? AppText.removeFavorite
                                  : AppText.addFavorite,
                            ),
                            onPressed: onFavorite,
                            constraints: const BoxConstraints.tightFor(
                              width: 44,
                              height: 44,
                            ),
                            padding: const EdgeInsets.all(10),
                            icon: Icon(
                              favorite ? Icons.favorite : Icons.favorite_border,
                              color: const Color(0xFF303640),
                              size: 22,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _price(context),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -.35,
                          color: Color(0xFF161B23),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.3,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF333A46),
                        ),
                      ),
                      const Spacer(),
                      if (item.city.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Row(
                            children: [
                              const FilterIcon(
                                FilterIconType.location,
                                size: 13,
                                color: Color(0xFF777F8D),
                              ),
                              const SizedBox(width: 3),
                              Expanded(
                                child: Text(
                                  item.city,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    height: 1.2,
                                    color: Color(0xFF777F8D),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _CatalogPhoto extends StatelessWidget {
  const _CatalogPhoto({required this.item});
  final Listing item;

  @override
  Widget build(BuildContext context) {
    final placeholder = DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE5E8EE), Color(0xFFD5DBE5)],
        ),
      ),
      child: Center(
        child: FilterIcon(
          item.section == 'parts'
              ? FilterIconType.allParts
              : FilterIconType.passenger,
          size: 44,
          color: const Color(0xFF969EAC),
        ),
      ),
    );
    if (item.imageUrl == null) return placeholder;
    return LayoutBuilder(
      builder: (context, constraints) => Image.network(
        item.imageUrl!,
        fit: BoxFit.cover,
        cacheWidth:
            (constraints.maxWidth * MediaQuery.devicePixelRatioOf(context))
                .ceil(),
        errorBuilder: (_, _, _) => placeholder,
        loadingBuilder: (_, child, progress) =>
            progress == null ? child : placeholder,
      ),
    );
  }
}

class ListingDetailsPage extends StatefulWidget {
  const ListingDetailsPage({
    super.key,
    required this.api,
    required this.id,
    this.account,
    this.onContactSeller,
    this.onAddToCart,
    this.onOpenCart,
    this.onOpenSeller,
    this.favorites,
  });
  final MarketplaceApi api;
  final int id;
  final CommerceApi? account;
  final Future<void> Function(Listing)? onContactSeller;
  final Future<bool> Function(Listing)? onAddToCart;
  final VoidCallback? onOpenCart;
  final ValueChanged<Listing>? onOpenSeller;
  final MarketplaceSearchController? favorites;
  @override
  State<ListingDetailsPage> createState() => _ListingDetailsState();
}

class _ListingDetailsState extends State<ListingDetailsPage> {
  Listing? _item;
  bool _stale = false, _error = false;
  bool _busy = false;
  int _generation = 0;
  @override
  void initState() {
    super.initState();
    widget.account?.addListener(_accountChanged);
    unawaited(_load());
  }

  void _accountChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant ListingDetailsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.account != widget.account) {
      oldWidget.account?.removeListener(_accountChanged);
      widget.account?.addListener(_accountChanged);
    }
    if (oldWidget.id != widget.id || oldWidget.api != widget.api) {
      _item = null;
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    widget.account?.removeListener(_accountChanged);
    super.dispose();
  }

  Future<void> _act({required bool order}) async {
    final item = _item;
    if (_busy || item == null) return;
    setState(() => _busy = true);
    try {
      if (order) {
        final added = await widget.onAddToCart!(item);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              (added ? CommerceText.addedToCart : CommerceText.unavailable).of(
                context,
              ),
            ),
            action: added && widget.onOpenCart != null
                ? SnackBarAction(
                    label: CommerceText.openCart.of(context),
                    onPressed: widget.onOpenCart!,
                  )
                : null,
          ),
        );
      } else {
        await widget.onContactSeller!(item);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(CommerceText.networkError.of(context))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool get _own =>
      widget.account?.isAuthenticated == true &&
      widget.account?.userId == _item?.sellerId;

  Widget? _actions() {
    final item = _item;
    if (item == null ||
        (widget.onContactSeller == null && widget.onAddToCart == null)) {
      return null;
    }
    final parts = item.section == 'parts';
    final available = item.status == 'published';
    final canChat =
        !_own &&
        available &&
        item.sellerId != null &&
        widget.onContactSeller != null;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: GlassSurface(
          radius: 24,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_own || !available || (parts && !item.canOrder)) ...[
                  Text(
                    (_own
                            ? CommerceText.ownListing
                            : !available
                            ? CommerceText.unavailable
                            : item.stockQuantity == 0
                            ? CommerceText.noStock
                            : CommerceText.discussDelivery)
                        .of(context),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFF686D77)),
                  ),
                  const SizedBox(height: 8),
                ],
                if (parts &&
                    widget.onAddToCart != null &&
                    item.canOrder &&
                    !_own) ...[
                  FilledButton.icon(
                    key: const ValueKey('listing-add-to-cart'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF343A44),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: !_busy && !_stale
                        ? () => _act(order: true)
                        : null,
                    icon: const MarketplaceIcon(
                      LineIconType.basket,
                      size: 22,
                      color: Colors.white,
                    ),
                    label: Text(CommerceText.addToCart.of(context)),
                  ),
                  const SizedBox(height: 6),
                ],
                if (widget.onContactSeller != null)
                  OutlinedButton.icon(
                    key: const ValueKey('listing-contact-seller'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF20262D),
                      side: const BorderSide(color: Color(0xFFC1C7D0)),
                    ),
                    onPressed: canChat && !_busy
                        ? () => _act(order: false)
                        : null,
                    icon: const MarketplaceIcon(LineIconType.chat, size: 22),
                    label: Text(CommerceText.contactSeller.of(context)),
                  ),
                if (_busy)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: LinearProgressIndicator(),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _load({bool refresh = false}) async {
    final generation = ++_generation;
    setState(() => _error = false);
    void accept(MarketplaceResponse response) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _item = Listing.fromJson(
          response.data['data'] as Map<String, dynamic>,
          widget.api.baseUri,
        );
        _stale = response.stale;
      });
    }

    try {
      accept(
        await widget.api.detail(widget.id, refresh: refresh, onCached: accept),
      );
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() {
          _item = null;
          _error = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF0F2F7),
    appBar: AppBar(
      title: Text(context.tr(AppText.listings)),
      actions: [
        if (widget.favorites case final favorites?)
          ListenableBuilder(
            listenable: favorites,
            builder: (context, _) {
              final selected = favorites.favoriteIds.contains(widget.id);
              return IconButton(
                key: const ValueKey('detail-favorite'),
                tooltip: context.tr(
                  selected ? AppText.removeFavorite : AppText.addFavorite,
                ),
                onPressed: _item == null
                    ? null
                    : () => unawaited(favorites.toggleFavorite(_item!)),
                icon: Icon(
                  selected ? Icons.favorite : Icons.favorite_border,
                  color: const Color(0xFF303640),
                ),
              );
            },
          ),
      ],
    ),
    bottomNavigationBar: _actions(),
    body: RefreshIndicator(
      onRefresh: () => _load(refresh: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          if (_error) ...[
            Text(context.tr(AppText.listingLoadError)),
            TextButton(
              onPressed: () => _load(refresh: true),
              child: Text(context.tr(AppText.retry)),
            ),
          ] else if (_item == null)
            Text(context.tr(AppText.loadingListings))
          else ...[
            if (_stale) ...[
              Text(context.tr(AppText.cachedResults)),
              TextButton(
                onPressed: () => _load(refresh: true),
                child: Text(CommerceText.retry.of(context)),
              ),
            ],
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: AspectRatio(
                aspectRatio: 4 / 3,
                child: _item!.imageUrl == null
                    ? const ColoredBox(color: Color(0xFFE0E3EB))
                    : Image.network(
                        _item!.imageUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                            const ColoredBox(color: Color(0xFFE0E3EB)),
                      ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              _item!.title,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            Text(
              _item!.formattedPrice,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(_item!.city),
            if (_item!.section == 'parts' && (_item!.stockQuantity ?? 0) > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '${CommerceText.inStock.of(context)}: ${_item!.stockQuantity}',
                  style: const TextStyle(color: Color(0xFF4C6357)),
                ),
              ),
            const SizedBox(height: 16),
            Text(_item!.description),
            if (_item!.sellerId != null || _item!.businessId != null) ...[
              const SizedBox(height: 24),
              GlassSurface(
                radius: 20,
                child: ListTile(
                  key: const ValueKey('listing-seller-profile'),
                  leading: MarketplaceIcon(
                    _item!.businessId != null
                        ? LineIconType.home
                        : LineIconType.profile,
                    size: 28,
                  ),
                  title: Text(
                    _item!.businessName ??
                        _item!.sellerName ??
                        CommerceText.seller.of(context),
                  ),
                  subtitle: Text(CommerceText.seller.of(context)),
                  trailing: widget.onOpenSeller == null
                      ? null
                      : const Icon(Icons.chevron_right),
                  onTap: widget.onOpenSeller == null
                      ? null
                      : () => widget.onOpenSeller!(_item!),
                ),
              ),
            ],
          ],
        ],
      ),
    ),
  );
}
