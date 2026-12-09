import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'chat/chat_controller.dart';
import 'chat/chat_data.dart';
import 'cart/cart_controller.dart';
import 'commerce/commerce_api.dart';
import 'commerce/commerce_text.dart';
import 'commerce/chat_controller.dart';
import 'commerce/order_controller.dart';
import 'filters/market_filters.dart';
import 'garage/my_vehicle_controller.dart';
import 'garage/vehicle_api.dart';
import 'home/listing_activity_controller.dart';
import 'home/marketplace_home.dart';
import 'l10n/app_language.dart';
import 'l10n/app_strings.dart';
import 'marketplace_api.dart';
import 'profile/profile_controller.dart';
import 'screens/listings_section.dart';
import 'screens/chat_section.dart';
import 'screens/cart_section.dart';
import 'screens/language_selection.dart';
import 'screens/marketplace_filter.dart';
import 'screens/marketplace_search.dart';
import 'screens/profile_details.dart';
import 'screens/profile_section.dart';
import 'screens/my_vehicle.dart';
import 'screens/commerce_account.dart';
import 'screens/favorites_page.dart';
import 'screens/seller_profile.dart';
import 'screens/live_chat_section.dart';
import 'screens/live_chat_conversation.dart';
import 'screens/live_cart.dart';
import 'search/marketplace_search_controller.dart';
import 'seller/seller_api.dart';
import 'seller/seller_controller.dart';
import 'settings/language_controller.dart';
import 'settings/filter_store.dart';
import 'widgets/category_switch.dart';
import 'widgets/floating_navigation.dart';
import 'widgets/glass_surface.dart';
import 'widgets/line_icon.dart';
import 'widgets/marketplace_icon.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const MainApp(
      showLiveListings: true,
      previewChats: bool.fromEnvironment(
        'CHAT_PREVIEW',
        defaultValue: kDebugMode,
      ),
    ),
  );
}

class MainApp extends StatefulWidget {
  const MainApp({
    super.key,
    this.languageController,
    this.marketplaceApi,
    this.commerceApi,
    this.showLiveListings = false,
    this.previewChats = false,
  });

  final LanguageController? languageController;
  final MarketplaceApi? marketplaceApi;
  final CommerceApi? commerceApi;
  final bool showLiveListings;
  final bool previewChats;

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  late final LanguageController _settings;

  @override
  void initState() {
    super.initState();
    _settings =
        widget.languageController ?? LanguageController(DeviceLanguageStore());
    if (!_settings.loaded) unawaited(_settings.load());
  }

  @override
  void dispose() {
    if (widget.languageController == null) _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LanguageScope(
    controller: _settings,
    child: ListenableBuilder(
      listenable: _settings,
      builder: (context, _) => MaterialApp(
        title: 'Avto',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(splashFactory: InkRipple.splashFactory),
        locale: (_settings.language ?? AppLanguage.uzbek).locale,
        supportedLocales: AppLanguage.values.map((value) => value.locale),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: !_settings.loaded
            ? _StartupPage(settings: _settings)
            : _settings.language == null
            ? LanguageSelectionPage(onSave: _settings.select)
            : HomePage(
                key: ValueKey(widget.showLiveListings),
                api: widget.marketplaceApi,
                commerceApi: widget.commerceApi,
                showLiveListings: widget.showLiveListings,
                previewChats: widget.previewChats,
              ),
      ),
    ),
  );
}

class _StartupPage extends StatelessWidget {
  const _StartupPage({required this.settings});

  final LanguageController settings;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF0F2F7),
    body: Center(
      child: settings.loadFailed
          ? Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.tr(AppText.loadError),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: settings.load,
                    child: Text(context.tr(AppText.retry)),
                  ),
                ],
              ),
            )
          : const CircularProgressIndicator(color: Color(0xFF596273)),
    ),
  );
}

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    this.api,
    this.commerceApi,
    this.showLiveListings = false,
    this.previewChats = false,
  });
  final MarketplaceApi? api;
  final CommerceApi? commerceApi;
  final bool showLiveListings;
  final bool previewChats;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  MarketCategory _category = MarketCategory.cars;
  MarketFilters _marketFilters = const MarketFilters();
  AppDestination _destination = AppDestination.home;
  final _search = TextEditingController();
  final _chatInbox = ChatInboxController();
  final _cart = CartController(store: PreferencesCartStore());
  final _profile = ProfileController();
  final _listingActivity = ListingActivityController();
  late final MarketplaceApi _api;
  late final MyVehicleController _myVehicle;
  late final CommerceApi _commerce;
  late final LiveChatController _liveChat;
  late final LiveCartController _liveCart;
  late final MarketplaceSearchController _marketSearch;
  final _filterStore = FilterStore();
  int _filterRevision = 0;
  bool _filtersLoaded = false;
  bool _searching = false;
  bool _searchExpanded = false;

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? MarketplaceApi();
    _myVehicle = MyVehicleController(api: VehicleCatalogApi(api: _api));
    unawaited(_myVehicle.load());
    _commerce =
        widget.commerceApi ?? CommerceApi(baseUrl: _api.baseUri.toString());
    _liveChat = LiveChatController(api: _commerce);
    _liveCart = LiveCartController(api: _commerce, catalog: _api);
    if (widget.showLiveListings) {
      unawaited(_commerce.restoreSession());
      unawaited(_liveCart.load());
    }
    if (!widget.showLiveListings || widget.previewChats) {
      unawaited(_chatInbox.load());
    }
    _marketSearch = MarketplaceSearchController(
      api: _api,
      listingsEnabled: widget.showLiveListings,
    );
    unawaited(_marketSearch.loadHistory());
    unawaited(_marketSearch.loadFavorites());
    unawaited(_listingActivity.load());
    WidgetsBinding.instance.addObserver(this);
    unawaited(_cart.load());
    unawaited(_profile.load());
    unawaited(_restoreFilters());
  }

  Future<void> _restoreFilters() async {
    final filters = await _filterStore.read();
    if (!mounted) return;
    setState(() {
      if (_filterRevision == 0) {
        _marketFilters = filters;
        _category = filters.category;
      }
      _filtersLoaded = true;
    });
    _marketSearch.updateFilters(_marketFilters);
  }

  void _rememberFilters() {
    _filterRevision++;
    unawaited(_filterStore.write(_marketFilters.copyWith(category: _category)));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      unawaited(_cart.flush());
      unawaited(_api.cache.flush());
      unawaited(_marketSearch.flush());
      unawaited(_listingActivity.flush());
      unawaited(_liveCart.flush());
      unawaited(_commerce.flush());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _marketSearch.dispose();
    _listingActivity.dispose();
    _liveChat.dispose();
    _liveCart.dispose();
    _myVehicle.dispose();
    if (widget.commerceApi == null) _commerce.dispose();
    if (widget.api == null) _api.close();
    _search.dispose();
    _chatInbox.dispose();
    _cart.dispose();
    _profile.dispose();
    super.dispose();
  }

  Future<void> _openProductChat(CartLine line) async {
    final seller = CartController.sellers.firstWhere(
      (seller) => seller.id == line.product.sellerId,
    );
    final thread = await _chatInbox.listingThread(
      id: seller.isPrivate ? 'cart-${line.id}-${seller.id}' : line.id,
      title: line.product.title,
      category: ChatListingCategory.parts,
      productImage: line.product.image,
      avatarImage: seller.isPrivate
          ? 'assets/images/chats/aziz.jpg'
          : 'assets/images/chats/autoparts.jpg',
      sellerName: seller.name,
      price: line.product.price,
    );
    if (!mounted) return;
    _chatInbox.markRead(thread);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ChatConversationPage(thread: thread, controller: _chatInbox),
      ),
    );
  }

  Future<void> _openCarChat(CartSavedCar car) async {
    final thread = await _chatInbox.listingThread(
      id: car.id,
      title: car.title,
      category: ChatListingCategory.vehicles,
      productImage: car.image,
      avatarImage: car.id == 'cobalt'
          ? 'assets/images/chats/aziz.jpg'
          : 'assets/images/chats/timur.jpg',
      sellerName: car.seller,
      price: car.price,
    );
    if (!mounted) return;
    _chatInbox.markRead(thread);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ChatConversationPage(thread: thread, controller: _chatInbox),
      ),
    );
  }

  void _navigate(AppDestination value) {
    if (_destination == value && !_searching) return;
    HapticFeedback.selectionClick();
    FocusScope.of(context).unfocus();
    _marketSearch.clear();
    setState(() {
      _destination = value;
      _searching = false;
      _searchExpanded = false;
      _search.clear();
    });
  }

  void _showListingDraft() {
    if (_searching) _closeSearch();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CreateListingPage(controller: _profile),
      ),
    );
  }

  void _openSearch() {
    _marketSearch.clear();
    _marketSearch.updateFilters(_marketFilters);
    _marketSearch.setScope(SearchScope.all);
    _search.clear();
    setState(() {
      _destination = AppDestination.home;
      _searching = true;
      _searchExpanded = false;
    });
  }

  void _closeSearch() {
    FocusScope.of(context).unfocus();
    _marketSearch.clear();
    _search.clear();
    setState(() {
      _searching = false;
      _searchExpanded = false;
    });
  }

  void _openSearchListing(Listing listing) {
    if (!widget.showLiveListings) return;
    FocusScope.of(context).unfocus();
    unawaited(_marketSearch.submit());
    _openListing(listing);
  }

  void _openListing(Listing listing) {
    if (!widget.showLiveListings) return;
    unawaited(_listingActivity.record(listing));
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ListingDetailsPage(
          api: _api,
          id: listing.id,
          account: _commerce,
          onContactSeller: _contactSeller,
          onAddToCart: _addToCart,
          onOpenCart: _showLiveCart,
          onOpenSeller: _openSeller,
          favorites: _marketSearch,
        ),
      ),
    );
  }

  Future<bool>? _loginFlow;

  void _showFavorites() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => FavoritesPage(
        favorites: _marketSearch,
        api: _api,
        onOpenListing: _openListing,
        onBrowse: () {
          Navigator.of(context).pop();
          _navigate(AppDestination.home);
        },
      ),
    ),
  );

  void _showMyVehicle() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => MyVehiclePage(
        controller: _myVehicle,
        onOpenListing: widget.showLiveListings ? _openListing : null,
      ),
    ),
  );

  Widget _myVehicleCard() =>
      MyVehicleCard(controller: _myVehicle, onTap: _showMyVehicle);

  void _openSeller(Listing listing) {
    final id = listing.businessId ?? listing.sellerId;
    if (id == null || id <= 0) return;
    final controller = SellerProfileController(
      api: SellerApi(api: _api),
      commerceApi: _commerce,
      kind: listing.businessId == null ? 'private' : 'business',
      sellerId: id,
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SellerProfilePage(
          controller: controller,
          disposeController: true,
          favorites: _marketSearch,
          ensureAuthenticated: _ensureAuthenticated,
          onOpenListing: _openListing,
        ),
      ),
    );
  }

  Future<bool> _ensureAuthenticated() {
    if (_commerce.isAuthenticated) return Future.value(true);
    return _loginFlow ??= _login().whenComplete(() => _loginFlow = null);
  }

  Future<bool> _login() async {
    await _commerce.restoreSession();
    if (!mounted) return false;
    if (_commerce.isAuthenticated) return true;
    final signedIn = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => CommerceLoginPage(api: _commerce),
      ),
    );
    return signedIn == true && _commerce.isAuthenticated;
  }

  bool _openingChat = false;
  Future<void> _contactSeller(Listing listing) async {
    if (_openingChat) return;
    _openingChat = true;
    try {
      if (!await _ensureAuthenticated() || !mounted) return;
      final thread = await _liveChat.openListing(listing);
      if (!mounted) return;
      unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => LiveChatConversationPage(
              controller: _liveChat,
              thread: thread,
              ensureAuthenticated: _ensureAuthenticated,
              onOpenListing: _openListing,
            ),
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(CommerceText.unavailable.of(context))),
        );
      }
    } finally {
      _openingChat = false;
    }
  }

  Future<bool> _addToCart(Listing listing) async {
    await _liveCart.load();
    return _liveCart.add(listing);
  }

  void _showLiveCart() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        backgroundColor: const Color(0xFFF0F2F7),
        appBar: AppBar(title: Text(context.tr(AppText.basket))),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: LiveCartSection(
              controller: _liveCart,
              ensureAuthenticated: _ensureAuthenticated,
              onBrowse: () => Navigator.of(context).pop(),
              onProductChat: _contactSeller,
            ),
          ),
        ),
      ),
    ),
  );

  void _showOrders() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => LiveOrdersPage(
        controller: _liveCart,
        ensureAuthenticated: _ensureAuthenticated,
      ),
    ),
  );

  void _selectPartCategory(PartCategory partCategory) {
    final region = _category == MarketCategory.parts
        ? _marketFilters.parts.region
        : _marketFilters.cars.region;
    setState(() {
      _category = MarketCategory.parts;
      _marketFilters = _marketFilters.copyWith(
        category: _category,
        parts: _marketFilters.parts.copyWith(
          partCategory: partCategory,
          region: region,
        ),
      );
    });
    _marketSearch.updateFilters(_marketFilters);
    _rememberFilters();
  }

  void _selectRegion(String? region) {
    setState(() {
      _marketFilters = _category == MarketCategory.parts
          ? _marketFilters.copyWith(
              parts: _marketFilters.parts.copyWith(region: region),
            )
          : _marketFilters.copyWith(
              cars: _marketFilters.cars.copyWith(region: region),
            );
    });
    _marketSearch.updateFilters(_marketFilters);
    _rememberFilters();
  }

  Future<void> _showFilters({bool keepSearch = false}) async {
    _filterRevision++;
    FocusScope.of(context).unfocus();
    final preserveSearch = keepSearch && _searching;
    final initialCategory = preserveSearch
        ? switch (_marketSearch.scope) {
            SearchScope.parts => MarketCategory.parts,
            SearchScope.cars => MarketCategory.cars,
            SearchScope.all => _category,
          }
        : _category;
    final result = await Navigator.of(context).push<MarketFilters>(
      MaterialPageRoute<MarketFilters>(
        builder: (_) => MarketplaceFilterPage(
          initial: _marketFilters.copyWith(category: initialCategory),
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _marketFilters = result;
      _category = result.category;
      _destination = AppDestination.home;
      if (!preserveSearch) {
        _searching = false;
        _searchExpanded = false;
        _search.clear();
      }
    });
    _marketSearch.updateFilters(result);
    if (!preserveSearch) {
      _marketSearch.clear();
    } else if (result.category != initialCategory) {
      _marketSearch.setScope(
        result.category == MarketCategory.parts
            ? SearchScope.parts
            : SearchScope.cars,
      );
    }
    _rememberFilters();
  }

  @override
  Widget build(BuildContext context) => PopScope<void>(
    canPop: !_searching,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && _searching) _closeSearch();
    },
    child: Scaffold(
      resizeToAvoidBottomInset: false,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF2F3F7), Color(0xFFEBEDF3), Color(0xFFF2F3F7)],
            stops: [0, .55, 1],
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: _destination == AppDestination.profile
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFFF0F1FD),
                      Color(0xFFE8EBF8),
                      Color(0xFFF5F5FC),
                    ],
                  )
                : const RadialGradient(
                    center: Alignment(.85, -.5),
                    radius: 1.3,
                    colors: [Color(0xA6FFFFFF), Color(0x00FFFFFF)],
                  ),
          ),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: LayoutBuilder(
                  builder: (context, bounds) {
                    final height = bounds.maxHeight;
                    final showingChats = _destination == AppDestination.chats;
                    final showingCart = _destination == AppDestination.basket;
                    final showingProfile =
                        _destination == AppDestination.profile;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: [
                          Expanded(
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                IgnorePointer(
                                  ignoring: _searching,
                                  child: ExcludeSemantics(
                                    excluding: _searching,
                                    child: ImageFiltered(
                                      enabled: _searching,
                                      imageFilter: ui.ImageFilter.blur(
                                        sigmaX: 9,
                                        sigmaY: 9,
                                      ),
                                      child: showingChats
                                          ? _chatsContent()
                                          : showingCart
                                          ? _cartContent()
                                          : showingProfile
                                          ? _profileContent()
                                          : Column(
                                              children: [
                                                const SizedBox(height: 16),
                                                _header(),
                                                const SizedBox(height: 18),
                                                Expanded(
                                                  child: AnimatedSwitcher(
                                                    duration:
                                                        MediaQuery.disableAnimationsOf(
                                                          context,
                                                        )
                                                        ? Duration.zero
                                                        : const Duration(
                                                            milliseconds: 260,
                                                          ),
                                                    switchInCurve:
                                                        Curves.easeOutCubic,
                                                    transitionBuilder:
                                                        (child, animation) =>
                                                            FadeTransition(
                                                              opacity:
                                                                  animation,
                                                              child: child,
                                                            ),
                                                    child: _content(),
                                                  ),
                                                ),
                                                const SizedBox(height: 12),
                                              ],
                                            ),
                                    ),
                                  ),
                                ),
                                if (_searching) ...[
                                  Positioned.fill(
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      excludeFromSemantics: true,
                                      onTap: _closeSearch,
                                    ),
                                  ),
                                  _searchOverlay(height),
                                ],
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: FloatingNavigation(
                              value: _destination,
                              onChanged: _navigate,
                              onAddListing: _showListingDraft,
                            ),
                          ),
                          AnimatedContainer(
                            height: 16,
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : const Duration(milliseconds: 300),
                            curve: Curves.easeOutCubic,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _searchOverlay(double viewportHeight) => LayoutBuilder(
    builder: (context, constraints) {
      final top = (viewportHeight * .035).clamp(12.0, 28.0);
      final keyboard = MediaQuery.viewInsetsOf(context).bottom;
      final available = math.max(0.0, constraints.maxHeight - top);
      final keyboardSpace = math.max(
        180.0,
        viewportHeight - keyboard - top - 12,
      );
      final panel = Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: EdgeInsets.only(top: top),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: math.min(available, keyboardSpace),
            ),
            child: ListenableBuilder(
              listenable: _marketSearch,
              builder: (context, _) {
                final scope = _marketSearch.scope;
                final partsCount = _marketFilters
                    .copyWith(category: MarketCategory.parts)
                    .activeCount;
                final carsCount = _marketFilters
                    .copyWith(category: MarketCategory.cars)
                    .activeCount;
                return MarketplaceSearchPanel(
                  key: const ValueKey('marketplace-search-panel'),
                  controller: _marketSearch,
                  queryController: _search,
                  onClose: _closeSearch,
                  onFilters: () => _showFilters(keepSearch: true),
                  onOpenListing: _openSearchListing,
                  onToggleFavorite: (listing) =>
                      unawaited(_marketSearch.toggleFavorite(listing)),
                  favorites: _marketSearch.favoriteIds,
                  expanded: _searchExpanded,
                  onExpand: () => setState(() => _searchExpanded = true),
                  filterCount: switch (scope) {
                    SearchScope.all => partsCount + carsCount,
                    SearchScope.parts => partsCount,
                    SearchScope.cars => carsCount,
                  },
                );
              },
            ),
          ),
        ),
      );
      return TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        child: panel,
        builder: (context, value, child) => Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, -8 * (1 - value)),
            child: child,
          ),
        ),
      );
    },
  );

  Widget _header() => GlassSurface(
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 58),
      child: Row(
        children: [
          _HeaderButton(
            label: context.tr(AppText.filters),
            icon: LineIconType.filter,
            count: _marketFilters.copyWith(category: _category).activeCount,
            onPressed: _showFilters,
          ),
          Expanded(
            child: CategorySwitch(
              value: _category,
              compact: true,
              onChanged: (value) {
                setState(() {
                  _category = value;
                  _marketFilters = _marketFilters.copyWith(category: value);
                });
                _marketSearch.updateFilters(_marketFilters);
                _rememberFilters();
              },
            ),
          ),
          _HeaderButton(
            label: context.tr(AppText.search),
            icon: LineIconType.search,
            onPressed: _openSearch,
          ),
        ],
      ),
    ),
  );

  Widget _chatsContent() => widget.showLiveListings && !widget.previewChats
      ? LiveChatsSection(
          controller: _liveChat,
          ensureAuthenticated: _ensureAuthenticated,
          onOpenListing: _openListing,
        )
      : ChatsSection(controller: _chatInbox);

  Widget _cartContent() => widget.showLiveListings
      ? LiveCartSection(
          controller: _liveCart,
          ensureAuthenticated: _ensureAuthenticated,
          onBrowse: () => _navigate(AppDestination.home),
          onProductChat: _contactSeller,
        )
      : CartSection(
          controller: _cart,
          onBrowse: () => _navigate(AppDestination.home),
          onProductChat: _openProductChat,
          onCarChat: _openCarChat,
        );

  Widget _profileContent() => widget.showLiveListings
      ? ListenableBuilder(
          listenable: _marketSearch,
          builder: (context, _) => CommerceAccountSection(
            api: _commerce,
            ensureAuthenticated: _ensureAuthenticated,
            onOrders: _showOrders,
            onChats: () => _navigate(AppDestination.chats),
            favoriteCount: _marketSearch.favoriteIds.length,
            onFavorites: _showFavorites,
            vehicleSection: _myVehicleCard(),
          ),
        )
      : ProfileSection(controller: _profile, vehicleSection: _myVehicleCard());

  Widget _content() {
    return switch (_destination) {
      AppDestination.home => _homeContent(),
      AppDestination.chats => _EmptySection(
        key: const ValueKey('chats'),
        icon: LineIconType.chat,
        title: context.tr(AppText.chats),
        subtitle: context.tr(AppText.messagesHere),
      ),
      AppDestination.basket => _EmptySection(
        key: const ValueKey('basket'),
        icon: LineIconType.basket,
        title: context.tr(AppText.emptyBasket),
        subtitle: context.tr(AppText.selectedItems),
      ),
      AppDestination.profile => _profileContent(),
    };
  }

  void _selectHomeCondition(ItemCondition condition) {
    setState(() {
      _marketFilters = _marketFilters.copyWith(
        parts: _marketFilters.parts.copyWith(condition: condition),
      );
    });
    _marketSearch.updateFilters(_marketFilters);
    _rememberFilters();
  }

  void _openHomeCollection(HomeCollection collection) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => Scaffold(
          backgroundColor: const Color(0xFFF0F2F8),
          appBar: AppBar(
            title: Text(collection.title),
            backgroundColor: const Color(0xFFF0F2F8),
          ),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ListenableBuilder(
                listenable: _marketSearch,
                builder: (context, _) => MarketplaceHomeSection(
                  api: _api,
                  filters: collection.filters,
                  queryOverrides: collection.query,
                  collection: true,
                  listingsEnabled: widget.showLiveListings,
                  favoriteIds: _marketSearch.favoriteIds,
                  onOpenListing: _openListing,
                  onToggleFavorite: (listing) =>
                      unawaited(_marketSearch.toggleFavorite(listing)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _homeContent() {
    if (!_filtersLoaded) return const SizedBox.shrink();
    final filters = _marketFilters.copyWith(category: _category);
    final feed = ListenableBuilder(
      key: const ValueKey('home'),
      listenable: Listenable.merge([_marketSearch, _listingActivity]),
      builder: (context, _) => MarketplaceHomeSection(
        api: _api,
        filters: filters,
        listingsEnabled: widget.showLiveListings,
        recent: _listingActivity.recent,
        favoriteIds: _marketSearch.favoriteIds,
        onPartCategoryChanged: _selectPartCategory,
        onRegionChanged: _selectRegion,
        onConditionChanged: _selectHomeCondition,
        onBrowse: _openHomeCollection,
        onOpenListing: _openListing,
        onToggleFavorite: (listing) =>
            unawaited(_marketSearch.toggleFavorite(listing)),
      ),
    );
    final summaryFilters = _category == MarketCategory.parts
        ? filters.copyWith(
            parts: filters.parts.copyWith(condition: ItemCondition.all),
          )
        : filters;
    if (!summaryFilters.isActive) {
      return feed;
    }
    final brand = _category == MarketCategory.parts
        ? filters.parts.brand
        : filters.cars.brand;
    final model = _category == MarketCategory.parts
        ? filters.parts.model
        : filters.cars.model;
    return Column(
      key: const ValueKey('filtered-home'),
      children: [
        GlassSurface(
          radius: 17,
          child: ListTile(
            contentPadding: const EdgeInsets.only(left: 14, right: 4),
            title: Text(
              '${context.tr(AppText.filterApplied)} · ${filters.activeCount}',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            subtitle: brand == null
                ? null
                : Text(
                    [brand, ?model].join(' '),
                    style: const TextStyle(fontSize: 12),
                  ),
            onTap: _showFilters,
            trailing: IconButton(
              tooltip: context.tr(AppText.clearFilters),
              onPressed: () => setState(() {
                _marketFilters = _category == MarketCategory.parts
                    ? _marketFilters.copyWith(parts: const PartsFilters())
                    : _marketFilters.copyWith(cars: const CarsFilters());
                _marketSearch.updateFilters(_marketFilters);
                _rememberFilters();
              }),
              icon: const LineIcon(LineIconType.close, size: 18),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Expanded(child: feed),
      ],
    );
  }
}

class _HeaderButton extends StatelessWidget {
  const _HeaderButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.count = 0,
  });

  final String label;
  final LineIconType icon;
  final VoidCallback onPressed;
  final int count;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 44,
    height: 54,
    child: IconButton(
      tooltip: label,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        padding: EdgeInsets.zero,
        overlayColor: Colors.white.withValues(alpha: .3),
      ),
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          if (icon == LineIconType.filter)
            const _FilterButtonIcon()
          else
            MarketplaceIcon(icon, size: 23),
          if (count > 0)
            Positioned(
              top: -2,
              right: -3,
              child: Container(
                constraints: const BoxConstraints(minWidth: 15, minHeight: 15),
                padding: const EdgeInsets.symmetric(horizontal: 3),
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: Color(0xFF333B4D),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '$count',
                  style: const TextStyle(
                    fontSize: 9,
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _FilterButtonIcon extends StatelessWidget {
  const _FilterButtonIcon();

  @override
  Widget build(BuildContext context) => Container(
    width: 34,
    height: 34,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFAFFFFFF), Color(0xF0F1F2F5), Color(0xD9E9ECF1)],
        stops: [0, .55, 1],
      ),
      border: Border.all(color: const Color(0xE6FFFFFF)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x1A6B7280),
          blurRadius: 9,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: const LineIcon(
      LineIconType.filter,
      size: 18,
      color: Color(0xFF5D6469),
    ),
  );
}

class _EmptySection extends StatelessWidget {
  const _EmptySection({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final LineIconType icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              LineIcon(icon, size: 44, color: const Color(0xFF8C929D)),
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: Color(0xFF777D88)),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
