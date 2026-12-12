import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../commerce/commerce_api.dart';
import '../l10n/app_strings.dart';
import '../marketplace_api.dart';
import '../search/marketplace_search_controller.dart';
import '../seller/seller_controller.dart';
import '../seller/seller_models.dart';
import '../seller/seller_text.dart';
import '../widgets/glass_surface.dart';

class SellerProfilePage extends StatefulWidget {
  const SellerProfilePage({
    super.key,
    required this.controller,
    required this.ensureAuthenticated,
    required this.onOpenListing,
    this.excludeListingId,
    this.favorites,
    this.disposeController = false,
  });
  final SellerProfileController controller;
  final Future<bool> Function() ensureAuthenticated;
  final ValueChanged<Listing> onOpenListing;
  final int? excludeListingId;
  final MarketplaceSearchController? favorites;
  final bool disposeController;

  @override
  State<SellerProfilePage> createState() => _SellerProfilePageState();
}

class _SellerProfilePageState extends State<SellerProfilePage> {
  bool _reviews = false;
  SellerProfileController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _controller.load();
        widget.favorites?.loadFavorites();
      }
    });
  }

  @override
  void dispose() {
    if (widget.disposeController) _controller.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (await widget.ensureAuthenticated() && mounted) {
      await _controller.loadEligibility();
    }
  }

  Future<void> _writeReview() async {
    if (!_controller.canWriteReview) return;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF1F3F7),
      builder: (context) => _ReviewForm(controller: _controller),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(SellerText.submitted.of(context))));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      _controller,
      if (widget.favorites != null) widget.favorites!,
    ]),
    builder: (context, _) {
      final profile = _controller.profile;
      return Scaffold(
        backgroundColor: const Color(0xFFEDEFF5),
        appBar: AppBar(
          title: Text(SellerText.seller.of(context)),
          backgroundColor: const Color(0xFFF1F3F7),
          surfaceTintColor: Colors.transparent,
          actions: [
            IconButton(
              tooltip: SellerText.refresh.of(context),
              onPressed: _controller.loadingProfile
                  ? null
                  : () => _controller.load(refresh: true),
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: profile == null
              ? _controller.loadingProfile
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF555D69),
                        ),
                      )
                    : _EmptyPanel(
                        icon: Icons.storefront_outlined,
                        title:
                            _controller.profileError is MarketplaceException &&
                                const {403, 404, 410}.contains(
                                  (_controller.profileError
                                          as MarketplaceException)
                                      .statusCode,
                                )
                            ? SellerText.unavailable.of(context)
                            : SellerText.error.of(context),
                        retry: () => _controller.load(refresh: true),
                      )
              : RefreshIndicator(
                  color: const Color(0xFF555D69),
                  onRefresh: () => _controller.load(refresh: true),
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                        sliver: SliverList.list(
                          children: [
                            _SellerHeader(profile: profile),
                            if (_controller.profileStale ||
                                (_reviews
                                    ? _controller.reviews.stale
                                    : _controller.listings.stale))
                              Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: _InfoLine(
                                  icon: Icons.cloud_off_outlined,
                                  text: SellerText.cached.of(context),
                                ),
                              ),
                            if (_controller.profileError != null)
                              _InlineError(
                                onRetry: () =>
                                    _controller.loadProfile(refresh: true),
                              ),
                            const SizedBox(height: 18),
                            GlassSurface(
                              radius: 28,
                              child: Padding(
                                padding: const EdgeInsets.all(5),
                                child: Row(
                                  children: [
                                    _Tab(
                                      label: widget.excludeListingId == null
                                          ? '${SellerText.listings.of(context)} · ${profile.listingCount}'
                                          : SellerText.otherListings.of(
                                              context,
                                            ),
                                      selected: !_reviews,
                                      onTap: () =>
                                          setState(() => _reviews = false),
                                      tabKey: const ValueKey(
                                        'seller-listings-tab',
                                      ),
                                    ),
                                    _Tab(
                                      label:
                                          '${SellerText.reviews.of(context)} · ${profile.reviewCount}',
                                      selected: _reviews,
                                      onTap: () =>
                                          setState(() => _reviews = true),
                                      tabKey: const ValueKey(
                                        'seller-reviews-tab',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            if (_reviews) ...[
                              _ReviewAccess(
                                controller: _controller,
                                onLogin: _login,
                                onWrite: _writeReview,
                              ),
                              const SizedBox(height: 14),
                            ],
                          ],
                        ),
                      ),
                      if (_reviews)
                        ..._reviewSlivers()
                      else
                        ..._listingSlivers(),
                      const SliverToBoxAdapter(child: SizedBox(height: 24)),
                    ],
                  ),
                ),
        ),
      );
    },
  );

  List<Widget> _listingSlivers() {
    final state = _controller.listings;
    final items = widget.excludeListingId == null
        ? state.items
        : state.items
              .where((item) => item.id != widget.excludeListingId)
              .toList();
    return [
      if (state.error != null)
        SliverToBoxAdapter(
          child: _InlineError(
            onRetry: () => _controller.loadListings(
              more: state.items.isNotEmpty && state.hasMore,
              refresh: true,
            ),
          ),
        ),
      if (state.loading && items.isEmpty)
        const SliverToBoxAdapter(child: _LoadingPanel())
      else if (items.isEmpty && state.error == null && !state.hasMore)
        SliverToBoxAdapter(
          child: _EmptyPanel(
            icon: Icons.inventory_2_outlined,
            title:
                (widget.excludeListingId == null
                        ? SellerText.noListings
                        : SellerText.noOtherListings)
                    .of(context),
          ),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverLayoutBuilder(
            builder: (context, bounds) => SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: bounds.crossAxisExtent >= 680 ? 3 : 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                mainAxisExtent:
                    160 + MediaQuery.textScalerOf(context).scale(90),
              ),
              delegate: SliverChildBuilderDelegate((context, index) {
                final item = items[index];
                return _SellerListingCard(
                  listing: item,
                  favorite:
                      widget.favorites?.favoriteIds.contains(item.id) ?? false,
                  onFavorite: widget.favorites == null
                      ? null
                      : () => widget.favorites!.toggleFavorite(item),
                  onTap: () => widget.onOpenListing(item),
                );
              }, childCount: items.length),
            ),
          ),
        ),
      if (state.hasMore)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: TextButton(
              onPressed: state.loadingMore
                  ? null
                  : () => _controller.loadListings(more: true),
              child: Text(
                state.loadingMore ? '…' : SellerText.more.of(context),
              ),
            ),
          ),
        ),
    ];
  }

  List<Widget> _reviewSlivers() {
    final state = _controller.reviews;
    return [
      if (state.error != null)
        SliverToBoxAdapter(
          child: _InlineError(
            onRetry: () => _controller.loadReviews(
              more: state.items.isNotEmpty && state.hasMore,
              refresh: true,
            ),
          ),
        ),
      if (state.loading && state.items.isEmpty)
        const SliverToBoxAdapter(child: _LoadingPanel())
      else if (state.items.isEmpty && state.error == null)
        SliverToBoxAdapter(
          child: _EmptyPanel(
            icon: Icons.rate_review_outlined,
            title: SellerText.noReviews.of(context),
          ),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.separated(
            itemCount: state.items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) =>
                _ReviewCard(review: state.items[index]),
          ),
        ),
      if (state.hasMore)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: TextButton(
              onPressed: state.loadingMore
                  ? null
                  : () => _controller.loadReviews(more: true),
              child: Text(
                state.loadingMore ? '…' : SellerText.more.of(context),
              ),
            ),
          ),
        ),
    ];
  }
}

class _SellerHeader extends StatelessWidget {
  const _SellerHeader({required this.profile});
  final SellerProfile profile;

  @override
  Widget build(BuildContext context) => GlassSurface(
    radius: 28,
    highlighted: true,
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: const Color(0xFFE1E5EB),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(
                  profile.isShop
                      ? Icons.storefront_rounded
                      : Icons.person_outline_rounded,
                  size: 32,
                  color: const Color(0xFF3F4651),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (profile.isShop
                              ? SellerText.shop
                              : SellerText.privateSeller)
                          .of(context),
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF69717C),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      profile.name,
                      style: const TextStyle(
                        fontSize: 23,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF171C23),
                      ),
                    ),
                    if (profile.city.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          profile.city,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF69717C),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (profile.reviewCount > 0 && profile.ratingAverage != null)
            Row(
              children: [
                const Icon(
                  Icons.star_rounded,
                  size: 23,
                  color: Color(0xFF424A55),
                ),
                const SizedBox(width: 5),
                Text(
                  profile.ratingAverage!.toStringAsFixed(1),
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${SellerText.reviews.of(context)}: ${profile.reviewCount}',
                    style: const TextStyle(color: Color(0xFF69717C)),
                  ),
                ),
              ],
            )
          else
            Text(
              SellerText.noReviews.of(context),
              style: const TextStyle(color: Color(0xFF69717C)),
            ),
          if (profile.description.trim().isNotEmpty) ...[
            const SizedBox(height: 16),
            SelectableText(
              profile.description,
              style: const TextStyle(
                fontSize: 14,
                height: 1.5,
                color: Color(0xFF4A525E),
              ),
            ),
          ],
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(color: Color(0xFFDCE0E8)),
          ),
          _InfoLine(
            icon: Icons.location_on_outlined,
            text: profile.address?.trim().isNotEmpty == true
                ? profile.address!
                : SellerText.noAddress.of(context),
          ),
          if (profile.phone?.trim().isNotEmpty == true)
            Row(
              children: [
                Expanded(
                  child: _InfoLine(
                    icon: Icons.phone_outlined,
                    text: profile.phone!,
                  ),
                ),
                IconButton(
                  tooltip: SellerText.copyPhone.of(context),
                  icon: const Icon(Icons.copy_outlined, size: 18),
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: profile.phone!),
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(SellerText.copied.of(context))),
                      );
                    }
                  },
                ),
              ],
            ),
          if (profile.branches.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 8),
                title: Text(
                  '${SellerText.branches.of(context)} · ${profile.branches.length}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                children: [
                  for (final branch in profile.branches)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: _InfoLine(
                        icon: Icons.store_outlined,
                        text: [
                          branch.name,
                          branch.city,
                          branch.address,
                        ].where((value) => value.trim().isNotEmpty).join(' · '),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.tabKey,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Key tabKey;
  @override
  Widget build(BuildContext context) => Expanded(
    child: Semantics(
      selected: selected,
      child: GestureDetector(
        key: tabKey,
        onTap: onTap,
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            color: selected
                ? Colors.white.withValues(alpha: .84)
                : Colors.transparent,
            border: Border.all(
              color: selected ? Colors.white : Colors.transparent,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected
                    ? const Color(0xFF1E242D)
                    : const Color(0xFF737B87),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _SellerListingCard extends StatelessWidget {
  const _SellerListingCard({
    required this.listing,
    required this.favorite,
    required this.onTap,
    this.onFavorite,
  });
  final Listing listing;
  final bool favorite;
  final VoidCallback onTap;
  final VoidCallback? onFavorite;
  @override
  Widget build(BuildContext context) {
    final amount = listing.formattedPrice;
    final price = listing.currency == 'UZS'
        ? '${amount.substring(0, amount.lastIndexOf(' '))} ${context.tr(AppText.sumCurrency)}'
        : amount;
    return GlassSurface(
      radius: 20,
      child: InkWell(
        key: ValueKey('seller-listing-${listing.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 128,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  listing.imageUrl == null
                      ? const ColoredBox(
                          color: Color(0xFFE0E5ED),
                          child: Icon(
                            Icons.image_outlined,
                            size: 34,
                            color: Color(0xFF89919D),
                          ),
                        )
                      : Image.network(
                          listing.imageUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const ColoredBox(
                            color: Color(0xFFE0E5ED),
                            child: Icon(
                              Icons.image_outlined,
                              color: Color(0xFF89919D),
                            ),
                          ),
                        ),
                  if (onFavorite != null)
                    Positioned(
                      right: 5,
                      top: 5,
                      child: IconButton(
                        key: ValueKey('seller-favorite-${listing.id}'),
                        tooltip: context.tr(
                          favorite
                              ? AppText.removeFavorite
                              : AppText.addFavorite,
                        ),
                        onPressed: onFavorite,
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: .9),
                        ),
                        icon: Icon(
                          favorite
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 21,
                          color: const Color(0xFF414955),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      price,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1C222B),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      listing.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.2,
                        color: Color(0xFF49515E),
                      ),
                    ),
                    const Spacer(),
                    if (listing.city.isNotEmpty)
                      Text(
                        listing.city,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF7A828E),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewAccess extends StatelessWidget {
  const _ReviewAccess({
    required this.controller,
    required this.onLogin,
    required this.onWrite,
  });
  final SellerProfileController controller;
  final VoidCallback onLogin, onWrite;
  @override
  Widget build(BuildContext context) {
    final private = controller.profile?.isShop != true;
    final reason = controller.eligibility?.reason;
    final message = private
        ? SellerText.privateReviewHint
        : reason == 'own_shop'
        ? SellerText.ownShop
        : reason == 'already_reviewed'
        ? SellerText.alreadyReviewed
        : SellerText.verifiedHint;
    return GlassSurface(
      radius: 22,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _InfoLine(icon: Icons.verified_outlined, text: message.of(context)),
            if (!private && !controller.isAuthenticated) ...[
              const SizedBox(height: 8),
              Text(
                SellerText.loginHint.of(context),
                style: const TextStyle(color: Color(0xFF747C87), fontSize: 12),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: onLogin,
                child: Text(SellerText.login.of(context)),
              ),
            ] else if (controller.loadingEligibility)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFF555D69),
                    ),
                  ),
                ),
              )
            else if (controller.eligibilityError != null && !private)
              _InlineError(onRetry: controller.loadEligibility)
            else if (controller.canWriteReview)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: FilledButton(
                  key: const ValueKey('seller-write-review'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF424A55),
                  ),
                  onPressed: onWrite,
                  child: Text(SellerText.writeReview.of(context)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review});
  final SellerReview review;
  @override
  Widget build(BuildContext context) {
    final date = review.createdAt?.toLocal();
    return GlassSurface(
      radius: 22,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    review.authorName,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (date != null)
                  Text(
                    '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF7B838F),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 7),
            Row(
              children: List.generate(
                5,
                (index) => Icon(
                  index < review.rating
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                  size: 18,
                  color: const Color(0xFF505866),
                ),
              ),
            ),
            if (review.verifiedPurchase)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: _InfoLine(
                  icon: Icons.verified_outlined,
                  text: SellerText.verified.of(context),
                  small: true,
                ),
              ),
            const SizedBox(height: 12),
            SelectableText(
              review.comment,
              style: const TextStyle(
                fontSize: 14,
                height: 1.5,
                color: Color(0xFF4A525F),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewForm extends StatefulWidget {
  const _ReviewForm({required this.controller});
  final SellerProfileController controller;
  @override
  State<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends State<_ReviewForm> {
  final _comment = TextEditingController();
  late final int? _owner;
  int? _order;
  int _rating = 0;
  bool _invalid = false;
  @override
  void initState() {
    super.initState();
    _owner = widget.controller.commerceApi.userId;
    _order = widget.controller.eligibility?.orders.firstOrNull?.id;
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_order == null || _rating == 0 || _comment.text.trim().isEmpty) {
      setState(() => _invalid = true);
      return;
    }
    final success = await widget.controller.submitReview(
      orderId: _order!,
      rating: _rating,
      comment: _comment.text,
    );
    if (success && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final controller = widget.controller;
      final ownerValid =
          controller.isAuthenticated && controller.commerceApi.userId == _owner;
      final orders = ownerValid
          ? controller.eligibility?.orders ?? <ReviewOrder>[]
          : <ReviewOrder>[];
      final selected = orders.any((order) => order.id == _order)
          ? _order
          : null;
      final error = controller.reviewError;
      final failure = error is CommerceException && error.statusCode == 409
          ? SellerText.duplicate
          : error is CommerceException &&
                const {403, 422}.contains(error.statusCode)
          ? SellerText.noLongerEligible
          : SellerText.reviewFailed;
      final keyboard = MediaQuery.viewInsetsOf(context).bottom;
      return Padding(
        padding: EdgeInsets.only(bottom: keyboard),
        child: SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: (MediaQuery.sizeOf(context).height * .9 - keyboard)
                  .clamp(150.0, double.infinity),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          SellerText.writeReview.of(context),
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: SellerText.close.of(context),
                        onPressed: controller.submittingReview
                            ? null
                            : () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (!ownerValid)
                    Text(SellerText.loginHint.of(context))
                  else if (orders.isEmpty)
                    Text(SellerText.noLongerEligible.of(context))
                  else ...[
                    DropdownButtonFormField<int>(
                      key: ValueKey(
                        'seller-review-order-${orders.map((order) => order.id).join('-')}',
                      ),
                      initialValue: selected,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: SellerText.purchase.of(context),
                        border: const OutlineInputBorder(),
                      ),
                      items: [
                        for (final order in orders)
                          DropdownMenuItem(
                            value: order.id,
                            child: Text(
                              '№${order.id} · ${order.titles.join(', ')}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: controller.submittingReview
                          ? null
                          : (value) => setState(() => _order = value),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      SellerText.rate.of(context),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: List.generate(
                        5,
                        (index) => IconButton(
                          key: ValueKey('seller-review-rating-${index + 1}'),
                          tooltip: '${index + 1}/5',
                          onPressed: controller.submittingReview
                              ? null
                              : () => setState(() => _rating = index + 1),
                          icon: Icon(
                            index < _rating
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            size: 32,
                            color: const Color(0xFF4A5360),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const ValueKey('seller-review-comment'),
                      controller: _comment,
                      enabled: !controller.submittingReview,
                      maxLength: 2000,
                      minLines: 3,
                      maxLines: 5,
                      cursorColor: const Color(0xFF424A55),
                      decoration: InputDecoration(
                        hintText: SellerText.comment.of(context),
                        border: const OutlineInputBorder(),
                        errorText: _invalid
                            ? SellerText.required.of(context)
                            : null,
                      ),
                    ),
                  ],
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        failure.of(context),
                        style: const TextStyle(
                          color: Color(0xFF8C4E53),
                          fontSize: 13,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  FilledButton(
                    key: const ValueKey('seller-review-submit'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF424A55),
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed:
                        controller.submittingReview ||
                            !ownerValid ||
                            selected == null
                        ? null
                        : _submit,
                    child: Text(
                      (controller.submittingReview
                              ? SellerText.submitting
                              : SellerText.submit)
                          .of(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text, this.small = false});
  final IconData icon;
  final String text;
  final bool small;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: small ? 15 : 19, color: const Color(0xFF697483)),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          text,
          style: TextStyle(
            fontSize: small ? 11 : 13,
            height: 1.4,
            color: const Color(0xFF657080),
          ),
        ),
      ),
    ],
  );
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.onRetry});
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(12),
    child: Row(
      children: [
        Expanded(
          child: Text(
            SellerText.error.of(context),
            style: const TextStyle(fontSize: 12, color: Color(0xFF8C4E53)),
          ),
        ),
        TextButton(
          onPressed: onRetry,
          child: Text(SellerText.retry.of(context)),
        ),
      ],
    ),
  );
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({required this.icon, required this.title, this.retry});
  final IconData icon;
  final String title;
  final VoidCallback? retry;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 38, color: const Color(0xFF8B939F)),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF6C7583), height: 1.5),
          ),
          if (retry != null)
            TextButton(
              onPressed: retry,
              child: Text(SellerText.retry.of(context)),
            ),
        ],
      ),
    ),
  );
}

class _LoadingPanel extends StatelessWidget {
  const _LoadingPanel();
  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(40),
    child: Center(child: CircularProgressIndicator(color: Color(0xFF555D69))),
  );
}
