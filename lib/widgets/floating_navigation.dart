import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import 'glass_surface.dart';
import 'line_icon.dart';
import 'marketplace_icon.dart';

enum AppDestination {
  home(AppText.home, LineIconType.home),
  chats(AppText.chats, LineIconType.chat),
  basket(AppText.basket, LineIconType.basket),
  profile(AppText.profile, LineIconType.profile);

  const AppDestination(this.text, this.icon);

  final AppText text;
  final LineIconType icon;
}

class FloatingNavigation extends StatelessWidget {
  const FloatingNavigation({
    super.key,
    required this.value,
    required this.onChanged,
    required this.onAddListing,
  });

  final AppDestination value;
  final ValueChanged<AppDestination> onChanged;
  final VoidCallback onAddListing;

  @override
  Widget build(BuildContext context) {
    final height = math.max(
      68.0,
      MediaQuery.textScalerOf(context).scale(12) + 53,
    );
    final radius = height / 2;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: GlassSurface(
              key: const ValueKey('navigation-tabs'),
              radius: radius,
              blurBackdrop: false,
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: LayoutBuilder(
                  builder: (context, bounds) {
                    final itemWidth =
                        bounds.maxWidth / AppDestination.values.length;
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween(end: value.index.toDouble()),
                          duration: reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 420),
                          curve: Curves.easeOutCubic,
                          builder: (context, position, child) => Positioned(
                            left: position * itemWidth,
                            top: 0,
                            bottom: 0,
                            width: itemWidth,
                            child: child!,
                          ),
                          child: const GlassSurface(
                            highlighted: true,
                            blurBackdrop: false,
                            child: SizedBox.expand(),
                          ),
                        ),
                        Row(
                          children: [
                            for (final destination in AppDestination.values)
                              Expanded(child: _button(context, destination)),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: height,
            child: GlassSurface(
              key: const ValueKey('navigation-add'),
              radius: radius,
              blurBackdrop: false,
              child: IconButton(
                tooltip: context.tr(AppText.createListing),
                onPressed: onAddListing,
                icon: const Icon(Icons.add_rounded, size: 34),
                style: IconButton.styleFrom(
                  foregroundColor: const Color(0xFF222831),
                  overlayColor: Colors.white.withValues(alpha: .16),
                  padding: EdgeInsets.zero,
                  shape: const CircleBorder(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _button(BuildContext context, AppDestination destination) {
    final selected = value == destination;
    final color = selected ? const Color(0xFF111619) : const Color(0xFF777A80);
    return Semantics(
      selected: selected,
      child: TextButton(
        onPressed: () => onChanged(destination),
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          foregroundColor: color,
          overlayColor: Colors.white.withValues(alpha: .16),
          shape: const StadiumBorder(),
          minimumSize: const Size(48, 64),
        ),
        child: SizedBox.expand(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              MarketplaceIcon.navigation(
                destination.icon,
                size: 26,
                color: selected ? Colors.black : const Color(0xFF50565F),
                selected: selected,
              ),
              const SizedBox(height: 5),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  context.tr(destination.text),
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.15,
                    letterSpacing: -.25,
                    color: color,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
