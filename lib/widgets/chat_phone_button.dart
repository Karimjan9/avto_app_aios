import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../seller/seller_phone.dart';
import '../seller/seller_text.dart';

class ChatPhoneButton extends StatelessWidget {
  const ChatPhoneButton({super.key, required this.phone});

  final String? phone;

  Future<void> _dial(BuildContext context, String number) async {
    try {
      final opened = await launchUrl(
        Uri(scheme: 'tel', path: number),
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_self',
      );
      if (opened) return;
    } on PlatformException {
      // Some platforms throw instead of returning false without a handler.
    } on MissingPluginException {
      // The preview may not have a phone app.
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${SellerText.dialerUnavailable.of(context)}\n$number'),
        action: SnackBarAction(
          label: SellerText.copyPhone.of(context),
          onPressed: () => Clipboard.setData(ClipboardData(text: number)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final number = sellerPhoneNumber(phone);
    return IconButton(
      key: const ValueKey('chat-call-seller'),
      tooltip: (number == null ? SellerText.noPhone : SellerText.call).of(
        context,
      ),
      onPressed: number == null ? null : () => _dial(context, number),
      style: IconButton.styleFrom(
        foregroundColor: const Color(0xFF16744E),
        disabledForegroundColor: const Color(0xFF858C98),
        backgroundColor: const Color(0xFFE0F2E9),
        disabledBackgroundColor: const Color(0xFFE8EBF1),
      ),
      icon: Icon(
        number == null ? Icons.phone_disabled_outlined : Icons.phone_outlined,
        size: 22,
      ),
    );
  }
}
