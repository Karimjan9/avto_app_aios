import 'package:material_ui/material_ui.dart';

import '../chat/chat_data.dart';
import '../chat/preview_catalog.dart';
import '../l10n/app_strings.dart';
import '../seller/seller_text.dart';
import '../widgets/chat_photo.dart';
import '../widgets/glass_surface.dart';

class PreviewSellerPage extends StatelessWidget {
  const PreviewSellerPage({super.key, required this.current});

  final ChatThread current;

  @override
  Widget build(BuildContext context) {
    final items = otherPreviewListings(current);
    return Scaffold(
      backgroundColor: const Color(0xFFEEF0F6),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF3F4F8),
        titleSpacing: 0,
        title: Row(
          children: [
            ChatAvatar(source: current.avatarImage, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                current.sellerName,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  SellerText.otherListings.of(context),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                if (items.isEmpty) Text(SellerText.noOtherListings.of(context)),
                for (final item in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: GlassSurface(
                      radius: 20,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            ChatPhoto(
                              source: item.productImage,
                              width: 102,
                              height: 82,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    context.tr(item.title),
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(item.priceLabel(context.appLanguage)),
                                  const SizedBox(height: 6),
                                  TextButton.icon(
                                    onPressed: () =>
                                        Navigator.pop(context, item),
                                    style: TextButton.styleFrom(
                                      foregroundColor: const Color(0xFF242B35),
                                      backgroundColor: const Color(0xCFFFFFFF),
                                    ),
                                    icon: const Icon(
                                      Icons.chat_bubble_outline_rounded,
                                      size: 18,
                                    ),
                                    label: Text(
                                      context.tr(AppText.writeSeller),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
