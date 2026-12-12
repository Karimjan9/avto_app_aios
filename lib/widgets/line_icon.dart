import 'package:material_ui/material_ui.dart';

enum LineIconType {
  filter,
  search,
  home,
  chat,
  basket,
  profile,
  close,
  language,
}

class LineIcon extends StatelessWidget {
  const LineIcon(
    this.type, {
    super.key,
    this.size = 24,
    this.color = const Color(0xFF15191C),
  });

  final LineIconType type;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: _LineIconPainter(type, color),
    ),
  );
}

class _LineIconPainter extends CustomPainter {
  const _LineIconPainter(this.type, this.color);

  final LineIconType type;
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
      case LineIconType.language:
        canvas.drawCircle(const Offset(16, 16), 12, pen);
        canvas.drawOval(const Rect.fromLTWH(10, 4, 12, 24), pen);
        path
          ..moveTo(4, 16)
          ..lineTo(28, 16)
          ..moveTo(6.5, 9)
          ..quadraticBezierTo(16, 12, 25.5, 9)
          ..moveTo(6.5, 23)
          ..quadraticBezierTo(16, 20, 25.5, 23);
      case LineIconType.filter:
        pen.strokeWidth = 2.2;
        path
          ..moveTo(4, 8.5)
          ..lineTo(28, 8.5)
          ..moveTo(8, 16)
          ..lineTo(24, 16)
          ..moveTo(12.5, 23.5)
          ..lineTo(19.5, 23.5);
      case LineIconType.search:
        canvas.drawCircle(const Offset(13.8, 13.5), 9.2, pen);
        path
          ..moveTo(20.5, 20.2)
          ..lineTo(28, 27.7);
      case LineIconType.home:
        path
          ..moveTo(4, 13.4)
          ..lineTo(15, 4.2)
          ..quadraticBezierTo(16, 3.3, 17, 4.2)
          ..lineTo(28, 13.4)
          ..lineTo(28, 27)
          ..quadraticBezierTo(28, 29, 26, 29)
          ..lineTo(6, 29)
          ..quadraticBezierTo(4, 29, 4, 27)
          ..close()
          ..moveTo(12, 29)
          ..lineTo(12, 20)
          ..quadraticBezierTo(12, 18.6, 13.5, 18.6)
          ..lineTo(18.5, 18.6)
          ..quadraticBezierTo(20, 18.6, 20, 20)
          ..lineTo(20, 29)
          ..moveTo(23, 8.9)
          ..lineTo(23, 4.8);
      case LineIconType.chat:
        path
          ..moveTo(10, 5)
          ..lineTo(23, 5)
          ..quadraticBezierTo(28, 5, 28, 10)
          ..lineTo(28, 19)
          ..quadraticBezierTo(28, 24, 23, 24)
          ..lineTo(14, 24)
          ..lineTo(7, 29)
          ..lineTo(7, 23.5)
          ..quadraticBezierTo(4, 23, 4, 19)
          ..lineTo(4, 10)
          ..quadraticBezierTo(4, 5, 10, 5)
          ..close();
      case LineIconType.basket:
        path
          ..moveTo(3, 12)
          ..lineTo(29, 12)
          ..lineTo(25.5, 27)
          ..quadraticBezierTo(25, 29, 23, 29)
          ..lineTo(9, 29)
          ..quadraticBezierTo(7, 29, 6.5, 27)
          ..close()
          ..moveTo(8.5, 12)
          ..lineTo(13, 3)
          ..moveTo(23.5, 12)
          ..lineTo(19, 3)
          ..moveTo(11, 20)
          ..lineTo(13, 20)
          ..moveTo(19, 20)
          ..lineTo(21, 20);
      case LineIconType.profile:
        canvas.drawCircle(const Offset(16, 8.4), 5.4, pen);
        path
          ..moveTo(5.2, 28)
          ..quadraticBezierTo(5.2, 17, 16, 17)
          ..quadraticBezierTo(26.8, 17, 26.8, 28)
          ..close();
      case LineIconType.close:
        path
          ..moveTo(8, 8)
          ..lineTo(24, 24)
          ..moveTo(24, 8)
          ..lineTo(8, 24);
    }
    canvas.drawPath(path, pen);
  }

  @override
  bool shouldRepaint(_LineIconPainter oldDelegate) =>
      oldDelegate.type != type || oldDelegate.color != color;
}
