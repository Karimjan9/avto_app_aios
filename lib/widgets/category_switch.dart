import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';

enum MarketCategory {
  parts(AppText.parts),
  cars(AppText.cars);

  const MarketCategory(this.text);

  final AppText text;
}

class CategorySwitch extends StatefulWidget {
  const CategorySwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.compact = false,
  });

  final MarketCategory value;
  final ValueChanged<MarketCategory> onChanged;
  final bool compact;

  @override
  State<CategorySwitch> createState() => _CategorySwitchState();
}

class _CategorySwitchState extends State<CategorySwitch>
    with TickerProviderStateMixin {
  late final _position = AnimationController.unbounded(
    vsync: this,
    value: widget.value.index.toDouble(),
  );
  late final _press = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 150),
    reverseDuration: const Duration(milliseconds: 230),
  );
  late final _motion = Listenable.merge([_position, _press]);
  late double _target = widget.value.index.toDouble();
  double _dragOrigin = 0;
  double _dragPosition = 0;
  bool _dragging = false;
  bool _reduceMotion = false;
  int? _focusedIndex;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _position.value = widget.value.index.toDouble();
      _press.value = 0;
    }
  }

  @override
  void didUpdateWidget(CategorySwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value &&
        !_dragging &&
        _target != widget.value.index.toDouble()) {
      _settle(widget.value.index.toDouble());
    }
  }

  void _settle(double target, [double velocity = 0]) {
    _target = target;
    if (_reduceMotion) {
      _position.value = target;
      return;
    }
    _position.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 420, damping: 32),
        _position.value,
        target,
        velocity.clamp(-5.0, 5.0),
      ),
    );
  }

  void _setPressed(bool pressed) {
    if (_reduceMotion) return;
    if (pressed) {
      _press.forward();
    } else {
      _press.reverse();
    }
  }

  void _select(MarketCategory value, [double velocity = 0]) {
    _dragging = false;
    _setPressed(false);
    if (value != widget.value) {
      HapticFeedback.selectionClick();
      widget.onChanged(value);
    }
    _settle(value.index.toDouble(), velocity);
  }

  void _cancelDrag() {
    _dragging = false;
    _setPressed(false);
    _settle(widget.value.index.toDouble());
  }

  @override
  void dispose() {
    _position.dispose();
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final height = math.max(
      widget.compact ? 48.0 : 58.0,
      MediaQuery.textScalerOf(context).scale(widget.compact ? 12 : 14) * 2 +
          (widget.compact ? 16 : 20),
    );

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: SizedBox(
        height: height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final contentWidth = constraints.maxWidth - 8;
            final leadingWidth = contentWidth * (widget.compact ? .57 : .5);
            final trailingWidth = contentWidth - leadingWidth;
            final fontSize = widget.compact
                ? (constraints.maxWidth / 22).clamp(10.5, 12.0)
                : 14.0;
            return Directionality(
              textDirection: TextDirection.ltr,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (_) => _setPressed(true),
                onTapUp: (details) => _select(
                  details.localPosition.dx < 4 + leadingWidth
                      ? MarketCategory.parts
                      : MarketCategory.cars,
                ),
                onTapCancel: () {
                  if (!_dragging) _setPressed(false);
                },
                onHorizontalDragStart: (details) {
                  _position.stop();
                  _dragging = true;
                  _dragOrigin = details.localPosition.dx;
                  _dragPosition = _position.value;
                  _setPressed(true);
                },
                onHorizontalDragUpdate: (details) {
                  _position.value =
                      (_dragPosition +
                              (details.localPosition.dx - _dragOrigin) /
                                  leadingWidth)
                          .clamp(0.0, 1.0);
                },
                onHorizontalDragEnd: (details) {
                  final velocity =
                      details.velocity.pixelsPerSecond.dx / leadingWidth;
                  final projected = _position.value + velocity * .07;
                  _select(
                    projected < .5 ? MarketCategory.parts : MarketCategory.cars,
                    velocity,
                  );
                },
                onHorizontalDragCancel: _cancelDrag,
                child: AnimatedBuilder(
                  animation: _motion,
                  builder: (context, _) {
                    final progress = _position.value.clamp(0.0, 1.0);
                    final stretch = _reduceMotion
                        ? 0.0
                        : math.sin(progress * math.pi).abs() * .045;
                    final press = _press.value;
                    return DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(height / 2),
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFE5E7EA), Color(0xFFF0F1F3)],
                        ),
                        border: Border.all(color: const Color(0xFFF1F2F4)),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x09000000),
                            blurRadius: 22,
                            offset: Offset(0, 9),
                          ),
                        ],
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            left:
                                4 +
                                _position.value.clamp(-.012, 1.012) *
                                    leadingWidth,
                            top: 4,
                            width: ui.lerpDouble(
                              leadingWidth,
                              trailingWidth,
                              progress,
                            ),
                            height: height - 8,
                            child: Transform.scale(
                              scaleX: 1 + stretch + press * .018,
                              scaleY: 1 + press * .065 - stretch * .3,
                              child: _GlassThumb(pressed: press),
                            ),
                          ),
                          Positioned.fill(
                            child: Row(
                              children: [
                                for (final category in MarketCategory.values)
                                  Expanded(
                                    flex: widget.compact
                                        ? (category == MarketCategory.parts
                                              ? 57
                                              : 43)
                                        : 1,
                                    child: _segment(
                                      category,
                                      category == MarketCategory.parts
                                          ? 1 - progress
                                          : progress,
                                      fontSize,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _segment(MarketCategory category, double weight, double fontSize) {
    final color = Color.lerp(
      const Color(0xFF77797D),
      const Color(0xFF18191B),
      weight,
    )!;
    final iconColor = Color.lerp(
      const Color(0xFF373C3F),
      const Color(0xFF18191B),
      weight,
    )!;
    return Semantics(
      label: context.tr(category.text),
      button: true,
      selected: widget.value == category,
      inMutuallyExclusiveGroup: true,
      onTap: () => _select(category),
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.enter): () =>
              _select(category),
          const SingleActivator(LogicalKeyboardKey.space): () =>
              _select(category),
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
              _select(MarketCategory.parts),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
              _select(MarketCategory.cars),
        },
        child: Focus(
          onFocusChange: (focused) => setState(
            () => _focusedIndex = focused
                ? category.index
                : _focusedIndex == category.index
                ? null
                : _focusedIndex,
          ),
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: Container(
              height: double.infinity,
              margin: const EdgeInsets.all(4),
              padding: EdgeInsets.symmetric(
                horizontal: widget.compact ? 3 : 10,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(100),
                border: _focusedIndex == category.index
                    ? Border.all(color: const Color(0xFF7D899B), width: 1.5)
                    : null,
              ),
              child: ExcludeSemantics(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CustomPaint(
                      size: Size.square(widget.compact ? 18 : 23),
                      painter: _CategoryIcon(category, iconColor, weight),
                    ),
                    SizedBox(width: widget.compact ? 4 : 8),
                    Flexible(
                      child: Text(
                        context.tr(category.text),
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: fontSize,
                          height: 1.1,
                          letterSpacing: -.3,
                          color: color,
                          fontWeight: FontWeight.lerp(
                            FontWeight.w500,
                            FontWeight.w700,
                            weight,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassThumb extends StatelessWidget {
  const _GlassThumb({required this.pressed});

  final double pressed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(100),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF404651).withValues(alpha: .08),
            offset: Offset(0, 3 + pressed),
            blurRadius: 10 + pressed * 4,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(100),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(100),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: .7 + pressed * .1),
                  Colors.white.withValues(alpha: .22),
                  Colors.white.withValues(alpha: .5),
                ],
                stops: const [0, .6, 1],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: .93),
                width: 1.2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryIcon extends CustomPainter {
  const _CategoryIcon(this.category, this.color, this.emphasis);

  final MarketCategory category;
  final Color color;
  final double emphasis;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 32, size.height / 32);
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.1
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    if (category == MarketCategory.parts) {
      final outline = Path();
      const corners = [
        (-.30, 11.3),
        (-.18, 11.3),
        (-.14, 14.4),
        (.14, 14.4),
        (.18, 11.3),
        (.30, 11.3),
      ];
      for (var tooth = 0; tooth < 8; tooth++) {
        for (var corner = 0; corner < corners.length; corner++) {
          final angle = tooth * math.pi / 4 + corners[corner].$1;
          final radius = corners[corner].$2;
          final point = Offset(
            16 + math.cos(angle) * radius,
            16 + math.sin(angle) * radius,
          );
          if (tooth == 0 && corner == 0) {
            outline.moveTo(point.dx, point.dy);
          } else {
            outline.lineTo(point.dx, point.dy);
          }
        }
      }
      outline.close();
      final planes = Path.from(outline)
        ..fillType = PathFillType.evenOdd
        ..addOval(Rect.fromCircle(center: const Offset(16, 16), radius: 5.1));
      canvas.drawPath(
        planes,
        Paint()..color = color.withValues(alpha: .11 + emphasis * .08),
      );
      canvas.drawPath(outline, pen);
      canvas.drawCircle(const Offset(16, 16), 5.1, pen);
      canvas.restore();
      return;
    }

    final roof = Path()
      ..moveTo(6, 13)
      ..lineTo(9.1, 6.4)
      ..quadraticBezierTo(9.7, 4.6, 12, 4.6)
      ..lineTo(21, 4.6)
      ..quadraticBezierTo(23, 4.6, 23.8, 6.4)
      ..lineTo(27, 13)
      ..close();
    final body = Path()
      ..moveTo(6, 13)
      ..lineTo(3.8, 17.2)
      ..lineTo(3.8, 27)
      ..lineTo(8, 27)
      ..lineTo(8, 23.5)
      ..lineTo(24, 23.5)
      ..lineTo(24, 27)
      ..lineTo(28.2, 27)
      ..lineTo(28.2, 17.2)
      ..lineTo(26, 13)
      ..close();
    canvas.drawPath(
      roof,
      Paint()..color = color.withValues(alpha: .68 + emphasis * .32),
    );
    canvas.drawPath(roof, pen);
    canvas.drawPath(
      body,
      Paint()..color = color.withValues(alpha: .14 + emphasis * .06),
    );
    canvas.drawPath(body, pen);
    final details = Path()
      ..moveTo(2.8, 12.2)
      ..lineTo(6, 13)
      ..moveTo(26, 13)
      ..lineTo(29.2, 12.2)
      ..moveTo(7.4, 17.8)
      ..lineTo(11.5, 18.7)
      ..lineTo(11.2, 20)
      ..lineTo(7.7, 19.5)
      ..close()
      ..moveTo(24.6, 17.8)
      ..lineTo(20.5, 18.7)
      ..lineTo(20.8, 20)
      ..lineTo(24.3, 19.5)
      ..close();
    canvas.drawPath(details, pen..strokeWidth = 1.7);
    final solid = Paint()..color = color;
    for (final left in [3.8, 24.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, 23.5, 4.2, 3.5),
          const Radius.circular(.7),
        ),
        solid,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(12.2, 22.1, 7.6, 1.8),
        const Radius.circular(.6),
      ),
      solid,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CategoryIcon oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.category != category ||
      oldDelegate.emphasis != emphasis;
}
