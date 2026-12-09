import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../chat/chat_controller.dart';
import '../chat/chat_data.dart';
import '../l10n/app_strings.dart';
import '../widgets/chat_photo.dart';
import '../widgets/chat_unread_badge.dart';

enum ChatAction {
  pin(Icons.push_pin_outlined, Color(0xFFAD650A), Color(0xFFFCEDDA)),
  delete(Icons.delete_outline_rounded, Color(0xFFA50814), Color(0xFFFBE2E5)),
  details(Icons.info_outline_rounded, Color(0xFF174EAE), Color(0xFFDFEAFF));

  const ChatAction(this.icon, this.iconColor, this.iconBackground);

  final IconData icon;
  final Color iconColor;
  final Color iconBackground;

  AppText label({required bool pinned}) => switch (this) {
    pin => pinned ? AppText.unpinChat : AppText.pinChat,
    delete => AppText.deleteChat,
    details => AppText.chatDetails,
  };
}

Future<ChatAction?> showChatActions(
  BuildContext context,
  ChatThread thread,
  ChatInboxController controller,
) {
  final pinned = controller.isPinned(thread);
  return showModalBottomSheet<ChatAction>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: double.infinity),
    backgroundColor: Colors.transparent,
    barrierColor: Colors.transparent,
    builder: (context) => SizedBox.expand(
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            excludeFromSemantics: true,
            onTap: () => Navigator.pop(context),
            child: ClipRect(
              child: BackdropFilter(
                filter: _inboxBlur,
                child: const ColoredBox(color: Color(0x3B7E8AA6)),
              ),
            ),
          ),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: LayoutBuilder(
                  builder: (context, bounds) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: IgnorePointer(
                          child: Align(
                            alignment: const Alignment(0, -.25),
                            child: SingleChildScrollView(
                              child: _SelectedChat(thread, controller),
                            ),
                          ),
                        ),
                      ),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: bounds.maxHeight,
                        ),
                        child: _ChatActionsMenu(pinned: pinned),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

final _inboxBlur = ImageFilter.blur(sigmaX: 4, sigmaY: 4);

class _ChatActionsMenu extends StatelessWidget {
  const _ChatActionsMenu({required this.pinned});

  final bool pinned;

  @override
  Widget build(BuildContext context) => Material(
    key: const ValueKey('chat-actions'),
    color: const Color(0xFFF8F9FC),
    borderRadius: BorderRadius.circular(26),
    elevation: 10,
    shadowColor: const Color(0x52727E95),
    clipBehavior: Clip.antiAlias,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFB1B8C8),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 6),
          for (final action in ChatAction.values) ...[
            if (action != ChatAction.pin)
              const Divider(height: 1, color: Color(0xFFDFE3EC)),
            ListTile(
              minTileHeight: 60,
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              leading: CircleAvatar(
                radius: 20,
                backgroundColor: action.iconBackground,
                foregroundColor: action.iconColor,
                child: Icon(
                  action == ChatAction.pin && pinned
                      ? Icons.push_pin_rounded
                      : action.icon,
                  size: 23,
                ),
              ),
              title: Text(
                context.tr(action.label(pinned: pinned)),
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: switch (action) {
                    ChatAction.pin => const Color(0xFF1D2026),
                    ChatAction.delete => action.iconColor,
                    ChatAction.details => const Color(0xFF14274C),
                  },
                ),
              ),
              onTap: () => Navigator.pop(context, action),
            ),
          ],
        ],
      ),
    ),
  );
}

class _SelectedChat extends StatelessWidget {
  const _SelectedChat(this.thread, this.controller);

  final ChatThread thread;
  final ChatInboxController controller;

  @override
  Widget build(BuildContext context) {
    final language = context.appLanguage;
    final unread = controller.unreadFor(thread);
    return Material(
      key: const ValueKey('chat-action-preview'),
      color: const Color(0xFFF9FAFD),
      borderRadius: BorderRadius.circular(18),
      elevation: 7,
      shadowColor: const Color(0x557686A5),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            ChatPhoto(
              source: thread.avatarImage,
              width: 35,
              height: 35,
              radius: 20,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    thread.sellerName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    context.tr(thread.title),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF555F71),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    controller.previewFor(thread, language),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF555F71),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ChatPhoto(
              source: thread.productImage,
              width: 68,
              height: 48,
              radius: 9,
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  controller.timeFor(thread, language),
                  style: const TextStyle(fontSize: 10),
                ),
                if (unread > 0) ...[
                  const SizedBox(height: 4),
                  ChatUnreadBadge(count: unread),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<bool> confirmChatDeletion(
  BuildContext context,
  ChatThread thread,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFFF8F9FC),
        title: Text(context.tr(AppText.deleteChatTitle)),
        content: Text(
          '${thread.sellerName} · ${context.tr(thread.title)}\n\n${context.tr(AppText.deleteChatHint)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.tr(AppText.cancelChatAction)),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: ChatAction.delete.iconColor,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.tr(AppText.deleteChat)),
          ),
        ],
      ),
    ) ??
    false;

Future<bool> showChatDetails(
  BuildContext context,
  ChatThread thread,
  ChatInboxController controller,
) async =>
    await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: const Color(0xFFF8F9FC),
      builder: (context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.tr(AppText.chatDetails),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  ChatPhoto(source: thread.productImage, width: 88, height: 64),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr(thread.title),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(thread.sellerName),
                        Text(thread.priceLabel(context.appLanguage)),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 24, color: Color(0xFFDFE3EC)),
              ListTile(
                dense: true,
                minTileHeight: 38,
                contentPadding: EdgeInsets.zero,
                title: Text(context.tr(AppText.messages)),
                trailing: Text('${controller.messagesFor(thread).length}'),
              ),
              ListTile(
                dense: true,
                minTileHeight: 38,
                contentPadding: EdgeInsets.zero,
                title: Text(context.tr(AppText.unread)),
                trailing: Text('${controller.unreadFor(thread)}'),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () => Navigator.pop(context, true),
                icon: const Icon(Icons.chat_bubble_outline_rounded),
                label: Text(context.tr(AppText.openChat)),
              ),
            ],
          ),
        ),
      ),
    ) ??
    false;
