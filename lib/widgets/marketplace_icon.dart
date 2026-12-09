import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'line_icon.dart';

/// The graphite marketplace icon family.
class MarketplaceIcon extends StatelessWidget {
  const MarketplaceIcon(
    this.type, {
    super.key,
    this.size = 24,
    this.color = const Color(0xFF15191C),
    this.selected = false,
  }) : _navigation = false;

  const MarketplaceIcon.navigation(
    this.type, {
    super.key,
    this.size = 24,
    this.color = const Color(0xFF15191C),
    this.selected = false,
  }) : _navigation = true;

  final LineIconType type;
  final double size;
  final Color color;
  final bool selected;
  final bool _navigation;

  @override
  Widget build(BuildContext context) {
    if (type == LineIconType.language || type == LineIconType.close) {
      return LineIcon(type, size: size, color: color);
    }
    final icon = _glyph(color);
    return ExcludeSemantics(
      child: _navigation && selected
          ? Stack(
              clipBehavior: Clip.none,
              children: [
                Transform.translate(
                  offset: const Offset(0, 2.5),
                  child: ImageFiltered(
                    imageFilter: ui.ImageFilter.blur(sigmaX: 2, sigmaY: 2),
                    child: _glyph(const Color(0xD9EAB308)),
                  ),
                ),
                icon,
              ],
            )
          : icon,
    );
  }

  Widget _glyph(Color color) => CustomPaint(
    size: Size.square(size),
    painter: _MarketplaceIconPainter(type, color, selected, _navigation),
  );
}

class _MarketplaceIconPainter extends CustomPainter {
  const _MarketplaceIconPainter(
    this.type,
    this.color,
    this.selected,
    this.navigation,
  );

  final LineIconType type;
  final Color color;
  final bool selected;
  final bool navigation;

  Paint get _stroke => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  Paint _fill(double opacity) =>
      Paint()..color = color.withValues(alpha: color.a * opacity);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 32, size.height / 32);
    switch (type) {
      case LineIconType.filter:
        _filter(canvas);
      case LineIconType.search:
        _search(canvas);
      case LineIconType.home:
        if (navigation) {
          _home(canvas);
        } else {
          _storefront(canvas);
        }
      case LineIconType.chat:
        if (navigation) {
          _chatBubble(canvas);
        } else {
          _chat(canvas);
        }
      case LineIconType.basket:
        _trolley(canvas);
      case LineIconType.profile:
        _profile(canvas);
      case LineIconType.close:
      case LineIconType.language:
        break;
    }
    canvas.restore();
  }

  void _filter(Canvas canvas) {
    final lines = Path()
      ..moveTo(3.5, 9.5)
      ..lineTo(7, 9.5)
      ..moveTo(15, 9.5)
      ..lineTo(28.5, 9.5)
      ..moveTo(3.5, 22.5)
      ..lineTo(17, 22.5)
      ..moveTo(25, 22.5)
      ..lineTo(28.5, 22.5);
    canvas.drawPath(lines, _stroke);
    for (final center in const [Offset(11, 9.5), Offset(21, 22.5)]) {
      canvas.drawCircle(center, 4, _fill(.14));
      canvas.drawCircle(center, 4, _stroke);
    }
  }

  void _search(Canvas canvas) {
    canvas.drawCircle(const Offset(13.8, 13.8), 9.2, _stroke);
    canvas.drawLine(const Offset(20.5, 20.5), const Offset(28, 28), _stroke);
  }

  void _home(Canvas canvas) {
    final home = Path()
      ..moveTo(5.7, 14.3)
      ..lineTo(14.5, 6)
      ..quadraticBezierTo(16, 4.6, 17.5, 6)
      ..lineTo(26.3, 14.3)
      ..quadraticBezierTo(27, 14.9, 27, 16)
      ..lineTo(27, 27)
      ..lineTo(19.5, 27)
      ..lineTo(19.5, 21.5)
      ..quadraticBezierTo(19.5, 18.9, 17, 18.9)
      ..lineTo(15, 18.9)
      ..quadraticBezierTo(12.5, 18.9, 12.5, 21.5)
      ..lineTo(12.5, 27)
      ..lineTo(5, 27)
      ..lineTo(5, 16)
      ..quadraticBezierTo(5, 14.9, 5.7, 14.3)
      ..close();
    canvas.drawPath(home, _stroke..strokeWidth = selected ? 2.65 : 2.35);
  }

  void _chatBubble(Canvas canvas) {
    final bubble = Path()
      ..moveTo(9, 5)
      ..lineTo(23, 5)
      ..quadraticBezierTo(28, 5, 28, 10)
      ..lineTo(28, 19)
      ..quadraticBezierTo(28, 22.8, 25.2, 23.8)
      ..lineTo(27.8, 28)
      ..lineTo(20.6, 24.5)
      ..lineTo(9, 24.5)
      ..quadraticBezierTo(4, 24.5, 4, 19.5)
      ..lineTo(4, 10)
      ..quadraticBezierTo(4, 5, 9, 5)
      ..close();
    canvas.drawPath(bubble, _stroke..strokeWidth = selected ? 2.65 : 2.35);
    final dot = Paint()..color = color;
    canvas.drawCircle(const Offset(12.8, 14.8), 1.65, dot);
    canvas.drawCircle(const Offset(19.2, 14.8), 1.65, dot);
  }

  void _storefront(Canvas canvas) {
    final body = Path()
      ..moveTo(6, 15.7)
      ..lineTo(6, 26.8)
      ..quadraticBezierTo(6, 28.2, 7.4, 28.2)
      ..lineTo(13, 28.2)
      ..lineTo(13, 21.2)
      ..lineTo(19, 21.2)
      ..lineTo(19, 28.2)
      ..lineTo(24.6, 28.2)
      ..quadraticBezierTo(26, 28.2, 26, 26.8)
      ..lineTo(26, 15.7)
      ..cubicTo(23.8, 16.6, 21.3, 16.2, 20.1, 14.7)
      ..cubicTo(18.6, 17.2, 13.4, 17.2, 11.9, 14.7)
      ..cubicTo(10.7, 16.2, 8.2, 16.6, 6, 15.7)
      ..close();
    canvas.drawPath(body, _fill(selected ? .94 : .10));
    final bodyOutline = Path()
      ..moveTo(6, 15.7)
      ..lineTo(6, 26.8)
      ..quadraticBezierTo(6, 28.2, 7.4, 28.2)
      ..lineTo(13, 28.2)
      ..lineTo(13, 21.2)
      ..lineTo(19, 21.2)
      ..lineTo(19, 28.2)
      ..lineTo(24.6, 28.2)
      ..quadraticBezierTo(26, 28.2, 26, 26.8)
      ..lineTo(26, 15.7);
    canvas.drawPath(bodyOutline, _stroke);
    final awning = Path()
      ..moveTo(8, 5)
      ..lineTo(24, 5)
      ..quadraticBezierTo(24.8, 5, 25.2, 5.9)
      ..lineTo(28, 12.6)
      ..cubicTo(28.8, 16.4, 22.6, 17.5, 20.1, 14.7)
      ..cubicTo(18.6, 17.2, 13.4, 17.2, 11.9, 14.7)
      ..cubicTo(9.4, 17.5, 3.2, 16.4, 4, 12.6)
      ..lineTo(6.8, 5.9)
      ..quadraticBezierTo(7.2, 5, 8, 5)
      ..close();
    canvas.drawPath(awning, _fill(selected ? .20 : .12));
    canvas.drawPath(awning, _stroke);
    final seams = Path()
      ..moveTo(12.7, 5)
      ..lineTo(11.9, 12.6)
      ..quadraticBezierTo(11.8, 13.9, 11.9, 14.7)
      ..moveTo(19.3, 5)
      ..lineTo(20.1, 12.6)
      ..quadraticBezierTo(20.2, 13.9, 20.1, 14.7);
    canvas.drawPath(seams, _stroke);
  }

  void _chat(Canvas canvas) {
    final back = Path()
      ..moveTo(15.5, 4.8)
      ..lineTo(24.8, 4.8)
      ..quadraticBezierTo(29, 4.8, 29, 9)
      ..lineTo(29, 16.9)
      ..quadraticBezierTo(29, 20.8, 25.5, 21)
      ..lineTo(25.5, 24)
      ..lineTo(21.8, 20.8)
      ..lineTo(15.5, 20.8)
      ..quadraticBezierTo(11.3, 20.8, 11.3, 16.6)
      ..lineTo(11.3, 9)
      ..quadraticBezierTo(11.3, 4.8, 15.5, 4.8)
      ..close();
    canvas.drawPath(back, _fill(selected ? .16 : .10));
    // Do not draw the back bubble's hidden edges through the front bubble.
    final backOutline = Path()
      ..moveTo(11.3, 11)
      ..lineTo(11.3, 9)
      ..quadraticBezierTo(11.3, 4.8, 15.5, 4.8)
      ..lineTo(24.8, 4.8)
      ..quadraticBezierTo(29, 4.8, 29, 9)
      ..lineTo(29, 16.9)
      ..quadraticBezierTo(29, 20.8, 25.5, 21)
      ..lineTo(25.5, 24)
      ..lineTo(24, 22.7);
    canvas.drawPath(backOutline, _stroke);
    final front = Path()
      ..moveTo(7.2, 11)
      ..lineTo(19.8, 11)
      ..quadraticBezierTo(24, 11, 24, 15.2)
      ..lineTo(24, 20.4)
      ..quadraticBezierTo(24, 24.6, 19.8, 24.6)
      ..lineTo(11.2, 24.6)
      ..lineTo(6.4, 28.7)
      ..lineTo(6.4, 24.5)
      ..quadraticBezierTo(3, 24.1, 3, 20.4)
      ..lineTo(3, 15.2)
      ..quadraticBezierTo(3, 11, 7.2, 11)
      ..close();
    canvas.drawPath(front, _fill(selected ? .12 : .07));
    canvas.drawPath(front, _stroke);
    for (final x in const [8.5, 13.5, 18.5]) {
      canvas.drawCircle(Offset(x, 17.9), 1.15, Paint()..color = color);
    }
  }

  void _trolley(Canvas canvas) {
    final basket = Path()
      ..moveTo(8.2, 10.2)
      ..lineTo(28.5, 10.2)
      ..lineTo(25.7, 21.5)
      ..lineTo(10.6, 21.5)
      ..close();
    canvas.drawPath(basket, _fill(selected ? .18 : .12));
    canvas.drawPath(basket, _stroke);
    final frame = Path()
      ..moveTo(3.1, 4.6)
      ..lineTo(7, 5.2)
      ..lineTo(10.8, 22.3)
      ..quadraticBezierTo(11.2, 23.8, 12.8, 23.8)
      ..lineTo(25.5, 23.8);
    canvas.drawPath(frame, _stroke);
    final slots = Path()
      ..moveTo(13.8, 13.8)
      ..lineTo(14.3, 17.9)
      ..moveTo(18.5, 13.8)
      ..lineTo(18.5, 17.9)
      ..moveTo(23.2, 13.8)
      ..lineTo(22.6, 17.9);
    canvas.drawPath(slots, _stroke..strokeWidth = 1.8);
    final wheels = Paint()..color = color;
    canvas.drawCircle(const Offset(13, 27.6), 2, wheels);
    canvas.drawCircle(const Offset(24.5, 27.6), 2, wheels);
  }

  void _profile(Canvas canvas) {
    const center = Offset(16, 9.4);
    canvas.drawCircle(center, 5.4, _fill(selected ? 1 : .12));
    canvas.drawCircle(center, 5.4, _stroke);
    final bust = Path()
      ..moveTo(6, 28.5)
      ..quadraticBezierTo(5, 28.5, 5.2, 27.5)
      ..cubicTo(6, 21.7, 10.3, 18.7, 16, 18.7)
      ..cubicTo(21.7, 18.7, 26, 21.7, 26.8, 27.5)
      ..quadraticBezierTo(27, 28.5, 26, 28.5)
      ..close();
    canvas.drawPath(bust, _fill(selected ? 1 : .12));
    canvas.drawPath(bust, _stroke);
  }

  @override
  bool shouldRepaint(_MarketplaceIconPainter oldDelegate) =>
      oldDelegate.type != type ||
      oldDelegate.color != color ||
      oldDelegate.selected != selected ||
      oldDelegate.navigation != navigation;
}
