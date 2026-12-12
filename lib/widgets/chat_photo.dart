import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// A listing and its seller are separate so missing photos never expose the
/// small portrait baked into a preview listing.
class ChatThumbnail extends StatelessWidget {
  const ChatThumbnail({
    super.key,
    required this.width,
    required this.height,
    required this.child,
    this.avatarImage,
  });

  final double width, height;
  final Widget child;
  final String? avatarImage;

  @override
  Widget build(BuildContext context) {
    // The reference thumbnail has a 68px circle on a 160px high image.
    final diameter = height * (68 / 160) * 1.25;
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          child,
          Positioned(
            right: -diameter * .14,
            bottom: -diameter * .09,
            child: ChatAvatar(
              source: avatarImage,
              size: diameter,
              outlined: true,
            ),
          ),
        ],
      ),
    );
  }
}

class ChatAvatar extends StatelessWidget {
  const ChatAvatar({
    super.key,
    this.source,
    required this.size,
    this.outlined = false,
  });

  final String? source;
  final double size;
  final bool outlined;

  static const defaultAsset = 'assets/images/chats/anonymous.jpg';

  static Widget _anonymous() => Image.asset(defaultAsset, fit: BoxFit.cover);

  Widget _photo() {
    final path = source?.trim() ?? '';
    if (ChatPhoto._avatars.containsKey(path)) {
      return ChatPhoto(
        source: path,
        width: size,
        height: size,
        radius: 0,
        placeholder: _anonymous(),
      );
    }
    final uri = Uri.tryParse(path);
    if (uri == null ||
        !['https', 'http'].contains(uri.scheme) ||
        uri.host.isEmpty) {
      return _anonymous();
    }
    return Image.network(
      path,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => _anonymous(),
    );
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(outlined ? size * .055 : 0),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xFFFFFFFF),
      ),
      child: ClipOval(child: _photo()),
    ),
  );
}

/// Photos use compact atlases so the inbox and cart each decode one texture.
class ChatPhoto extends StatefulWidget {
  const ChatPhoto({
    super.key,
    required this.source,
    this.width = 100,
    this.height = 64,
    this.radius = 12,
    this.placeholder = const ColoredBox(color: Color(0xFFE0E3EB)),
  });

  final String source;
  final double width;
  final double height;
  final double radius;
  final Widget placeholder;

  @override
  State<ChatPhoto> createState() => _ChatPhotoState();

  static const _avatars = {
    'assets/images/chats/aziz.jpg': Rect.fromLTWH(523, 163, 64, 63),
    'assets/images/chats/timur.jpg': Rect.fromLTWH(594, 163, 65, 64),
    'assets/images/chats/malika.jpg': Rect.fromLTWH(523, 232, 66, 66),
    'assets/images/chats/autoparts.jpg': Rect.fromLTWH(594, 232, 69, 66),
  };

  static Rect _sourceRect(String source) {
    final avatar = _avatars[source];
    if (avatar != null) return avatar;
    final name = source.split('/').last;
    return switch (name) {
      'headlight.jpg' => const Rect.fromLTWH(262, 1, 259, 159),
      'kia_k5.jpg' => const Rect.fromLTWH(523, 1, 259, 150),
      'wheels.jpg' => const Rect.fromLTWH(1, 163, 259, 153),
      'brake_pads.jpg' => const Rect.fromLTWH(262, 163, 259, 154),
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
            ? widget.placeholder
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
