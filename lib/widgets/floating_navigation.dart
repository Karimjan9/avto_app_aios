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
  });

  final AppDestination value;
  final ValueChanged<AppDestination> onChanged;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final diameter = math.max(70.0, constraints.maxWidth * .205);
      final height = math.max(
        diameter,
        MediaQuery.textScalerOf(context).scale(12) + 53,
      );
      final reduceMotion = MediaQuery.disableAnimationsOf(context);
      return SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: GlassSurface(
                child: SizedBox(
                  height: height - 2,
                  child: LayoutBuilder(
                    builder: (context, bounds) {
                      final itemWidth = (bounds.maxWidth - 10) / 3;
                      return Stack(
                        children: [
                          AnimatedOpacity(
                            opacity: value == AppDestination.profile ? 0 : 1,
                            duration: reduceMotion
                                ? Duration.zero
                                : const Duration(milliseconds: 160),
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(
                                end: math.min(value.index, 2).toDouble(),
                              ),
                              duration: reduceMotion
                                  ? Duration.zero
                                  : const Duration(milliseconds: 420),
                              curve: Curves.easeOutCubic,
                              builder: (context, position, _) => Padding(
                                padding: EdgeInsets.only(
                                  left: 5 + position * itemWidth,
                                  top: 5,
                                ),
                                child: SizedBox(
                                  width: itemWidth,
                                  height: height - 12,
                                  child: const GlassSurface(
                                    highlighted: true,
                                    child: SizedBox.expand(),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            child: Row(
                              children: [
                                for (final destination
                                    in AppDestination.values.take(3))
                                  Expanded(
                                    child: _button(context, destination),
                                  ),
                              ],
                            ),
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
              width: diameter,
              height: height,
              child: GlassSurface(
                highlighted: value == AppDestination.profile,
                child: _button(context, AppDestination.profile),
              ),
            ),
          ],
        ),
      );
    },
  );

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
              MarketplaceIcon(
                destination.icon,
                size: 26,
                color: selected
                    ? const Color(0xFF111619)
                    : const Color(0xFF303638),
                selected: selected,
              ),
              const SizedBox(height: 5),
              Text(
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
            ],
          ),
        ),
      ),
    );
  }
}
