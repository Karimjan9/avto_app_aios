import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../profile/profile_controller.dart';
import '../settings/language_controller.dart';
import '../widgets/glass_surface.dart';
import '../widgets/language_flag.dart';
import '../widgets/profile_artwork.dart';
import '../widgets/profile_icon.dart';
import 'language_selection.dart';
import 'profile_details.dart';

class ProfileSection extends StatelessWidget {
  const ProfileSection({
    super.key,
    required this.controller,
    this.vehicleSection,
  });

  final ProfileController controller;
  final Widget? vehicleSection;

  void _open(BuildContext context, Widget page) {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  Future<void> _chooseLanguage(BuildContext context) async {
    final settings = LanguageScope.of(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: GlassSurface(
              radius: 30,
              child: LanguagePicker(
                initialLanguage: settings.language,
                onSave: (language) async {
                  final saved = await settings.select(language);
                  if (saved && sheetContext.mounted) {
                    Navigator.pop(sheetContext);
                  }
                  return saved;
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => LayoutBuilder(
      builder: (context, bounds) => SingleChildScrollView(
        key: const ValueKey('profile-scroll'),
        padding: const EdgeInsets.fromLTRB(4, 10, 4, 14),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (bounds.maxHeight - 24).clamp(0, double.infinity),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _brand(context),
              Padding(
                padding: const EdgeInsets.only(top: 14, bottom: 12, left: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.tr(AppText.profile),
                        style: const TextStyle(
                          fontSize: 33,
                          height: 1.15,
                          letterSpacing: -.9,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF101622),
                        ),
                      ),
                    ),
                    GlassSurface(
                      radius: 14,
                      highlighted: true,
                      child: IconButton(
                        key: const ValueKey('profile-header-notifications'),
                        tooltip: context.tr(AppText.notifications),
                        onPressed: () => _open(
                          context,
                          ProfileNotificationsPage(controller: controller),
                        ),
                        style: IconButton.styleFrom(
                          minimumSize: const Size.square(43),
                          padding: const EdgeInsets.all(10),
                        ),
                        icon: const ProfileIcon(ProfileIconType.bell, size: 25),
                      ),
                    ),
                  ],
                ),
              ),
              _identity(context, bounds.maxWidth),
              if (vehicleSection != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: vehicleSection,
                ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: _newListing(context),
              ),
              _activities(context),
              Padding(
                padding: const EdgeInsets.only(top: 13),
                child: _settings(context),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _brand(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 6),
    child: Row(
      children: [
        const ProfileIcon(
          ProfileIconType.car,
          size: 28,
          color: Color(0xFF185CFA),
        ),
        const SizedBox(width: 6),
        const Text(
          'Avto',
          style: TextStyle(
            fontSize: 25,
            height: 1.1,
            fontWeight: FontWeight.w800,
            fontStyle: FontStyle.italic,
            letterSpacing: -.7,
            color: Color(0xFF111928),
          ),
        ),
        Container(
          width: 1,
          height: 27,
          margin: const EdgeInsets.symmetric(horizontal: 14),
          color: const Color(0xFF9BA3B5),
        ),
        Expanded(
          child: Text(
            context.tr(AppText.marketplaceTagline),
            maxLines: 2,
            style: const TextStyle(
              fontSize: 11.5,
              height: 1.25,
              color: Color(0xFF626C82),
              fontWeight: FontWeight.w400,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _identity(BuildContext context, double width) {
    final avatarSize = (width * .215).clamp(66.0, 86.0);
    return Container(
      constraints: const BoxConstraints(minHeight: 120),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2B83FF), Color(0xFF1558F6), Color(0xFF1244DB)],
          stops: [0, .52, 1],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2B3B6DFA),
            blurRadius: 20,
            offset: Offset(0, 9),
          ),
        ],
        border: Border.all(color: const Color(0x806CB0FF)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          Positioned(
            right: -1,
            top: 0,
            bottom: 0,
            child: Opacity(
              opacity: .62,
              child: ProfileCarArtwork(width: width * .29, height: 120),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 17),
            child: Row(
              children: [
                ProfileAvatar(size: avatarSize),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        controller.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          height: 1.1,
                          letterSpacing: -.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0x5C9AC7FF), Color(0x334D90FF)],
                          ),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0x4DCEE3FF)),
                        ),
                        child: TextButton(
                          key: const ValueKey('profile-edit'),
                          onPressed: () async {
                            await controller.load();
                            if (!context.mounted) {
                              return;
                            }
                            _open(
                              context,
                              ProfileEditPage(controller: controller),
                            );
                          },
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 7,
                            ),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            minimumSize: const Size(0, 34),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const ProfileIcon(
                                ProfileIconType.pencil,
                                size: 18,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  context.tr(AppText.editProfile),
                                  maxLines: 2,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    height: 1.15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _newListing(BuildContext context) => Container(
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFFAD26), Color(0xFFFF820A), Color(0xFFFF7900)],
      ),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0x66FFE4BD)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x26FF8D26),
          blurRadius: 16,
          offset: Offset(0, 6),
        ),
      ],
    ),
    child: TextButton(
      key: const ValueKey('profile-new-listing'),
      onPressed: () =>
          _open(context, CreateListingPage(controller: controller)),
      style: TextButton.styleFrom(
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const ProfileIcon(
            ProfileIconType.plus,
            size: 25,
            color: Colors.white,
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              context.tr(AppText.createListing),
              style: const TextStyle(
                fontSize: 17,
                height: 1.1,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _activities(BuildContext context) {
    final options = [
      (
        ProfileActivity.listings,
        AppText.myListings,
        controller.listingsCount,
        ProfileIconType.car,
        const Color(0xFF0A70FA),
        const Color(0xFF46BDFF),
      ),
      (
        ProfileActivity.purchases,
        AppText.myPurchases,
        controller.purchasesCount,
        ProfileIconType.basket,
        const Color(0xFFFF8C00),
        const Color(0xFFFFC450),
      ),
      (
        ProfileActivity.favorites,
        AppText.favorites,
        controller.favoritesCount,
        ProfileIconType.heart,
        const Color(0xFFFF4C48),
        const Color(0xFFFF8270),
      ),
      (
        ProfileActivity.savedSearches,
        AppText.savedSearches,
        controller.savedSearchesCount,
        ProfileIconType.bookmark,
        const Color(0xFF0EA893),
        const Color(0xFF35DBC5),
      ),
    ];
    return Column(
      children: [
        for (var row = 0; row < 2; row++) ...[
          if (row != 0) const SizedBox(height: 10),
          Row(
            children: [
              for (var column = 0; column < 2; column++) ...[
                if (column != 0) const SizedBox(width: 10),
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final option = options[row * 2 + column];
                      return _ActivityTile(
                        key: ValueKey('profile-activity-${option.$1.name}'),
                        activity: option.$1,
                        title: context.tr(option.$2),
                        count: option.$3,
                        icon: option.$4,
                        color: option.$5,
                        lightColor: option.$6,
                        onPressed: () => _open(
                          context,
                          ProfileActivityPage(
                            controller: controller,
                            activity: option.$1,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }

  Widget _settings(BuildContext context) => GlassSurface(
    radius: 18,
    highlighted: true,
    child: Column(
      children: [
        _setting(
          context,
          key: 'profile-language',
          title: AppText.language,
          leading: LanguageFlag(context.appLanguage, width: 27),
          trailing: Text(
            context.appLanguage.nativeName,
            style: const TextStyle(fontSize: 13, color: Color(0xFF69738A)),
          ),
          onTap: () => _chooseLanguage(context),
        ),
        _divider(),
        _setting(
          context,
          key: 'profile-notifications',
          title: AppText.notifications,
          leading: const ProfileIcon(ProfileIconType.bell, size: 24),
          onTap: () =>
              _open(context, ProfileNotificationsPage(controller: controller)),
        ),
        _divider(),
        _setting(
          context,
          key: 'profile-security',
          title: AppText.security,
          leading: const ProfileIcon(ProfileIconType.shield, size: 24),
          onTap: () => _open(context, const ProfileSecurityPage()),
        ),
        _divider(),
        _setting(
          context,
          key: 'profile-help',
          title: AppText.help,
          leading: const ProfileIcon(ProfileIconType.help, size: 24),
          onTap: () => _open(context, const ProfileHelpPage()),
        ),
      ],
    ),
  );

  Widget _divider() => const Padding(
    padding: EdgeInsets.only(left: 47, right: 12),
    child: Divider(height: 1, thickness: .7, color: Color(0xFFD4DAE7)),
  );

  Widget _setting(
    BuildContext context, {
    required String key,
    required AppText title,
    required Widget leading,
    Widget? trailing,
    required VoidCallback onTap,
  }) => ListTile(
    key: ValueKey(key),
    dense: true,
    minTileHeight: 47,
    minLeadingWidth: 24,
    horizontalTitleGap: 10,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    leading: SizedBox(width: 24, child: Center(child: leading)),
    title: Text(
      context.tr(title),
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: Color(0xFF131A28),
      ),
    ),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (trailing != null) ...[trailing, const SizedBox(width: 10)],
        const ProfileIcon(
          ProfileIconType.chevron,
          size: 16,
          color: Color(0xFF5D677E),
        ),
      ],
    ),
    onTap: onTap,
  );
}

class _ActivityTile extends StatefulWidget {
  const _ActivityTile({
    super.key,
    required this.activity,
    required this.title,
    required this.count,
    required this.icon,
    required this.color,
    required this.lightColor,
    required this.onPressed,
  });
  final ProfileActivity activity;
  final String title;
  final int count;
  final ProfileIconType icon;
  final Color color;
  final Color lightColor;
  final VoidCallback onPressed;

  @override
  State<_ActivityTile> createState() => _ActivityTileState();
}

class _ActivityTileState extends State<_ActivityTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: _pressed ? .975 : 1,
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 150),
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xF5FFFFFF), Color(0xC7FFFFFF)],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xEBFFFFFF)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1256649A),
            blurRadius: 17,
            offset: Offset(0, 7),
          ),
        ],
      ),
      child: Listener(
        onPointerDown: (_) => setState(() => _pressed = true),
        onPointerUp: (_) => setState(() => _pressed = false),
        onPointerCancel: (_) => setState(() => _pressed = false),
        child: TextButton(
          onPressed: widget.onPressed,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.all(12),
            minimumSize: const Size.fromHeight(94),
            foregroundColor: const Color(0xFF151A26),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [widget.lightColor, widget.color],
                      ),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: .35),
                      ),
                    ),
                    child: ProfileIcon(
                      widget.icon,
                      size: 27,
                      color: Colors.white,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: widget.color.withValues(alpha: .09),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      '${widget.count}',
                      key: ValueKey('profile-count-${widget.activity.name}'),
                      style: TextStyle(
                        fontSize: 17,
                        height: 1.2,
                        color: widget.color,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                widget.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.15,
                  letterSpacing: -.25,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
