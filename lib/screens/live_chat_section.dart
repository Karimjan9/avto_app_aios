import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../commerce/chat_controller.dart';
import '../commerce/chat_models.dart';
import '../commerce/chat_text.dart';
import '../marketplace_api.dart';
import '../widgets/chat_message_style.dart';
import '../widgets/chat_photo.dart';
import '../widgets/chat_unread_badge.dart';
import '../widgets/glass_surface.dart';
import 'chat_actions.dart';
import 'live_chat_conversation.dart';

class LiveChatsSection extends StatefulWidget {
  const LiveChatsSection({
    super.key,
    required this.controller,
    required this.ensureAuthenticated,
    required this.onOpenListing,
    this.onOpenSeller,
  });
  final LiveChatController controller;
  final Future<bool> Function() ensureAuthenticated;
  final ValueChanged<Listing> onOpenListing;
  final OpenChatSeller? onOpenSeller;

  @override
  State<LiveChatsSection> createState() => _LiveChatsSectionState();
}

class _LiveChatsSectionState extends State<LiveChatsSection>
    with WidgetsBindingObserver {
  Timer? _timer;
  bool _resumed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _resumed =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.controller.loadInbox();
    });
    if (_resumed) widget.controller.watch(_syncVisible);
    _timer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (!widget.controller.connected || timer.tick % 8 == 0) _syncVisible();
    });
  }

  void _syncVisible() {
    if (mounted && _resumed && (ModalRoute.of(context)?.isCurrent ?? true)) {
      widget.controller.loadInbox();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
    if (_resumed) {
      widget.controller.watch(_syncVisible);
    } else {
      widget.controller.unwatch(_syncVisible);
    }
    if (_resumed && (ModalRoute.of(context)?.isCurrent ?? true)) {
      widget.controller.loadInbox();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.controller.unwatch(_syncVisible);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _login() async {
    if (await widget.ensureAuthenticated() && mounted) {
      await widget.controller.loadInbox();
    }
  }

  Future<void> _open(LiveChatThread thread) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LiveChatConversationPage(
          controller: widget.controller,
          thread: thread,
          ensureAuthenticated: widget.ensureAuthenticated,
          onOpenListing: widget.onOpenListing,
          onOpenSeller: widget.onOpenSeller,
        ),
      ),
    );
    if (mounted) await widget.controller.loadInbox();
  }

  Future<void> _showActions(LiveChatThread thread) async {
    final controller = widget.controller;
    final revision = controller.api.sessionRevision;
    final excluded = controller.isExcluded(thread.id);
    final action = await showLiveChatActions(context, excluded: excluded);
    if (!mounted || controller.api.sessionRevision != revision) return;
    if (action == ChatAction.exclude) {
      await controller.setExcluded(thread.id, !excluded);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final controller = widget.controller;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  ChatText.title.of(context),
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF171A1D),
                  ),
                ),
              ),
              if (controller.isAuthenticated)
                IconButton(
                  onPressed: controller.inboxLoading
                      ? null
                      : () => controller.loadInbox(),
                  tooltip: ChatText.refresh.of(context),
                  icon: const Icon(Icons.refresh_rounded),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: GlassSurface(
              radius: 26,
              child: !controller.isAuthenticated
                  ? _ChatNotice(
                      icon: Icons.chat_bubble_outline_rounded,
                      title: ChatText.loginHint.of(context),
                      button: ChatText.login.of(context),
                      onPressed: _login,
                    )
                  : controller.inboxLoading && controller.threads.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFF545B65),
                      ),
                    )
                  : controller.threads.isEmpty && controller.inboxError != null
                  ? _ChatNotice(
                      icon: Icons.cloud_off_rounded,
                      title: ChatText.error.of(context),
                      button: ChatText.retry.of(context),
                      onPressed: () => controller.loadInbox(),
                    )
                  : RefreshIndicator(
                      color: const Color(0xFF545B65),
                      onRefresh: () => controller.loadInbox(),
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(12),
                        children: [
                          if (controller.inboxError != null)
                            _ChatNotice(
                              icon: Icons.cloud_off_rounded,
                              title: ChatText.error.of(context),
                              button: ChatText.retry.of(context),
                              onPressed: () => controller.loadInbox(),
                            ),
                          if (controller.threads.isEmpty)
                            _ChatNotice(
                              icon: Icons.forum_outlined,
                              title: ChatText.empty.of(context),
                              subtitle: ChatText.emptyHint.of(context),
                            ),
                          for (final thread in controller.threads)
                            _ThreadTile(
                              thread: thread,
                              excluded: controller.isExcluded(thread.id),
                              onTap: () => _open(thread),
                              onLongPress: () => _showActions(thread),
                            ),
                          if (controller.inboxHasMore)
                            TextButton(
                              onPressed: controller.inboxLoadingMore
                                  ? null
                                  : () => controller.loadInbox(more: true),
                              child: Text(
                                controller.inboxLoadingMore
                                    ? '…'
                                    : ChatText.more.of(context),
                              ),
                            ),
                        ],
                      ),
                    ),
            ),
          ),
        ],
      );
    },
  );
}

class _ThreadTile extends StatelessWidget {
  const _ThreadTile({
    required this.thread,
    required this.excluded,
    required this.onTap,
    required this.onLongPress,
  });
  final LiveChatThread thread;
  final bool excluded;
  final VoidCallback onTap, onLongPress;

  @override
  Widget build(BuildContext context) {
    final message = thread.lastMessage;
    final preview = message == null
        ? thread.listing?.title ?? ''
        : message.type == 'photo'
        ? ChatText.photo.of(context)
        : message.type == 'listing'
        ? thread.listing?.title ?? ChatText.listing.of(context)
        : message.text;
    return InkWell(
      key: ValueKey('live-thread-${thread.id}'),
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 4),
        child: Row(
          children: [
            ChatThumbnail(
              width: 58,
              height: 58,
              avatarImage: thread.otherUserAvatarUrl,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: thread.listing?.imageUrl == null
                    ? const ColoredBox(
                        color: Color(0xFFE2E5EA),
                        child: Icon(
                          Icons.storefront_outlined,
                          color: Color(0xFF5C626B),
                        ),
                      )
                    : Image.network(
                        thread.listing!.imageUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                            const Icon(Icons.image_outlined),
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    thread.otherUserName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (thread.listing != null)
                    Text(
                      thread.listing!.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF626973),
                      ),
                    ),
                  const SizedBox(height: 3),
                  Text(
                    preview,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: chatPreviewStyle(
                      const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF626973),
                        fontWeight: FontWeight.w700,
                      ),
                      excluded:
                          excluded && message?.senderId == thread.otherUserId,
                    ),
                  ),
                ],
              ),
            ),
            if (thread.unreadCount > 0)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: ChatUnreadBadge(
                  count: thread.unreadCount,
                  excluded: excluded,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ChatNotice extends StatelessWidget {
  const _ChatNotice({
    required this.icon,
    required this.title,
    this.subtitle,
    this.button,
    this.onPressed,
  });
  final IconData icon;
  final String title;
  final String? subtitle, button;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 38, color: const Color(0xFF626973)),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: 9),
              child: Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF626973), height: 1.5),
              ),
            ),
          if (button != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: TextButton(onPressed: onPressed, child: Text(button!)),
            ),
        ],
      ),
    ),
  );
}
