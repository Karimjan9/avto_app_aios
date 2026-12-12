import 'package:material_ui/material_ui.dart';

import '../seller/seller_text.dart';

class ChatSellerButton extends StatefulWidget {
  const ChatSellerButton({super.key, required this.onOpen});

  final Future<void> Function() onOpen;

  @override
  State<ChatSellerButton> createState() => _ChatSellerButtonState();
}

class _ChatSellerButtonState extends State<ChatSellerButton> {
  bool _opening = false;

  Future<void> _open() async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      await widget.onOpen();
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    key: const ValueKey('chat-seller-listings'),
    tooltip: SellerText.sellerListings.of(context),
    onPressed: _opening ? null : _open,
    style: IconButton.styleFrom(
      minimumSize: const Size.square(44),
      foregroundColor: const Color(0xFF242B35),
      backgroundColor: const Color(0xCFFFFFFF),
      side: const BorderSide(color: Colors.white),
    ),
    icon: _opening
        ? const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.storefront_outlined, size: 24),
  );
}
