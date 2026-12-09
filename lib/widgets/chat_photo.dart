import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Photos use compact atlases so the inbox and cart each decode one texture.
class ChatPhoto extends StatefulWidget {
  const ChatPhoto({
    super.key,
    required this.source,
    this.width = 100,
    this.height = 64,
    this.radius = 12,
  });

  final String source;
  final double width;
  final double height;
  final double radius;

  @override
  State<ChatPhoto> createState() => _ChatPhotoState();

  static Rect _sourceRect(String source) {
    final name = source.split('/').last;
    return switch (name) {
      'headlight.jpg' => const Rect.fromLTWH(262, 1, 259, 159),
      'kia_k5.jpg' => const Rect.fromLTWH(523, 1, 259, 150),
      'wheels.jpg' => const Rect.fromLTWH(1, 163, 259, 153),
      'brake_pads.jpg' => const Rect.fromLTWH(262, 163, 259, 154),
      'aziz.jpg' => const Rect.fromLTWH(523, 163, 64, 63),
      'timur.jpg' => const Rect.fromLTWH(594, 163, 65, 64),
      'malika.jpg' => const Rect.fromLTWH(523, 232, 66, 66),
      'autoparts.jpg' => const Rect.fromLTWH(594, 232, 69, 66),
      'cart_brake_pads.jpg' => const Rect.fromLTWH(1, 1, 220, 175),
      'oil_filter.jpg' => const Rect.fromLTWH(223, 1, 220, 172),
      'cart_headlight.jpg' => const Rect.fromLTWH(445, 1, 220, 171),
      _ =>
        source.contains('/cart/')
            ? const Rect.fromLTWH(1, 1, 220, 175)
            : const Rect.fromLTWH(1, 1, 259, 160),
    };
  }
}

class _ChatPhotoState extends State<ChatPhoto> {
  ImageStream? _stream;
  ImageInfo? _info;
  late final _listener = ImageStreamListener(
    (info, synchronousCall) => setState(() => _replaceImage(info)),
    onError: (Object error, StackTrace? stack) {
      if (mounted) setState(() => _replaceImage(null));
    },
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(ChatPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.source != widget.source) _resolve();
  }

  void _resolve() {
    final asset = widget.source.contains('/cart/')
        ? 'assets/images/cart/photos.webp'
        : 'assets/images/chats/photos.webp';
    final stream = AssetImage(asset)
        .resolve(createLocalImageConfiguration(context));
    if (_stream?.key == stream.key) return;
    _detach();
    _replaceImage(null);
    _stream = stream..addListener(_listener);
  }

  void _replaceImage(ImageInfo? info) {
    final previous = _info;
    _info = info;
    // The current frame may still be painting the old image.
    if (previous != null) {
      SchedulerBinding.instance.addPostFrameCallback((_) => previous.dispose());
    }
  }

  void _detach() {
    _stream?.completer?.addEphemeralErrorListener((_, _) {});
    _stream?.removeListener(_listener);
  }

  @override
  void dispose() {
    _detach();
    _replaceImage(null);
    super.dispose();
  }

  Rect get _crop {
    final source = ChatPhoto._sourceRect(widget.source);
    final scale = _info!.scale;
    return Rect.fromLTRB(
      source.left * scale,
      source.top * scale,
      source.right * scale,
      source.bottom * scale,
    );
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: _info == null
            ? const ColoredBox(color: Color(0xFFE0E3EB))
            : CustomPaint(painter: _PhotoPainter(_info!.image, _crop)),
      ),
    ),
  );
}

class _PhotoPainter extends CustomPainter {
  const _PhotoPainter(this.image, this.source);

  final ui.Image image;
  final Rect source;

  @override
  void paint(Canvas canvas, Size size) {
    final fitted = applyBoxFit(BoxFit.cover, source.size, size);
    final crop = Alignment.center.inscribe(fitted.source, source);
    canvas.drawImageRect(
      image,
      crop,
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(_PhotoPainter oldDelegate) =>
      image != oldDelegate.image || source != oldDelegate.source;
}
