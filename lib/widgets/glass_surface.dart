import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.radius = 100,
    this.highlighted = false,
    this.blurBackdrop = true,
  });

  final Widget child;
  final double radius;
  final bool highlighted;
  final bool blurBackdrop;

  static BoxDecoration decoration({
    required double radius,
    bool highlighted = false,
  }) => BoxDecoration(
    borderRadius: BorderRadius.circular(radius),
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Colors.white.withValues(alpha: highlighted ? .8 : .57),
        Colors.white.withValues(alpha: highlighted ? .33 : .17),
        Colors.white.withValues(alpha: highlighted ? .66 : .42),
      ],
      stops: const [0, .58, 1],
    ),
    border: Border.all(color: const Color(0xEBFFFFFF)),
  );

  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(radius);
    final surface = DecoratedBox(
      decoration: decoration(radius: radius, highlighted: highlighted),
      child: child,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF636B7E).withValues(alpha: .075),
            blurRadius: highlighted ? 17 : 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: corners,
        child: blurBackdrop
            ? BackdropFilter(filter: _blur, child: surface)
            : surface,
      ),
    );
  }

  static final _blur = ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18);
}
