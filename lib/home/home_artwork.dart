import 'package:flutter/widgets.dart';

/// All ten shortcut photos share one decoded, size-bounded local atlas.
class HomeArtwork extends StatelessWidget {
  const HomeArtwork({super.key, required this.index});
  final int index;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.maxWidth;
        return ClipRect(
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minWidth: size * 5,
            maxWidth: size * 5,
            minHeight: size * 2,
            maxHeight: size * 2,
            child: Transform.translate(
              offset: Offset(-(index % 5) * size, -(index ~/ 5) * size),
              child: Image.asset(
                'assets/images/home/shortcuts.webp',
                width: size * 5,
                height: size * 2,
                fit: BoxFit.fill,
                cacheWidth: 1000,
                errorBuilder: (_, _, _) =>
                    const ColoredBox(color: Color(0xFFE0E4EB)),
              ),
            ),
          ),
        );
      },
    ),
  );
}
