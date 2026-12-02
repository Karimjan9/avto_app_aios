import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.radius = 100,
    this.highlighted = false,
  });

  final Widget child;
  final double radius;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(radius);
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
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: corners,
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
              border: Border.all(
                color: Colors.white.withValues(alpha: .92),
                width: 1,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
