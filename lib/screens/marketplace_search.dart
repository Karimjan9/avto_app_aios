import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../marketplace_api.dart';
import '../search/marketplace_search_controller.dart';
import '../widgets/category_switch.dart';
import '../widgets/glass_surface.dart';
import '../widgets/line_icon.dart';
import '../widgets/marketplace_icon.dart';

/// Search floats above the marketplace while the app navigation stays reachable.
/// The same panel expands to the complete, paginated results without losing the
/// query or the independent cars / parts result states.
class MarketplaceSearchPanel extends StatelessWidget {
  const MarketplaceSearchPanel({
    super.key,
    required this.controller,
    required this.queryController,
    required this.onClose,
    required this.onFilters,
    required this.onOpenListing,
    required this.onToggleFavorite,
    this.favorites = const {},
    this.expanded = false,
    this.onExpand,
    this.autofocus = true,
    this.filterCount = 0,
  });

  final MarketplaceSearchController controller;
  final TextEditingController queryController;
  final VoidCallback onClose;
  final VoidCallback onFilters;
  final ValueChanged<Listing> onOpenListing;
  final ValueChanged<Listing> onToggleFavorite;
  final Set<int> favorites;
  final bool expanded;
  final VoidCallback? onExpand;
  final bool autofocus;
  final int filterCount;

  static const _ink = Color(0xFF15191F);
  static const _muted = Color(0xFF737782);

  void _selectQuery(String query, {SearchScope? scope}) {
    queryController.value = TextEditingValue(
      text: query,
      selection: TextSelection.collapsed(offset: query.length),
    );
    if (scope != null) controller.setScope(scope);
    controller.submit(query);
  }

  void _showAll(BuildContext context, [SearchScope? scope]) {
    if (scope != null) controller.setScope(scope);
    controller.submit();
    FocusScope.of(context).unfocus();
    onExpand?.call();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => LayoutBuilder(
      builder: (context, constraints) {
        final media = MediaQuery.of(context);
        final maxHeight = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : math.max(
                180.0,
                media.size.height - media.viewInsets.bottom - 180,
              );
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: GlassSurface(
            radius: 28,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(13, 14, 13, 15),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _queryField(context),
                  const SizedBox(height: 12),
                  _scopeBar(context),
                  const SizedBox(height: 16),
                  Flexible(
                    fit: FlexFit.loose,
                    child: SingleChildScrollView(
                      key: const ValueKey('marketplace-search-scroll'),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      child:
                          !controller.listingsEnabled ||
                              controller.query.trim().isEmpty
                          ? _suggestions(context)
                          : _results(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _queryField(BuildContext context) => Row(
    children: [
      Expanded(
        child: GlassSurface(
          radius: 100,
          highlighted: true,
          child: SizedBox(
            height: 48,
            child: TextField(
              key: const ValueKey('marketplace-search-field'),
              controller: queryController,
              autofocus: autofocus,
              textInputAction: TextInputAction.search,
              autocorrect: false,
              cursorColor: _ink,
              style: const TextStyle(fontSize: 14, color: _ink),
              onChanged: controller.setQuery,
              onSubmitted: (_) => _showAll(context),
              decoration: InputDecoration(
                hintText: context.tr(AppText.searchHint),
                hintStyle: const TextStyle(fontSize: 12.5, color: _muted),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                prefixIcon: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: MarketplaceIcon(LineIconType.search, size: 21),
                ),
                prefixIconConstraints: const BoxConstraints.tightFor(width: 43),
                suffixIcon: queryController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: context.tr(AppText.clearSearchQuery),
                        onPressed: () {
                          queryController.clear();
                          controller.setQuery('');
                        },
                        icon: const Icon(Icons.close, size: 18, color: _muted),
                      ),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(width: 9),
      _circleButton(
        label: context.tr(AppText.closeSearch),
        onPressed: onClose,
        icon: const Icon(Icons.close, size: 20, color: Color(0xFF50566A)),
      ),
    ],
  );

  Widget _scopeBar(BuildContext context) => Row(
    children: [
      Expanded(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xFFDDE0EA).withValues(alpha: .28),
            borderRadius: BorderRadius.circular(100),
            border: Border.all(color: Colors.white.withValues(alpha: .8)),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 280;
              return Padding(
                padding: const EdgeInsets.all(3),
                child: Row(
                  children: [
                    _scope(context, SearchScope.all, AppText.all, flex: 9),
                    _scope(
                      context,
                      SearchScope.parts,
                      AppText.parts,
                      flex: compact ? 24 : 20,
                      icon: Icons.settings_outlined,
                      compact: compact,
                    ),
                    _scope(
                      context,
                      SearchScope.cars,
                      AppText.cars,
                      flex: 15,
                      icon: Icons.directions_car_filled_outlined,
                      compact: compact,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
      const SizedBox(width: 8),
      _circleButton(
        label: context.tr(AppText.filters),
        onPressed: onFilters,
        icon: Stack(
          clipBehavior: Clip.none,
          children: [
            const CustomPaint(
              size: Size.square(23),
              painter: _FilterLinesPainter(),
            ),
            if (filterCount > 0)
              Positioned(
                right: -7,
                top: -7,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    color: _ink,
                    shape: BoxShape.circle,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: Text(
                      '$filterCount',
                      style: const TextStyle(fontSize: 9, color: Colors.white),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ],
  );

  Widget _scope(
    BuildContext context,
    SearchScope scope,
    AppText label, {
    required int flex,
    IconData? icon,
    bool compact = false,
  }) {
    final selected = controller.scope == scope;
    return Expanded(
      flex: flex,
      child: Semantics(
        selected: selected,
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 220),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(100),
            color: selected ? Colors.white.withValues(alpha: .7) : null,
            border: Border.all(
              color: selected ? Colors.white : Colors.transparent,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: const Color(0xFF636B7E).withValues(alpha: .09),
                      blurRadius: 9,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: TextButton(
            key: ValueKey('search-scope-${scope.name}'),
            style: TextButton.styleFrom(
              foregroundColor: selected ? _ink : const Color(0xFF565B66),
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 3),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () => controller.setScope(scope),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null && !compact) ...[
                  Icon(icon, size: 18),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      context.tr(label),
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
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

  Widget _suggestions(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (controller.history.isNotEmpty || controller.loadingHistory) ...[
        Row(
          children: [
            Expanded(child: _heading(context.tr(AppText.recentSearches))),
            TextButton(
              onPressed: controller.history.isEmpty
                  ? null
                  : controller.clearHistory,
              style: TextButton.styleFrom(foregroundColor: _muted),
              child: Text(
                context.tr(AppText.clearSearchHistory),
                style: const TextStyle(fontSize: 11),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _resultSurface(
          child: controller.loadingHistory && controller.history.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(
                    child: SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              : Column(
                  children: [
                    for (final (index, entry)
                        in controller.history.take(3).indexed) ...[
                      if (index > 0) _divider(),
                      InkWell(
                        key: ValueKey(
                          'recent-search-${entry.scope.name}-${entry.query}',
                        ),
                        borderRadius: BorderRadius.circular(15),
                        onTap: () {
                          queryController.value = TextEditingValue(
                            text: entry.query,
                            selection: TextSelection.collapsed(
                              offset: entry.query.length,
                            ),
                          );
                          controller.selectRecent(entry);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 13,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.schedule,
                                size: 22,
                                color: _muted,
                              ),
                              const SizedBox(width: 13),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      entry.query,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: _ink,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      context.tr(_scopeText(entry.scope)),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: _muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.north_west,
                                size: 20,
                                color: _muted,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
        ),
        const SizedBox(height: 18),
      ] else ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 5, 6, 21),
          child: Text(
            context.tr(AppText.enterQuery),
            style: const TextStyle(fontSize: 13, color: _muted, height: 1.45),
          ),
        ),
      ],
      _heading(context.tr(AppText.popularSearches)),
      const SizedBox(height: 12),
      Wrap(
        spacing: 7,
        runSpacing: 8,
        children: [
          _suggestion('Chevrolet', scope: SearchScope.all),
          _suggestion(
            context.tr(AppText.searchTires),
            scope: SearchScope.parts,
          ),
          _suggestion(context.tr(AppText.searchOil), scope: SearchScope.parts),
          _suggestion('Kia', scope: SearchScope.all),
        ],
      ),
      const SizedBox(height: 6),
    ],
  );

  AppText _scopeText(SearchScope scope) => switch (scope) {
    SearchScope.all => AppText.searchBothCategories,
    SearchScope.parts => AppText.parts,
    SearchScope.cars => AppText.cars,
  };

  Widget _suggestion(String text, {required SearchScope scope}) => GlassSurface(
    radius: 100,
    child: TextButton(
      onPressed: () => _selectQuery(text, scope: scope),
      style: TextButton.styleFrom(
        foregroundColor: _ink,
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(text, style: const TextStyle(fontSize: 12)),
    ),
  );

  Widget _results(BuildContext context) {
    final showCars = controller.scope != SearchScope.parts;
    final showParts = controller.scope != SearchScope.cars;
    final hasItems =
        (showCars && controller.cars.items.isNotEmpty) ||
        (showParts && controller.parts.items.isNotEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showCars)
          _resultGroup(context, MarketCategory.cars, controller.cars),
        if (showCars && showParts) const SizedBox(height: 15),
        if (showParts)
          _resultGroup(context, MarketCategory.parts, controller.parts),
        if (!expanded && hasItems && onExpand != null) ...[
          const SizedBox(height: 13),
          SizedBox(
            height: 46,
            child: FilledButton(
              key: const ValueKey('search-all-results'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF535963),
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 17),
              ),
              onPressed: () => _showAll(context),
              child: Row(
                children: [
                  const SizedBox(width: 24),
                  Expanded(
                    child: Text(
                      context.tr(AppText.allSearchResults),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Icon(Icons.arrow_forward, size: 23),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _resultGroup(
    BuildContext context,
    MarketCategory category,
    SearchResults results,
  ) {
    final items = expanded ? results.items : results.items.take(2).toList();
    final scope = category == MarketCategory.cars
        ? SearchScope.cars
        : SearchScope.parts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: _heading(context.tr(category.text))),
            if (!expanded && (results.items.isNotEmpty || results.hasMore))
              TextButton(
                key: ValueKey('search-view-${category.name}'),
                onPressed: () => _showAll(context, scope),
                style: TextButton.styleFrom(
                  foregroundColor: _muted,
                  padding: const EdgeInsets.only(left: 8),
                  minimumSize: const Size(44, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Row(
                  children: [
                    Text(
                      context.tr(AppText.all),
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(width: 3),
                    const Icon(Icons.chevron_right, size: 19),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (items.isNotEmpty)
          _resultSurface(
            child: Column(
              children: [
                for (final (index, item) in items.indexed) ...[
                  if (index > 0) _divider(),
                  _listingRow(context, item, category),
                ],
              ],
            ),
          ),
        if (results.stale && items.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 7, left: 3, right: 3),
            child: Text(
              context.tr(AppText.cachedResults),
              style: const TextStyle(fontSize: 10, color: _muted),
            ),
          ),
        if (results.loading)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox.square(
                  dimension: 15,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.8,
                    color: _muted,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    context.tr(AppText.loadingListings),
                    style: const TextStyle(fontSize: 12, color: _muted),
                  ),
                ),
              ],
            ),
          ),
        if (results.error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              children: [
                Text(
                  context.tr(
                    results.error == SearchFailure.unsupportedFilter
                        ? AppText.unsupportedFilter
                        : AppText.listingLoadError,
                  ),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: _muted),
                ),
                if (results.error != SearchFailure.unsupportedFilter)
                  TextButton(
                    onPressed: () => controller.retry(category),
                    child: Text(context.tr(AppText.retry)),
                  ),
              ],
            ),
          ),
        if (!results.loading && results.error == null && items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 17, horizontal: 6),
            child: Text(
              context.tr(AppText.noResults),
              style: const TextStyle(fontSize: 12, color: _muted),
            ),
          ),
        if (expanded && results.hasMore && !results.loading)
          TextButton(
            key: ValueKey('search-more-${category.name}'),
            onPressed: () => controller.loadMore(category),
            child: Text(context.tr(AppText.loadMore)),
          ),
      ],
    );
  }

  Widget _listingRow(
    BuildContext context,
    Listing item,
    MarketCategory category,
  ) {
    final saved = favorites.contains(item.id);
    return Row(
      key: ValueKey('search-listing-${item.id}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => onOpenListing(item),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 9, 0, 9),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: SizedBox(
                      width: 89,
                      height: 63,
                      child: item.imageUrl == null
                          ? _missingPhoto(category)
                          : Image.network(
                              item.imageUrl!,
                              fit: BoxFit.cover,
                              cacheWidth:
                                  (89 * MediaQuery.devicePixelRatioOf(context))
                                      .ceil(),
                              errorBuilder: (_, _, _) =>
                                  _missingPhoto(category),
                            ),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.15,
                            fontWeight: FontWeight.w700,
                            color: _ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.currency == 'UZS'
                              ? item.formattedPrice.replaceFirst(
                                  'so‘m',
                                  context.tr(AppText.sumCurrency),
                                )
                              : item.formattedPrice,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            height: 1.15,
                            fontWeight: FontWeight.w700,
                            color: _ink,
                          ),
                        ),
                        if (item.city.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            item.city,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: _muted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 3, right: 1),
          child: IconButton(
            key: ValueKey('search-favorite-${item.id}'),
            tooltip: context.tr(
              saved ? AppText.removeFavorite : AppText.addFavorite,
            ),
            onPressed: () => onToggleFavorite(item),
            icon: Icon(
              saved ? Icons.favorite : Icons.favorite_border,
              color: _ink,
              size: 23,
            ),
            constraints: const BoxConstraints.tightFor(width: 39, height: 42),
            padding: EdgeInsets.zero,
          ),
        ),
      ],
    );
  }

  Widget _missingPhoto(MarketCategory category) => ColoredBox(
    color: const Color(0xFFE2E5EC),
    child: Center(
      child: Icon(
        category == MarketCategory.cars
            ? Icons.directions_car_outlined
            : Icons.settings_outlined,
        color: const Color(0xFFADB2BE),
        size: 27,
      ),
    ),
  );

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(left: 2),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: _ink,
        letterSpacing: -.35,
      ),
    ),
  );

  Widget _resultSurface({required Widget child}) => ClipRRect(
    borderRadius: BorderRadius.circular(17),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .46),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: Colors.white.withValues(alpha: .8)),
      ),
      child: child,
    ),
  );

  Widget _divider() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Divider(
      height: 1,
      color: const Color(0xFFD5D9E4).withValues(alpha: .65),
    ),
  );

  Widget _circleButton({
    required String label,
    required VoidCallback onPressed,
    required Widget icon,
  }) => SizedBox.square(
    dimension: 42,
    child: GlassSurface(
      highlighted: true,
      child: IconButton(
        tooltip: label,
        onPressed: onPressed,
        style: IconButton.styleFrom(padding: EdgeInsets.zero),
        icon: icon,
      ),
    ),
  );
}

class _FilterLinesPainter extends CustomPainter {
  const _FilterLinesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF424F70)
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(size.width * .12, size.height * .24),
      Offset(size.width * .88, size.height * .24),
      paint,
    );
    canvas.drawLine(
      Offset(size.width * .28, size.height * .5),
      Offset(size.width * .72, size.height * .5),
      paint,
    );
    canvas.drawLine(
      Offset(size.width * .43, size.height * .76),
      Offset(size.width * .57, size.height * .76),
      paint,
    );
  }

  @override
  bool shouldRepaint(_FilterLinesPainter oldDelegate) => false;
}
