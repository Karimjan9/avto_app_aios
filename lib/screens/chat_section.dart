import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../chat/chat_controller.dart';
import '../chat/chat_data.dart';
import '../l10n/app_strings.dart';
import '../widgets/chat_photo.dart';
import '../widgets/glass_surface.dart';
import '../widgets/line_icon.dart';

class ChatsSection extends StatefulWidget {
  const ChatsSection({super.key, required this.controller});

  final ChatInboxController controller;

  @override
  State<ChatsSection> createState() => _ChatsSectionState();
}

class _ChatsSectionState extends State<ChatsSection> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  ChatFilter _filter = ChatFilter.all;
  bool _onlyUnread = false;

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _open(ChatThread thread) {
    FocusScope.of(context).unfocus();
    widget.controller.markRead(thread);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ChatConversationPage(thread: thread, controller: widget.controller),
      ),
    );
  }

  List<ChatThread> _visibleThreads(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final language = context.appLanguage;
    return widget.controller.threads.where((thread) {
      if (_onlyUnread && widget.controller.unreadFor(thread) == 0) return false;
      if (_filter == ChatFilter.purchases && thread.side != ChatSide.purchase) {
        return false;
      }
      if (_filter == ChatFilter.sales && thread.side != ChatSide.sale) {
        return false;
      }
      if (query.isEmpty) return true;
      final searchable = [
        thread.title.inLanguage(language),
        thread.sellerName,
        ...widget.controller
            .messagesFor(thread)
            .map((m) => m.textFor(language)),
      ].join(' ').toLowerCase();
      return searchable.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final threads = _visibleThreads(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(left: 6, right: 2),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr(AppText.chats),
                    style: const TextStyle(
                      color: Color(0xFF080B0D),
                      fontSize: 36,
                      height: 1.15,
                      letterSpacing: -1.2,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                GlassSurface(
                  highlighted: true,
                  child: IconButton(
                    tooltip: context.tr(AppText.search),
                    onPressed: _searchFocus.requestFocus,
                    style: IconButton.styleFrom(
                      minimumSize: const Size.square(44),
                      padding: const EdgeInsets.all(11),
                    ),
                    icon: const LineIcon(
                      LineIconType.search,
                      size: 24,
                      color: Color(0xFF5F6269),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 15),
          GlassSurface(
            child: TextField(
              key: const ValueKey('chat-search'),
              controller: _search,
              focusNode: _searchFocus,
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _searchFocus.unfocus(),
              style: const TextStyle(fontSize: 14, color: Color(0xFF292D35)),
              decoration: InputDecoration(
                hintText: context.tr(AppText.chatSearchHint),
                hintStyle: const TextStyle(color: Color(0xFF85868E)),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                prefixIcon: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: LineIcon(
                    LineIconType.search,
                    size: 20,
                    color: Color(0xFF777A82),
                  ),
                ),
                prefixIconConstraints: const BoxConstraints(minWidth: 48),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: context.tr(AppText.closeSearch),
                        onPressed: () => setState(_search.clear),
                        icon: const Icon(Icons.close_rounded, size: 18),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          _filters(context),
          const SizedBox(height: 12),
          Expanded(
            child: LayoutBuilder(
              builder: (context, bounds) => GlassSurface(
                radius: 18,
                child: threads.isEmpty
                    ? _NoChats(searching: _search.text.trim().isNotEmpty)
                    : ListView(
                        key: const PageStorageKey('chat-inbox-scroll'),
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 2,
                        ),
                        children: [
                          for (
                            var index = 0;
                            index < threads.length;
                            index++
                          ) ...[
                            if (index != 0)
                              const Divider(
                                height: 1,
                                thickness: 1,
                                color: Colors.white,
                              ),
                            _ChatTile(
                              key: ValueKey('chat-${threads[index].id}'),
                              thread: threads[index],
                              controller: widget.controller,
                              minHeight: ((bounds.maxHeight - 8) / 5).clamp(
                                87.0,
                                116.0,
                              ),
                              onPressed: () => _open(threads[index]),
                            ),
                          ],
                        ],
                      ),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
      );
    },
  );

  Widget _filters(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final option in ChatFilter.values) ...[
          if (option != ChatFilter.values.first) const SizedBox(width: 7),
          _FilterPill(
            key: ValueKey('chat-filter-${option.name}'),
            label: context.tr(option.label),
            selected: _filter == option,
            onPressed: () => setState(() => _filter = option),
          ),
        ],
        const SizedBox(width: 12),
        _FilterPill(
          key: const ValueKey('chat-unread'),
          label:
              '${context.tr(AppText.unread)} · ${widget.controller.totalUnread}',
          selected: _onlyUnread,
          onPressed: () => setState(() => _onlyUnread = !_onlyUnread),
        ),
      ],
    ),
  );
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: GlassSurface(
      highlighted: selected,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          minimumSize: const Size(50, 38),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          foregroundColor: selected
              ? const Color(0xFF0C1014)
              : const Color(0xFF62646B),
          shape: const StadiumBorder(),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    ),
  );
}

class _ChatTile extends StatelessWidget {
  const _ChatTile({
    super.key,
    required this.thread,
    required this.controller,
    required this.minHeight,
    required this.onPressed,
  });

  final ChatThread thread;
  final ChatInboxController controller;
  final double minHeight;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final language = context.appLanguage;
    final unread = controller.unreadFor(thread);
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 8),
        foregroundColor: const Color(0xFF0D1115),
        alignment: Alignment.centerLeft,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight - 16),
        child: LayoutBuilder(
          builder: (context, bounds) {
            final photoWidth = (bounds.maxWidth * .282).clamp(76.0, 136.0);
            return Row(
              children: [
                ChatPhoto(
                  source: thread.productImage,
                  width: photoWidth,
                  height: photoWidth * .625,
                  radius: 11,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              thread.title.inLanguage(language),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                height: 1.2,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -.4,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            controller.timeFor(thread, language),
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF777880),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        thread.priceLabel(language),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.15,
                          color: Color(0xFF686970),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        thread.sellerName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              controller.previewFor(thread, language),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                height: 1.3,
                                color: Color(0xFF686970),
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ),
                          if (unread > 0) ...[
                            const SizedBox(width: 8),
                            Container(
                              key: ValueKey('unread-${thread.id}'),
                              constraints: const BoxConstraints(
                                minWidth: 20,
                                minHeight: 20,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 2,
                              ),
                              alignment: Alignment.center,
                              decoration: const BoxDecoration(
                                color: Color(0xFF3F4146),
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                '$unread',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _NoChats extends StatelessWidget {
  const _NoChats({required this.searching});
  final bool searching;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LineIcon(
            searching ? LineIconType.search : LineIconType.chat,
            size: 40,
            color: const Color(0xFF8C929D),
          ),
          const SizedBox(height: 16),
          Text(
            context.tr(AppText.noChats),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            context.tr(AppText.noChatsHint),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: Color(0xFF777D88)),
          ),
        ],
      ),
    ),
  );
}

class ChatConversationPage extends StatefulWidget {
  const ChatConversationPage({
    super.key,
    required this.thread,
    required this.controller,
  });
  final ChatThread thread;
  final ChatInboxController controller;

  @override
  State<ChatConversationPage> createState() => _ChatConversationPageState();
}

class _ChatConversationPageState extends State<ChatConversationPage> {
  final _message = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _message.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send() {
    if (!widget.controller.send(widget.thread, _message.text)) return;
    HapticFeedback.lightImpact();
    _message.clear();
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final thread = widget.thread;
    final language = context.appLanguage;
    return Scaffold(
      backgroundColor: const Color(0xFFEEF0F6),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF5F6FA), Color(0xFFE9ECF4)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 16, 12),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: context.tr(AppText.back),
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 22,
                          ),
                        ),
                        ChatPhoto(
                          source: thread.avatarImage,
                          width: 42,
                          height: 42,
                          radius: 21,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            thread.sellerName,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (MediaQuery.viewInsetsOf(context).bottom == 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: GlassSurface(
                        radius: 20,
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Row(
                            children: [
                              ChatPhoto(
                                source: thread.productImage,
                                width: 78,
                                height: 52,
                                radius: 11,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      thread.title.inLanguage(language),
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      thread.priceLabel(language),
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: Color(0xFF6B707B),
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
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListenableBuilder(
                      listenable: widget.controller,
                      builder: (context, _) {
                        final messages = widget.controller.messagesFor(thread);
                        if (messages.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.all(24),
                            child: Center(
                              child: Text(
                                context.tr(AppText.cartStartConversation),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 14,
                                  height: 1.5,
                                  color: Color(0xFF6B707B),
                                ),
                              ),
                            ),
                          );
                        }
                        return ListView.builder(
                          controller: _scroll,
                          reverse: true,
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 14,
                          ),
                          itemCount: messages.length,
                          itemBuilder: (context, index) {
                            final message =
                                messages[messages.length - 1 - index];
                            return Align(
                              alignment: message.outgoing
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: Container(
                                constraints: BoxConstraints(
                                  maxWidth:
                                      MediaQuery.sizeOf(context).width
                                          .clamp(0, 540) *
                                      .76,
                                ),
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  11,
                                  12,
                                  8,
                                ),
                                decoration: BoxDecoration(
                                  color: message.outgoing
                                      ? const Color(0xFFDEE8FF)
                                      : Colors.white.withValues(alpha: .86),
                                  borderRadius: BorderRadius.only(
                                    topLeft: const Radius.circular(19),
                                    topRight: const Radius.circular(19),
                                    bottomLeft: Radius.circular(
                                      message.outgoing ? 19 : 5,
                                    ),
                                    bottomRight: Radius.circular(
                                      message.outgoing ? 5 : 19,
                                    ),
                                  ),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: .85),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      message.textFor(language),
                                      style: const TextStyle(
                                        fontSize: 15,
                                        height: 1.4,
                                        color: Color(0xFF202A3C),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      message.time,
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: Color(0xFF7A8497),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                    child: GlassSurface(
                      highlighted: true,
                      radius: 28,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 4, 5, 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: TextField(
                                key: const ValueKey('message-input'),
                                controller: _message,
                                minLines: 1,
                                maxLines: 4,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                textInputAction: TextInputAction.newline,
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  hintText: context.tr(AppText.chatMessageHint),
                                  hintStyle: const TextStyle(
                                    fontSize: 14,
                                    color: Color(0xFF888E9A),
                                  ),
                                  border: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            IconButton.filled(
                              key: const ValueKey('send-message'),
                              tooltip: context.tr(AppText.sendMessage),
                              onPressed: _message.text.trim().isEmpty
                                  ? null
                                  : _send,
                              style: IconButton.styleFrom(
                                backgroundColor: const Color(0xFF343C4D),
                                foregroundColor: Colors.white,
                                disabledBackgroundColor: const Color(
                                  0xFFE3E6EE,
                                ),
                                disabledForegroundColor: const Color(
                                  0xFFA4ACBA,
                                ),
                                minimumSize: const Size.square(44),
                              ),
                              icon: const Icon(
                                Icons.arrow_upward_rounded,
                                size: 22,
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
      ),
    );
  }
}
