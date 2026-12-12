import 'package:material_ui/material_ui.dart';

import '../commerce/chat_text.dart';
import 'chat_message_style.dart';
import 'chat_photo.dart';

class ChatBubble extends StatelessWidget {
  const ChatBubble({
    super.key,
    required this.outgoing,
    required this.sender,
    required this.child,
    this.avatar,
    this.avatarUrl,
    this.excluded = false,
    this.time,
    this.seen,
  });

  final bool outgoing, excluded;
  final String sender;
  final Widget child;
  final String? time, avatarUrl;
  final Widget? avatar;
  // A pending or failed message has no delivery check.
  final bool? seen;

  @override
  Widget build(BuildContext context) {
    final dimmed = excluded && !outgoing;
    final portrait =
        avatar ??
        (avatarUrl?.trim().isNotEmpty == true
            ? ChatAvatar(source: avatarUrl, size: 30, outlined: true)
            : null);
    const muted = Color(0xFF68758B);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: outgoing
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!outgoing && portrait != null) ...[
            portrait,
            const SizedBox(width: 7),
          ],
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width.clamp(0, 540) * .76,
              ),
              padding: const EdgeInsets.fromLTRB(13, 9, 12, 7),
              decoration: BoxDecoration(
                color: outgoing
                    ? const Color(0xFFDEE8FF)
                    : dimmed
                    ? excludedBubbleColor
                    : Colors.white.withValues(alpha: .9),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(19),
                  topRight: const Radius.circular(19),
                  bottomLeft: Radius.circular(outgoing ? 19 : 5),
                  bottomRight: Radius.circular(outgoing ? 5 : 19),
                ),
                border: Border.all(color: Colors.white.withValues(alpha: .85)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        outgoing ? ChatText.you.of(context) : sender,
                        key: const ValueKey('message-author'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: outgoing
                              ? const Color(0xFF3E60A1)
                              : dimmed
                              ? excludedMessageColor
                              : const Color(0xFF187A70),
                        ),
                      ),
                      const SizedBox(height: 3),
                      child,
                    ],
                  ),
                  if (time != null || (outgoing && seen != null)) ...[
                    const SizedBox(height: 3),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (time != null)
                          Text(
                            time!,
                            style: const TextStyle(fontSize: 11, color: muted),
                          ),
                        if (outgoing && seen != null) ...[
                          const SizedBox(width: 4),
                          Icon(
                            seen! ? Icons.done_all_rounded : Icons.done_rounded,
                            color: seen! ? const Color(0xFF2474C8) : muted,
                            size: 17,
                            semanticLabel:
                                (seen! ? ChatText.seen : ChatText.sent).of(
                                  context,
                                ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (outgoing && portrait != null) ...[
            const SizedBox(width: 7),
            portrait,
          ],
        ],
      ),
    );
  }
}
