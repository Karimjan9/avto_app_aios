import 'package:flutter/widgets.dart';

enum ProfileIconType {
  car,
  basket,
  heart,
  bookmark,
  bell,
  shield,
  help,
  pencil,
  plus,
  chevron,
  settings,
}

class ProfileIcon extends StatelessWidget {
  const ProfileIcon(
    this.type, {
    super.key,
    this.size = 24,
    this.color = const Color(0xFF121826),
  });

  final ProfileIconType type;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: _ProfileIconPainter(type, color),
    ),
  );
}

class _ProfileIconPainter extends CustomPainter {
  const _ProfileIconPainter(this.type, this.color);

  final ProfileIconType type;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 32, size.height / 32);
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path();

    switch (type) {
      case ProfileIconType.car:
        path
          ..moveTo(5, 12)
          ..lineTo(8.3, 5.9)
          ..quadraticBezierTo(8.9, 4.5, 10.7, 4.5)
          ..lineTo(21.3, 4.5)
          ..quadraticBezierTo(23.1, 4.5, 23.7, 5.9)
          ..lineTo(27, 12)
          ..moveTo(4.5, 16)
          ..quadraticBezierTo(4.5, 12, 8.1, 12)
          ..lineTo(23.9, 12)
          ..quadraticBezierTo(27.5, 12, 27.5, 16)
          ..lineTo(27.5, 26)
          ..quadraticBezierTo(27.5, 27.2, 26.3, 27.2)
          ..lineTo(24.3, 27.2)
          ..quadraticBezierTo(23.2, 27.2, 23.2, 26)
          ..lineTo(23.2, 23)
          ..lineTo(8.8, 23)
          ..lineTo(8.8, 26)
          ..quadraticBezierTo(8.8, 27.2, 7.7, 27.2)
          ..lineTo(5.7, 27.2)
          ..quadraticBezierTo(4.5, 27.2, 4.5, 26)
          ..close()
          ..moveTo(8, 18)
          ..lineTo(10, 18)
          ..moveTo(22, 18)
          ..lineTo(24, 18)
          ..moveTo(4.5, 12)
          ..lineTo(2, 11)
          ..moveTo(27.5, 12)
          ..lineTo(30, 11);
      case ProfileIconType.basket:
        path
          ..moveTo(2.5, 5)
          ..lineTo(6.5, 5)
          ..lineTo(11, 22)
          ..lineTo(26, 22)
          ..lineTo(29.5, 9)
          ..lineTo(7.6, 9);
        canvas.drawCircle(const Offset(12, 27.2), 1.6, pen);
        canvas.drawCircle(const Offset(25, 27.2), 1.6, pen);
      case ProfileIconType.heart:
        path
          ..moveTo(16, 27)
          ..cubicTo(12, 24.1, 3, 17, 3, 10.7)
          ..cubicTo(3, 3.5, 11.3, 1.8, 16, 8)
          ..cubicTo(20.7, 1.8, 29, 3.5, 29, 10.7)
          ..cubicTo(29, 17, 20, 24.1, 16, 27)
          ..close();
      case ProfileIconType.bookmark:
        path
          ..moveTo(8, 4)
          ..lineTo(24, 4)
          ..quadraticBezierTo(25, 4, 25, 5)
          ..lineTo(25, 28)
          ..lineTo(16, 22)
          ..lineTo(7, 28)
          ..lineTo(7, 5)
          ..quadraticBezierTo(7, 4, 8, 4)
          ..close();
      case ProfileIconType.bell:
        path
          ..moveTo(10.7, 25)
          ..lineTo(5.5, 25)
          ..quadraticBezierTo(3.4, 25, 4.7, 23.2)
          ..quadraticBezierTo(7, 20.4, 7, 15)
          ..lineTo(7, 12)
          ..cubicTo(7, 6.7, 10.7, 3.8, 16, 3.8)
          ..cubicTo(21.3, 3.8, 25, 6.7, 25, 12)
          ..lineTo(25, 15)
          ..quadraticBezierTo(25, 20.4, 27.3, 23.2)
          ..quadraticBezierTo(28.6, 25, 26.5, 25)
          ..close()
          ..moveTo(12.5, 28)
          ..quadraticBezierTo(16, 31.3, 19.5, 28)
          ..moveTo(16, 3.8)
          ..lineTo(16, 1.6);
      case ProfileIconType.shield:
        path
          ..moveTo(16, 3)
          ..quadraticBezierTo(22.5, 6, 28, 6.5)
          ..lineTo(27, 17.5)
          ..quadraticBezierTo(25.5, 25, 16, 29)
          ..quadraticBezierTo(6.5, 25, 5, 17.5)
          ..lineTo(4, 6.5)
          ..quadraticBezierTo(9.5, 6, 16, 3)
          ..close()
          ..moveTo(10.5, 15.8)
          ..lineTo(14.3, 19.6)
          ..lineTo(21.5, 12.4);
      case ProfileIconType.help:
        canvas.drawCircle(const Offset(16, 16), 13, pen);
        path
          ..moveTo(11.3, 11.2)
          ..cubicTo(11.7, 5.7, 21.6, 5.7, 21.6, 11.3)
          ..cubicTo(21.6, 15.6, 16, 15.1, 16, 20.1);
        canvas.drawCircle(const Offset(16, 25), 1.1, Paint()..color = color);
      case ProfileIconType.pencil:
        path
          ..moveTo(5, 20.2)
          ..lineTo(20.4, 4.8)
          ..quadraticBezierTo(22, 3.2, 23.6, 4.8)
          ..lineTo(27.2, 8.4)
          ..quadraticBezierTo(28.8, 10, 27.2, 11.6)
          ..lineTo(11.8, 27)
          ..lineTo(3.5, 28.5)
          ..close()
          ..moveTo(18.4, 6.8)
          ..lineTo(25.2, 13.6)
          ..moveTo(5, 20.2)
          ..lineTo(11.8, 27);
      case ProfileIconType.plus:
        path
          ..moveTo(16, 4.5)
          ..lineTo(16, 27.5)
          ..moveTo(4.5, 16)
          ..lineTo(27.5, 16);
      case ProfileIconType.chevron:
        path
          ..moveTo(12, 6)
          ..lineTo(22, 16)
          ..lineTo(12, 26);
      case ProfileIconType.settings:
        path
          ..moveTo(12.5, 3)
          ..lineTo(19.5, 3)
          ..lineTo(20.6, 7)
          ..lineTo(24.3, 9)
          ..lineTo(28.4, 8)
          ..lineTo(31, 13.5)
          ..lineTo(27.9, 16.5)
          ..lineTo(27.2, 20.3)
          ..lineTo(29, 24.1)
          ..lineTo(23.6, 28)
          ..lineTo(20, 25.8)
          ..lineTo(16, 26.2)
          ..lineTo(12.5, 29)
          ..lineTo(6.8, 25.8)
          ..lineTo(7.5, 21.7)
          ..lineTo(5.5, 18.3)
          ..lineTo(1.5, 16.8)
          ..lineTo(2.6, 10.4)
          ..lineTo(6.8, 9.8)
          ..lineTo(10, 7.3)
          ..close();
        canvas.drawCircle(const Offset(16, 16), 5.2, pen);
    }
    canvas.drawPath(path, pen);
  }

  @override
  bool shouldRepaint(_ProfileIconPainter oldDelegate) =>
      type != oldDelegate.type || color != oldDelegate.color;
}
