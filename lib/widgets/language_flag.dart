import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../l10n/app_language.dart';

class LanguageFlag extends StatelessWidget {
  const LanguageFlag(this.language, {super.key, this.width = 54});

  final AppLanguage language;
  final double width;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: width,
      height: width * 2 / 3,
      child: Center(
        child: AspectRatio(
          aspectRatio: language == AppLanguage.russian ? 1.5 : 2,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(7),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x140E2451),
                  blurRadius: 8,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: CustomPaint(painter: _FlagPainter(language)),
            ),
          ),
        ),
      ),
    ),
  );
}

class _FlagPainter extends CustomPainter {
  const _FlagPainter(this.language);

  final AppLanguage language;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final pen = Paint();
    void band(double top, double bottom, Color color) {
      canvas.drawRect(
        Rect.fromLTRB(0, top * h, w, bottom * h),
        pen..color = color,
      );
    }

    switch (language) {
      case AppLanguage.russian:
        band(0, 1 / 3, const Color(0xFFFFFFFF));
        band(1 / 3, 2 / 3, const Color(0xFF1951B8));
        band(2 / 3, 1, const Color(0xFFE43B42));
      case AppLanguage.uzbek:
        const blue = Color(0xFF20B4D4);
        band(0, 1 / 3, blue);
        band(1 / 3, 2 / 3, const Color(0xFFFFFFFF));
        band(2 / 3, 1, const Color(0xFF23AC69));
        band(.322, .348, const Color(0xFFE4424F));
        band(.654, .68, const Color(0xFFE4424F));
        canvas.drawCircle(
          Offset(w * .12, h / 6),
          h * .116,
          pen..color = const Color(0xFFFFFFFF),
        );
        canvas.drawCircle(
          Offset(w * .143, h * .15),
          h * .097,
          pen..color = blue,
        );
        for (var row = 0; row < 3; row++) {
          for (var column = 0; column < row + 3; column++) {
            final center = Offset(
              w * (.28 + column * .042 - row * .042),
              h * (.078 + row * .085),
            );
            final star = Path();
            for (var point = 0; point < 10; point++) {
              final angle = -math.pi / 2 + point * math.pi / 5;
              final radius = h * (point.isEven ? .027 : .012);
              final x = center.dx + math.cos(angle) * radius;
              final y = center.dy + math.sin(angle) * radius;
              if (point == 0) {
                star.moveTo(x, y);
              } else {
                star.lineTo(x, y);
              }
            }
            canvas.drawPath(
              star..close(),
              pen..color = const Color(0xFFFFFFFF),
            );
          }
        }
      case AppLanguage.english:
        band(0, 1, const Color(0xFF173B7E));
        pen
          ..color = const Color(0xFFFFFFFF)
          ..strokeWidth = h * .23;
        canvas.drawLine(Offset.zero, Offset(w, h), pen);
        canvas.drawLine(Offset(w, 0), Offset(0, h), pen);
        pen
          ..color = const Color(0xFFE84250)
          ..strokeWidth = h * .085;
        canvas.drawLine(Offset.zero, Offset(w, h), pen);
        canvas.drawLine(Offset(w, 0), Offset(0, h), pen);
        canvas.drawRect(
          Rect.fromLTWH(w * .4, 0, w * .2, h),
          pen..color = const Color(0xFFFFFFFF),
        );
        band(.34, .66, const Color(0xFFFFFFFF));
        canvas.drawRect(
          Rect.fromLTWH(w * .445, 0, w * .11, h),
          pen..color = const Color(0xFFE84250),
        );
        band(.41, .59, const Color(0xFFE84250));
    }
  }

  @override
  bool shouldRepaint(_FlagPainter oldDelegate) =>
      oldDelegate.language != language;
}
