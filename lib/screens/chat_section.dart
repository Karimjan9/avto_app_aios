import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../chat/chat_controller.dart';
import '../chat/chat_data.dart';
import '../chat/chat_attachment.dart';
import '../commerce/chat_controller.dart';
import '../commerce/chat_models.dart';
import '../commerce/chat_text.dart';
import '../widgets/chat_attachments.dart';
import '../widgets/chat_bubble.dart';
import '../widgets/profile_artwork.dart';
import '../l10n/app_strings.dart';
import '../widgets/chat_message_style.dart';
import '../widgets/chat_phone_button.dart';
import '../widgets/chat_photo.dart';
import '../widgets/chat_seller_button.dart';
import '../widgets/chat_unread_badge.dart';
import '../widgets/glass_surface.dart';
import '../widgets/line_icon.dart';
import 'chat_actions.dart';
import 'preview_seller.dart';

enum _InboxFilter {
  all(AppText.all),
  unread(AppText.unread),
  vehicles(AppText.catalogVehicles),
  parts(AppText.catalogParts);

  const _InboxFilter(this.label);

  final AppText label;

  IconData get icon => switch (this) {
    all => Icons.format_list_bulleted_rounded,
    unread => Icons.mark_email_unread_outlined,
    vehicles => Icons.directions_car_outlined,
    parts => Icons.build_outlined,
  };
}

class ChatsSection extends StatefulWidget {
  const ChatsSection({super.key, required this.controller});

  final ChatInboxController controller;

  @override
  State<ChatsSection> createState() => _ChatsSectionState();
}

class _ChatsSectionState extends State<ChatsSection> {
  final _search = TextEditingController();
  _InboxFilter _filter = _InboxFilter.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _open(ChatThread thread) async {
    final controller = widget.controller;
    await controller.load();
    if (!mounted || !controller.threads.contains(thread)) return;
    FocusScope.of(context).unfocus();
    controller.markRead(thread);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ChatConversationPage(thread: thread, controller: controller),
      ),
    );
  }

  Future<void> _showChatActions(ChatThread thread) async {
    final controller = widget.controller;
    await controller.load();
    if (!mounted || !controller.threads.contains(thread)) return;
    FocusScope.of(context).unfocus();
    final pinned = controller.isPinned(thread);
    final action = await showChatActions(context, thread, controller);
    if (!mounted) return;
    switch (action) {
      case ChatAction.pin:
        await controller.setPinned(thread, !pinned);
      case ChatAction.delete:
        final confirmed = await confirmChatDeletion(context, thread);
        if (mounted && confirmed) await controller.deleteThread(thread);
      case ChatAction.exclude:
        await controller.setExcluded(thread, !controller.isExcluded(thread));
      case null:
        break;
    }
  }

  List<ChatThread> _visibleThreads(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final language = context.appLanguage;
    return widget.controller.threads.where((thread) {
      final matchesFilter = switch (_filter) {
        _InboxFilter.all => true,
        _InboxFilter.unread => widget.controller.unreadFor(thread) > 0,
        _InboxFilter.vehicles =>
          thread.category == ChatListingCategory.vehicles,
        _InboxFilter.parts => thread.category == ChatListingCategory.parts,
      };
      if (!matchesFilter) return false;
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
      final matches = _visibleThreads(context);
      final searching = _search.text.trim().isNotEmpty;
      final pinned = searching
          ? const <ChatThread>[]
          : widget.controller.pinnedThreads.where(matches.contains).toList();
      final threads = searching
          ? matches
          : matches
                .where((thread) => !widget.controller.isPinned(thread))
                .toList();
      final unread = _filter == _InboxFilter.unread
          ? matches.fold(
              0,
              (total, thread) => total + widget.controller.unreadFor(thread),
            )
          : 0;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(left: 6),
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
          const SizedBox(height: 15),
          GlassSurface(
            blurBackdrop: false,
            child: TextField(
              key: const ValueKey('chat-search'),
              controller: _search,
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() {}),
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
          Expanded(
            child: CustomScrollView(
              key: const PageStorageKey('chat-inbox-scroll'),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!searching) ...[
                        _PinnedChats(
                          threads: pinned,
                          controller: widget.controller,
                          onOpen: _open,
                          onActions: _showChatActions,
                        ),
                        const SizedBox(height: 6),
                      ],
                      _filterMenu(unread),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
                if (matches.isEmpty)
                  SliverToBoxAdapter(
                    child: GlassSurface(
                      radius: 18,
                      blurBackdrop: false,
                      child: SizedBox(
                        height: 210,
                        child: _NoChats(searching: searching),
                      ),
                    ),
                  )
                else if (threads.isNotEmpty)
                  DecoratedSliver(
                    decoration: GlassSurface.decoration(radius: 18),
                    sliver: SliverPadding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 2,
                      ),
                      sliver: SliverList.separated(
                        itemCount: threads.length,
                        findItemIndexCallback: (key) {
                          final index = threads.indexWhere(
                            (thread) => key == ValueKey('chat-${thread.id}'),
                          );
                          return index < 0 ? null : index;
                        },
                        separatorBuilder: (_, _) => const Divider(
                          height: 1,
                          thickness: 1,
                          color: Colors.white,
                        ),
                        itemBuilder: (context, index) {
                          final thread = threads[index];
                          return _ChatTile(
                            key: ValueKey('chat-${thread.id}'),
                            thread: thread,
                            controller: widget.controller,
                            onPressed: () => _open(thread),
                            onLongPress: () => _showChatActions(thread),
                          );
                        },
                      ),
                    ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 12)),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      );
    },
  );

  Widget _filterMenu(int unread) => LayoutBuilder(
    builder: (context, bounds) {
      final width = bounds.constrainWidth(304);
      return SizedBox(
        width: width,
        child: PopupMenuButton<_InboxFilter>(
          key: const ValueKey('chat-filter-menu'),
          tooltip: context.tr(AppText.filters),
          position: PopupMenuPosition.under,
          offset: const Offset(0, 6),
          constraints: BoxConstraints.tightFor(width: width),
          color: const Color(0xFFF8F9FC),
          surfaceTintColor: Colors.transparent,
          shadowColor: const Color(0x4D51596E),
          elevation: 8,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Colors.white),
          ),
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          menuPadding: EdgeInsets.zero,
          onSelected: (filter) => setState(() => _filter = filter),
          itemBuilder: (context) => [
            for (final filter in _InboxFilter.values)
              PopupMenuItem(
                value: filter,
                height: 52,
                padding: EdgeInsets.zero,
                child: _InboxFilterRow(
                  filter: filter,
                  selected: filter == _filter,
                ),
              ),
          ],
          child: GlassSurface(
            radius: 16,
            blurBackdrop: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 24,
                    color: Color(0xFF737985),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _filter == _InboxFilter.unread
                          ? '${context.tr(_filter.label)} · $unread'
                          : context.tr(_filter.label),
                      style: const TextStyle(
                        color: Color(0xFF1C2029),
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _InboxFilterRow extends StatelessWidget {
  const _InboxFilterRow({required this.filter, required this.selected});

  final _InboxFilter filter;
  final bool selected;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: selected ? const Color(0xFFE3E6EE) : null,
        border: filter == _InboxFilter.values.last
            ? null
            : const Border(bottom: BorderSide(color: Color(0xFFE0E3EA))),
      ),
      child: Row(
        children: [
          Icon(filter.icon, size: 24, color: const Color(0xFF737985)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              context.tr(filter.label),
              style: TextStyle(
                color: const Color(0xFF1C2029),
                fontSize: 16,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 20,
            child: selected
                ? const Icon(
                    Icons.check_rounded,
                    size: 20,
                    color: Color(0xFF1C2029),
                  )
                : null,
          ),
        ],
      ),
    ),
  );
}

class _PinnedChats extends StatelessWidget {
  const _PinnedChats({
    required this.threads,
    required this.controller,
    required this.onOpen,
    required this.onActions,
  });

  final List<ChatThread> threads;
  final ChatInboxController controller;
  final ValueChanged<ChatThread> onOpen;
  final ValueChanged<ChatThread> onActions;

  Widget _card(ChatThread thread) => _PinnedChatCard(
    key: ValueKey('pinned-chat-${thread.id}'),
    thread: thread,
    controller: controller,
    onPressed: () => onOpen(thread),
    onLongPress: () => onActions(thread),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
        child: Semantics(
          header: true,
          child: Row(
            children: [
              Transform.rotate(
                angle: .55,
                child: const Icon(
                  Icons.push_pin_outlined,
                  color: Color(0xFF4E5561),
                  size: 21,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.tr(AppText.pinnedChats),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF4E5561),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      if (threads.isEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
          child: Text(
            context.tr(AppText.pinChatHint),
            style: const TextStyle(fontSize: 12, color: Color(0xFF626973)),
          ),
        )
      else if (threads.length == 1)
        _card(threads.single)
      else
        LayoutBuilder(
          builder: (context, bounds) {
            final behavior = ScrollConfiguration.of(context);
            final slotWidth = bounds.maxWidth / 2;
            return ScrollConfiguration(
              behavior: behavior.copyWith(
                dragDevices: {...behavior.dragDevices, PointerDeviceKind.mouse},
              ),
              child: SizedBox(
                // Allow two lines each for the seller, listing and last message.
                height: 32 + 7 * MediaQuery.textScalerOf(context).scale(13),
                child: CarouselView(
                  key: PageStorageKey((
                    'pinned-chats',
                    threads.first.id,
                    threads.length,
                  )),
                  itemExtent: slotWidth,
                  shrinkExtent: slotWidth,
                  infinite: true,
                  itemSnapping: true,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  backgroundColor: Colors.transparent,
                  itemClipBehavior: Clip.none,
                  enableSplash: false,
                  children: threads.map(_card).toList(),
                ),
              ),
            );
          },
        ),
    ],
  );
}

class _PinnedChatCard extends StatelessWidget {
  const _PinnedChatCard({
    super.key,
    required this.thread,
    required this.controller,
    required this.onPressed,
    required this.onLongPress,
  });

  final ChatThread thread;
  final ChatInboxController controller;
  final VoidCallback onPressed;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final language = context.appLanguage;
    final unread = controller.unreadFor(thread);
    return GlassSurface(
      radius: 15,
      highlighted: true,
      blurBackdrop: false,
      child: TextButton(
        onPressed: onPressed,
        onLongPress: onLongPress,
        style: TextButton.styleFrom(
          padding: const EdgeInsets.all(10),
          minimumSize: const Size(0, 82),
          alignment: Alignment.topLeft,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          foregroundColor: const Color(0xFF0D1115),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: const BoxDecoration(
                    color: Color(0xFFE8EAF0),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    thread.category == ChatListingCategory.vehicles
                        ? Icons.directions_car_outlined
                        : Icons.settings_outlined,
                    size: 21,
                    color: const Color(0xFF343B45),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        thread.sellerName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        thread.title.inLanguage(language),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.16,
                          color: Color(0xFF626973),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 46),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        controller.timeFor(thread, language),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF777880),
                          fontSize: 10,
                        ),
                      ),
                      if (unread > 0) ...[
                        const SizedBox(height: 4),
                        ChatUnreadBadge(
                          key: ValueKey('pinned-unread-${thread.id}'),
                          count: unread,
                          excluded: controller.isExcluded(thread),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              controller.previewFor(thread, language),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: chatPreviewStyle(
                const TextStyle(
                  fontSize: 12,
                  height: 1.25,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF686970),
                ),
                excluded: controller.isPreviewExcluded(thread),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatTile extends StatelessWidget {
  const _ChatTile({
    super.key,
    required this.thread,
    required this.controller,
    required this.onPressed,
    required this.onLongPress,
  });

  final ChatThread thread;
  final ChatInboxController controller;
  final VoidCallback onPressed;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final language = context.appLanguage;
    final unread = controller.unreadFor(thread);
    return TextButton(
      onPressed: onPressed,
      onLongPress: onLongPress,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 8),
        foregroundColor: const Color(0xFF0D1115),
        alignment: Alignment.centerLeft,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 71),
        child: LayoutBuilder(
          builder: (context, bounds) {
            final photoWidth = (bounds.maxWidth * .282).clamp(76.0, 136.0);
            return Row(
              children: [
                ChatThumbnail(
                  width: photoWidth,
                  height: photoWidth * .625,
                  avatarImage: thread.avatarImage,
                  child: ChatPhoto(source: thread.productImage, radius: 11),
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
                                color: Color(0xFF626973),
                                fontWeight: FontWeight.w800,
                                letterSpacing: -.4,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (controller.isPinned(thread)) ...[
                            Icon(
                              Icons.push_pin_rounded,
                              semanticLabel: context.tr(AppText.pinnedChats),
                              size: 13,
                              color: const Color(0xFF737985),
                            ),
                            const SizedBox(width: 4),
                          ],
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
                              style: chatPreviewStyle(
                                const TextStyle(
                                  fontSize: 12,
                                  height: 1.3,
                                  color: Color(0xFF686970),
                                  fontWeight: FontWeight.w700,
                                ),
                                excluded: controller.isPreviewExcluded(thread),
                              ),
                            ),
                          ),
                          if (unread > 0) ...[
                            const SizedBox(width: 8),
                            ChatUnreadBadge(
                              key: ValueKey('unread-${thread.id}'),
                              count: unread,
                              excluded: controller.isExcluded(thread),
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
  bool _picking = false;

  Future<void> _attach(String type) async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      ChatAttachment? file;
      if (type == 'photo') {
        final image = await ImagePicker().pickImage(
          source: ImageSource.gallery,
        );
        if (image == null) return;
        if (await image.length() > ChatAttachment.maxBytes) {
          throw ChatFileProblem.size;
        }
        final bytes = await image.readAsBytes();
        final ext = LiveChatController.validatePhoto(bytes);
        file = ChatAttachment.local('photo', 'photo.$ext', bytes);
      } else {
        file = await pickChatFile(type);
      }
      if (!mounted || file == null) return;
      final send = await confirmChatFile(context, file);
      if (!mounted || !send) return;
      widget.controller.send(
        widget.thread,
        type == 'photo' ? ChatText.photo.of(context) : file.name,
        attachment: file,
      );
      _scrollToBottom();
    } on ChatPhotoException catch (error) {
      if (mounted) {
        showChatFileError(
          context,
          error.tooLarge ? ChatFileProblem.size : ChatFileProblem.format,
        );
      }
    } catch (error) {
      if (mounted) showChatFileError(context, error);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  final _scroll = ScrollController();

  Future<void> _openSeller() async {
    final listing = await Navigator.of(context).push<ChatThread>(
      MaterialPageRoute(
        builder: (_) => PreviewSellerPage(current: widget.thread),
      ),
    );
    if (!mounted || listing == null) return;
    final controller = widget.controller;
    final thread = await controller.listingThread(listing);
    if (!mounted) return;
    controller.markRead(thread);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ChatConversationPage(thread: thread, controller: controller),
      ),
    );
  }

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
    _scrollToBottom();
  }

  void _scrollToBottom() {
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
                        ChatAvatar(source: thread.avatarImage, size: 42),
                        const SizedBox(width: 6),
                        ChatPhoneButton(phone: thread.sellerPhone),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            thread.sellerName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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
                        blurBackdrop: false,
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
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      thread.priceLabel(language),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: Color(0xFF6B707B),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              ChatSellerButton(onOpen: _openSeller),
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
                        final excluded = widget.controller.isExcluded(thread);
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
                            final dimmed = excluded && !message.outgoing;
                            final attachment = message.attachment;
                            return ChatBubble(
                              key: ValueKey('chat-message-${message.id}'),
                              outgoing: message.outgoing,
                              sender: thread.sellerName,
                              avatar: message.outgoing
                                  ? const ProfileAvatar(size: 30)
                                  : null,
                              avatarUrl: message.outgoing
                                  ? null
                                  : thread.avatarImage,
                              excluded: excluded,
                              seen: message.readByPeer,
                              time: message.time,
                              child: attachment == null
                                  ? Text(
                                      message.textFor(language),
                                      style: TextStyle(
                                        fontSize: 15,
                                        height: 1.4,
                                        color: dimmed
                                            ? excludedMessageColor
                                            : const Color(0xFF202A3C),
                                      ),
                                    )
                                  : attachment.type == 'photo'
                                  ? ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Image.memory(
                                        attachment.bytes!,
                                        height: 180,
                                        fit: BoxFit.cover,
                                      ),
                                    )
                                  : ChatFileTile(file: attachment),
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
                      blurBackdrop: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(4, 4, 5, 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            ChatAttachmentButton(
                              enabled: !_picking,
                              onSelected: _attach,
                            ),
                            Expanded(
                              child: TextField(
                                key: const ValueKey('message-input'),
                                controller: _message,
                                minLines: 1,
                                maxLines: 4,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                textInputAction: TextInputAction.newline,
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
                            ValueListenableBuilder<TextEditingValue>(
                              valueListenable: _message,
                              builder: (context, value, _) => IconButton.filled(
                                key: const ValueKey('send-message'),
                                tooltip: context.tr(AppText.sendMessage),
                                onPressed: value.text.trim().isEmpty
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
