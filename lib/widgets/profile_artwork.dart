import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The profile's two photos share one asset; controls and labels remain native.
class ProfileArtwork extends StatelessWidget {
  const ProfileArtwork({
    super.key,
    required this.source,
    required this.width,
    required this.height,
    this.fit = BoxFit.cover,
    this.placeholder = const Color(0xFF1C58F4),
  });

  final Rect source;
  final double width;
  final double height;
  final BoxFit fit;
  final Color placeholder;

  static Future<ui.Image>? _reference;

  static Future<ui.Image> _loadReference() => _reference ??= () async {
    final bytes = await rootBundle.load('assets/images/profile/reference.png');
    final codec = await ui.instantiateImageCodec(bytes.buffer.asUint8List());
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: width,
      height: height,
      child: FutureBuilder<ui.Image>(
        future: _loadReference(),
        builder: (context, snapshot) => snapshot.hasData
            ? CustomPaint(painter: _ArtworkPainter(snapshot.data!, source, fit))
            : ColoredBox(color: placeholder),
      ),
    ),
  );
}

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.all(size * .038),
    decoration: const BoxDecoration(
      color: Color(0xFFFFFFFF),
      shape: BoxShape.circle,
    ),
    child: ClipOval(
      child: ProfileArtwork(
        source: const Rect.fromLTWH(155, 338, 164, 164),
        width: size,
        height: size,
        placeholder: const Color(0xFFCAD6DF),
      ),
    ),
  );
}

class ProfileCarArtwork extends StatelessWidget {
  const ProfileCarArtwork({super.key, this.width = 120, this.height = 110});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: (bounds) => const LinearGradient(
      colors: [Color(0x00FFFFFF), Color(0xFFFFFFFF)],
      stops: [0, .34],
    ).createShader(bounds),
    child: ProfileArtwork(
      source: const Rect.fromLTWH(710, 316, 191, 218),
      width: width,
      height: height,
    ),
  );
}

class _ArtworkPainter extends CustomPainter {
  const _ArtworkPainter(this.image, this.source, this.fit);

  final ui.Image image;
  final Rect source;
  final BoxFit fit;

  @override
  void paint(Canvas canvas, Size size) {
    final fitted = applyBoxFit(fit, source.size, size);
    final crop = Alignment.center.inscribe(fitted.source, source);
    final destination = Alignment.center.inscribe(
      fitted.destination,
      Offset.zero & size,
    );
    canvas.drawImageRect(
      image,
      crop,
      destination,
      Paint()..filterQuality = FilterQuality.high,
    );
  }

  @override
  bool shouldRepaint(_ArtworkPainter oldDelegate) =>
      image != oldDelegate.image ||
      source != oldDelegate.source ||
      fit != oldDelegate.fit;
}
