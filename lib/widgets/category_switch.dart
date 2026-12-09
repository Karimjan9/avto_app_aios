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
  static const _leftCategory = MarketCategory.cars;
  static const _rightCategory = MarketCategory.parts;

  static double _positionFor(MarketCategory category) =>
      category == _leftCategory ? 0 : 1;

  late final _position = AnimationController.unbounded(
    vsync: this,
    value: _positionFor(widget.value),
  );
  late final _press = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 150),
    reverseDuration: const Duration(milliseconds: 230),
  );
  late final _motion = Listenable.merge([_position, _press]);
  late double _target = _positionFor(widget.value);
  double _dragOrigin = 0;
  double _dragPosition = 0;
  bool _dragging = false;
  bool _reduceMotion = false;
  MarketCategory? _focusedCategory;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _position.value = _positionFor(widget.value);
      _press.value = 0;
    }
  }

  @override
  void didUpdateWidget(CategorySwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = _positionFor(widget.value);
    if (oldWidget.value != widget.value && !_dragging && _target != target) {
      _settle(target);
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
    _settle(_positionFor(value), velocity);
  }

  void _cancelDrag() {
    _dragging = false;
    _setPressed(false);
    _settle(_positionFor(widget.value));
  }

  @override
  void dispose() {
    _position.dispose();
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: LayoutBuilder(
        builder: (context, constraints) {
          const inset = 4.0;
          const gap = 4.0;
          const thumbVerticalInset = 1.5;
          final leadingFlex = widget.compact ? 56 : 50;
          final contentWidth = constraints.maxWidth - 2 * inset - gap;
          final leadingWidth = contentWidth * leadingFlex / 100;
          final trailingWidth = contentWidth - leadingWidth;
          final thumbTravel = leadingWidth + gap;
          final centerDistance = contentWidth / 2 + gap;
          final fontSize = widget.compact
              ? (constraints.maxWidth * .06).clamp(10.5, 14.0)
              : 15.0;
          final height = constraints.constrainHeight(
            math.max(
              widget.compact ? 48.0 : 58.0,
              MediaQuery.textScalerOf(context).scale(fontSize) * 2 + 16,
            ),
          );
          return SizedBox(
            height: height,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (_) => _setPressed(true),
                onTapUp: (details) => _select(
                  details.localPosition.dx < inset + leadingWidth + gap / 2
                      ? _leftCategory
                      : _rightCategory,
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
                                  centerDistance)
                          .clamp(0.0, 1.0);
                },
                onHorizontalDragEnd: (details) {
                  final velocity =
                      details.velocity.pixelsPerSecond.dx / centerDistance;
                  final projected = _position.value + velocity * .07;
                  _select(
                    projected < .5 ? _leftCategory : _rightCategory,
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
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFFE5E7EB), Color(0xFFEBEDF1)],
                        ),
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            left:
                                inset +
                                _position.value.clamp(-.012, 1.012) *
                                    thumbTravel,
                            top: thumbVerticalInset,
                            width: ui.lerpDouble(
                              leadingWidth,
                              trailingWidth,
                              progress,
                            ),
                            height: height - 2 * thumbVerticalInset,
                            child: Transform.scale(
                              scaleX: 1 + stretch + press * .018,
                              scaleY: 1 + press * .065 - stretch * .3,
                              child: _GlassThumb(pressed: press),
                            ),
                          ),
                          Positioned.fill(
                            left: inset,
                            right: inset,
                            top: inset,
                            bottom: inset,
                            child: Row(
                              children: [
                                Expanded(
                                  flex: leadingFlex,
                                  child: _segment(
                                    _leftCategory,
                                    1 - progress,
                                    fontSize,
                                  ),
                                ),
                                const SizedBox(width: gap),
                                Expanded(
                                  flex: 100 - leadingFlex,
                                  child: _segment(
                                    _rightCategory,
                                    progress,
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
            ),
          );
        },
      ),
    );
  }

  Widget _segment(MarketCategory category, double weight, double fontSize) {
    final label = context.tr(
      category == _leftCategory
          ? AppText.catalogVehicles
          : AppText.catalogParts,
    );
    final color = Color.lerp(
      const Color(0xFF4E5561),
      const Color(0xFF18191B),
      weight,
    )!;
    return Semantics(
      label: label,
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
              _select(_leftCategory),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
              _select(_rightCategory),
        },
        child: Focus(
          onFocusChange: (focused) => setState(
            () => _focusedCategory = focused
                ? category
                : _focusedCategory == category
                ? null
                : _focusedCategory,
          ),
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(100),
                border: _focusedCategory == category
                    ? Border.all(color: const Color(0xFF7D899B), width: 1.5)
                    : null,
              ),
              child: ExcludeSemantics(
                child: Text(
                  label,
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
    final radius = BorderRadius.circular(100);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: const Color(0x29505B6C),
            offset: Offset(0, 2.5 + pressed),
            blurRadius: 6,
            spreadRadius: -1,
          ),
          const BoxShadow(
            color: Color(0x16505B6C),
            offset: Offset(0, 5),
            blurRadius: 13,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xCCF4F5F8),
                  const Color(0xAAE4E7ED),
                  const Color(0xFFF9FAFC).withValues(alpha: .86 + pressed * .1),
                ],
                stops: const [0, .48, 1],
              ),
              border: Border.all(color: const Color(0xEFFFFFFF), width: 1.15),
            ),
          ),
        ),
      ),
    );
  }
}
