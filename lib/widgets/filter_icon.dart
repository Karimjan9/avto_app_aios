import 'package:material_ui/material_ui.dart';

enum FilterIconType {
  allParts,
  engine,
  body,
  tyres,
  suspension,
  electrics,
  passenger,
  truck,
  location,
  chevronDown,
  chevronRight,
  check,
}

class FilterIcon extends StatelessWidget {
  const FilterIcon(
    this.type, {
    super.key,
    this.size = 32,
    this.color = const Color(0xFF252933),
  });

  final FilterIconType type;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: _FilterIconPainter(type, color),
    ),
  );
}

class _FilterIconPainter extends CustomPainter {
  const _FilterIconPainter(this.type, this.color);

  final FilterIconType type;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 32, size.height / 32);
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path();

    switch (type) {
      case FilterIconType.allParts:
        path
          ..moveTo(3, 11)
          ..lineTo(16, 4.7)
          ..lineTo(29, 11)
          ..lineTo(16, 17.3)
          ..close()
          ..moveTo(3, 16)
          ..lineTo(16, 22.3)
          ..lineTo(29, 16)
          ..moveTo(3, 21)
          ..lineTo(16, 27.3)
          ..lineTo(29, 21);
      case FilterIconType.engine:
        path
          ..moveTo(8, 10)
          ..lineTo(11, 10)
          ..lineTo(11, 7)
          ..lineTo(20, 7)
          ..lineTo(20, 10)
          ..lineTo(23, 10)
          ..lineTo(26, 14)
          ..lineTo(26, 21)
          ..lineTo(23, 21)
          ..lineTo(23, 26)
          ..lineTo(13, 26)
          ..lineTo(9, 22)
          ..lineTo(5, 22)
          ..lineTo(5, 13)
          ..lineTo(8, 13)
          ..close()
          ..moveTo(13, 4)
          ..lineTo(18, 4)
          ..moveTo(15.5, 4)
          ..lineTo(15.5, 7)
          ..moveTo(2, 12)
          ..lineTo(2, 22)
          ..moveTo(2, 17)
          ..lineTo(5, 17)
          ..moveTo(29, 13)
          ..lineTo(29, 22)
          ..moveTo(26, 17.5)
          ..lineTo(29, 17.5);
      case FilterIconType.body:
      case FilterIconType.passenger:
        path
          ..moveTo(6, 13)
          ..lineTo(8.8, 6.9)
          ..quadraticBezierTo(9.3, 5.5, 11, 5.5)
          ..lineTo(21, 5.5)
          ..quadraticBezierTo(22.7, 5.5, 23.2, 6.9)
          ..lineTo(26, 13)
          ..moveTo(6, 13)
          ..quadraticBezierTo(16, 15, 26, 13)
          ..quadraticBezierTo(29, 15, 29, 18)
          ..lineTo(29, 26)
          ..lineTo(25, 26)
          ..lineTo(25, 23.5)
          ..lineTo(7, 23.5)
          ..lineTo(7, 26)
          ..lineTo(3, 26)
          ..lineTo(3, 18)
          ..quadraticBezierTo(3, 15, 6, 13)
          ..moveTo(5.8, 13.5)
          ..lineTo(2.4, 12.5)
          ..moveTo(26.2, 13.5)
          ..lineTo(29.6, 12.5)
          ..moveTo(6.2, 17.6)
          ..lineTo(10.8, 18.5)
          ..moveTo(25.8, 17.6)
          ..lineTo(21.2, 18.5)
          ..moveTo(12, 23.5)
          ..lineTo(13, 21)
          ..lineTo(19, 21)
          ..lineTo(20, 23.5);
      case FilterIconType.tyres:
        canvas.drawCircle(const Offset(16, 16), 12.5, pen);
        canvas.drawCircle(const Offset(16, 16), 8.2, pen);
        canvas.drawCircle(const Offset(16, 16), 2.5, pen);
        path
          ..moveTo(16, 7.8)
          ..lineTo(16, 13.5)
          ..moveTo(23.8, 13.5)
          ..lineTo(18.4, 15.2)
          ..moveTo(20.8, 22.6)
          ..lineTo(17.5, 18)
          ..moveTo(11.2, 22.6)
          ..lineTo(14.5, 18)
          ..moveTo(8.2, 13.5)
          ..lineTo(13.6, 15.2)
          ..moveTo(10, 5)
          ..lineTo(11, 7)
          ..moveTo(22, 5)
          ..lineTo(21, 7)
          ..moveTo(28, 16)
          ..lineTo(26, 16)
          ..moveTo(22, 27)
          ..lineTo(21, 25)
          ..moveTo(10, 27)
          ..lineTo(11, 25)
          ..moveTo(4, 16)
          ..lineTo(6, 16);
      case FilterIconType.suspension:
        canvas.save();
        canvas.translate(16, 16);
        canvas.rotate(0.55);
        canvas.drawCircle(const Offset(0, -11.7), 2.6, pen);
        canvas.drawCircle(const Offset(0, 11.7), 2.6, pen);
        path
          ..moveTo(-1.5, -9)
          ..lineTo(-1.5, -5)
          ..moveTo(1.5, -9)
          ..lineTo(1.5, -5)
          ..moveTo(-1.5, 5)
          ..lineTo(-1.5, 9)
          ..moveTo(1.5, 5)
          ..lineTo(1.5, 9)
          ..moveTo(-4, -6)
          ..lineTo(4, -6)
          ..moveTo(-4, 6)
          ..lineTo(4, 6)
          ..moveTo(-3.4, -5.5)
          ..cubicTo(-8, -3.7, 8, -2.4, 3.4, -0.7)
          ..cubicTo(-8, 1, 8, 2.4, 3.4, 4.3)
          ..lineTo(-3.4, 5.8);
        canvas.drawPath(path, pen);
        canvas.restore();
        return;
      case FilterIconType.electrics:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(3.5, 9, 25, 19),
            const Radius.circular(1.8),
          ),
          pen,
        );
        path
          ..moveTo(7, 9)
          ..lineTo(7, 5)
          ..lineTo(11, 5)
          ..lineTo(11, 9)
          ..moveTo(21, 9)
          ..lineTo(21, 5)
          ..lineTo(25, 5)
          ..lineTo(25, 9)
          ..moveTo(8, 18)
          ..lineTo(12, 18)
          ..moveTo(20, 18)
          ..lineTo(24, 18)
          ..moveTo(22, 16)
          ..lineTo(22, 20);
      case FilterIconType.truck:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(12.2, 6, 18.2, 17.2),
            const Radius.circular(1),
          ),
          pen,
        );
        path
          ..moveTo(12.2, 11)
          ..lineTo(6.4, 11)
          ..lineTo(1.6, 17)
          ..lineTo(1.6, 25)
          ..lineTo(4.2, 25)
          ..moveTo(10.2, 25)
          ..lineTo(20.2, 25)
          ..moveTo(26.2, 25)
          ..lineTo(30.4, 25)
          ..lineTo(30.4, 23.2)
          ..moveTo(3, 17)
          ..lineTo(9.2, 17)
          ..lineTo(9.2, 13.4)
          ..lineTo(6.7, 13.4);
        canvas.drawCircle(const Offset(7.2, 25), 3, pen);
        canvas.drawCircle(const Offset(23.2, 25), 3, pen);
      case FilterIconType.location:
        path
          ..moveTo(25, 13)
          ..cubicTo(25, 21, 16, 28, 16, 28)
          ..cubicTo(16, 28, 7, 21, 7, 13)
          ..cubicTo(7, 8, 11, 4, 16, 4)
          ..cubicTo(21, 4, 25, 8, 25, 13)
          ..close();
        canvas.drawCircle(const Offset(16, 13), 3.5, pen);
      case FilterIconType.chevronDown:
        path
          ..moveTo(8, 12)
          ..lineTo(16, 20)
          ..lineTo(24, 12);
      case FilterIconType.chevronRight:
        path
          ..moveTo(12, 7)
          ..lineTo(21, 16)
          ..lineTo(12, 25);
      case FilterIconType.check:
        path
          ..moveTo(7, 16)
          ..lineTo(13, 22)
          ..lineTo(25, 10);
    }

    canvas.drawPath(path, pen);
  }

  @override
  bool shouldRepaint(covariant _FilterIconPainter oldDelegate) =>
      oldDelegate.type != type || oldDelegate.color != color;
}
