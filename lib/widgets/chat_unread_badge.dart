import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';

class ChatUnreadBadge extends StatelessWidget {
  const ChatUnreadBadge({
    super.key,
    required this.count,
    this.excluded = false,
  });

  final int count;
  final bool excluded;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${context.tr(AppText.unread)} · $count',
    excludeSemantics: true,
    child: Container(
      constraints: const BoxConstraints(minWidth: 21, minHeight: 21),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: excluded ? const Color(0xFF70747B) : const Color(0xFFB91C1C),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          '$count',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ),
  );
}
