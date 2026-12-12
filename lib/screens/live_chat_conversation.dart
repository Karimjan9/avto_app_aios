import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../chat/chat_attachment.dart';
import '../commerce/chat_controller.dart';
import '../widgets/chat_attachments.dart';
import '../widgets/chat_bubble.dart';
import '../commerce/chat_models.dart';
import '../commerce/chat_text.dart';
import '../marketplace_api.dart';
import '../widgets/chat_message_style.dart';
import '../widgets/chat_phone_button.dart';
import '../widgets/chat_seller_button.dart';
import '../widgets/glass_surface.dart';

typedef OpenChatSeller = Future<void> Function(
  BuildContext context,
  Listing listing,
);

class LiveChatConversationPage extends StatefulWidget {
  const LiveChatConversationPage({
    super.key,
    required this.controller,
    required this.thread,
    required this.ensureAuthenticated,
    required this.onOpenListing,
    this.onOpenSeller,
    this.pickImage,
    this.pickFile,
  });
  final LiveChatController controller;
  final LiveChatThread thread;
  final Future<bool> Function() ensureAuthenticated;
  final ValueChanged<Listing> onOpenListing;
  final OpenChatSeller? onOpenSeller;

  /// Optional picker injection for widget verification.
  final Future<XFile?> Function()? pickImage;
  final Future<ChatAttachment?> Function(String type)? pickFile;

  @override
  State<LiveChatConversationPage> createState() =>
      _LiveChatConversationPageState();
}

class _LiveChatConversationPageState extends State<LiveChatConversationPage>
    with WidgetsBindingObserver {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _preferences = SharedPreferencesAsync();
  Timer? _timer;
  bool _resumed = true, _picking = false, _readPending = false;
  late final int? _ownerId;
  late Future<String?> _phone;
  static const _lostPhotoKey = 'avto.chat.pending-photo-thread.v1';

  LiveChatController get _controller => widget.controller;
  int get _id => widget.thread.id;
  String get _photoOwner =>
      '${_controller.api.baseUri}|${_controller.userId}:$_id';

  @override
  void initState() {
    super.initState();
    _ownerId = _controller.userId;
    _phone = _controller.sellerPhone(_controller.currentThread(widget.thread));
    WidgetsBinding.instance.addObserver(this);
    _resumed =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    _scroll.addListener(_scheduleRead);
    _controller.addListener(_scheduleRead);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _load();
      _recoverPhoto();
    });
    if (_resumed) _controller.watch(_syncVisible);
    _timer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (!_controller.connected || timer.tick % 8 == 0) _syncVisible();
    });
  }

  void _syncVisible() {
    if (mounted && _resumed && (ModalRoute.of(context)?.isCurrent ?? true)) {
      _load();
    }
  }

  Future<void> _load() async {
    if (_controller.userId != _ownerId) return;
    await _controller.loadMessages(_id);
    _scheduleRead();
  }

  void _refresh() {
    setState(() {
      _phone = _controller.sellerPhone(
        _controller.currentThread(widget.thread),
      );
    });
    _load();
  }

  void _scheduleRead() {
    if (!mounted || _readPending || !_resumed || !_controller.isAuthenticated) {
      return;
    }
    _readPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _readPending = false;
      if (!mounted ||
          !_resumed ||
          !(ModalRoute.of(context)?.isCurrent ?? true)) {
        return;
      }
      final state = _controller.conversation(_id);
      final messages = state.messages;
      if (_scroll.hasClients &&
          _scroll.offset <= 32 &&
          messages.isNotEmpty &&
          state.pending.isEmpty) {
        _controller.markRead(_id, messages.last.id);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
    if (_resumed) {
      _controller.watch(_syncVisible);
    } else {
      _controller.unwatch(_syncVisible);
    }
    if (_resumed && (ModalRoute.of(context)?.isCurrent ?? true)) _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.unwatch(_syncVisible);
    _controller.removeListener(_scheduleRead);
    _scroll.removeListener(_scheduleRead);
    _scroll.dispose();
    _input.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _send() {
    if (!_controller.isAuthenticated || _controller.userId != _ownerId) {
      return;
    }
    final text = _input.text.trim();
    if (text.isEmpty || text.runes.length > 4000) return;
    _input.clear();
    _controller.sendText(_id, text);
    _scrollToBottom();
  }

  void _scrollToBottom() {
    if (_scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
  }

  void _photoError(Object error) {
    if (!mounted) return;
    final text = error is ChatPhotoException
        ? (error.tooLarge ? ChatText.photoSize : ChatText.photoFormat)
        : ChatText.photoError;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text.of(context))));
  }

  Future<void> _recoverPhoto() async {
    if (defaultTargetPlatform != TargetPlatform.android ||
        widget.pickImage != null ||
        !_controller.isAuthenticated) {
      return;
    }
    try {
      // Recovery is bound to both account and conversation, never a different seller.
      final owner = _photoOwner;
      if (await _preferences.getString(_lostPhotoKey) != owner) return;
      final revision = _controller.api.sessionRevision;
      final lost = await ImagePicker().retrieveLostData();
      await _preferences.remove(_lostPhotoKey);
      if (!mounted || revision != _controller.api.sessionRevision) return;
      if (lost.files?.isNotEmpty ?? false) {
        await _previewPhoto(lost.files!.first);
      } else if (lost.exception != null) {
        _photoError(lost.exception!);
      }
    } catch (error) {
      _photoError(error);
    }
  }

  Future<void> _pickPhoto() async {
    if (_picking || !_controller.isAuthenticated) return;
    setState(() => _picking = true);
    final revision = _controller.api.sessionRevision;
    try {
      await _preferences.setString(_lostPhotoKey, _photoOwner);
      final file =
          await (widget.pickImage?.call() ??
              ImagePicker().pickImage(source: ImageSource.gallery));
      await _preferences.remove(_lostPhotoKey);
      if (mounted &&
          revision == _controller.api.sessionRevision &&
          file != null) {
        await _previewPhoto(file);
      }
    } catch (error) {
      _photoError(error);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _previewPhoto(XFile file) async {
    final revision = _controller.api.sessionRevision;
    if (await file.length() > ChatAttachment.maxBytes) {
      throw const ChatPhotoException(true);
    }
    final bytes = await file.readAsBytes();
    final ext = LiveChatController.validatePhoto(bytes);
    await _confirmAttachment(
      ChatAttachment.local('photo', 'photo.$ext', bytes),
      revision,
    );
  }

  Future<void> _attach(String type) async {
    if (_picking ||
        !_controller.isAuthenticated ||
        _controller.userId != _ownerId) {
      return;
    }
    if (type == 'photo') return _pickPhoto();
    if (type == 'listing') {
      _scrollToBottom();
      return _controller.shareListing(_id);
    }
    setState(() => _picking = true);
    final revision = _controller.api.sessionRevision;
    try {
      final file = await (widget.pickFile ?? pickChatFile)(type);
      if (file != null) await _confirmAttachment(file, revision);
    } catch (error) {
      if (mounted) showChatFileError(context, error);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _confirmAttachment(ChatAttachment file, int revision) async {
    if (!mounted || revision != _controller.api.sessionRevision) return;
    final send = await confirmChatFile(context, file);
    if (!send ||
        !mounted ||
        revision != _controller.api.sessionRevision ||
        _controller.userId != _ownerId) {
      return;
    }
    _scrollToBottom();
    await _controller.sendAttachment(_id, file);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final state = _controller.conversation(_id);
      final authorized =
          _controller.isAuthenticated && _controller.userId == _ownerId;
      final thread = _controller.currentThread(widget.thread);
      return Scaffold(
        backgroundColor: const Color(0xFFEDEFF5),
        appBar: AppBar(
          backgroundColor: const Color(0xFFF3F4F8),
          surfaceTintColor: Colors.transparent,
          titleSpacing: 0,
          title: Row(
            children: [
              if (authorized) ...[
                FutureBuilder<String?>(
                  future: _phone,
                  builder: (context, snapshot) => ChatPhoneButton(
                    phone: snapshot.connectionState == ConnectionState.done
                        ? snapshot.data
                        : null,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  authorized
                      ? thread.otherUserName
                      : ChatText.title.of(context),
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
          actions: [
            IconButton(
              onPressed: state.loading || state.refreshing ? null : _refresh,
              tooltip: ChatText.refresh.of(context),
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: !authorized
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          ChatText.loginHint.of(context),
                          textAlign: TextAlign.center,
                        ),
                        TextButton(
                          onPressed: () async {
                            if (await widget.ensureAuthenticated() && mounted) {
                              _load();
                            }
                          },
                          child: Text(ChatText.login.of(context)),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    if (thread.listing != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                        child: LiveChatListingCard(
                          listing: thread.listing!,
                          onTap: () => widget.onOpenListing(thread.listing!),
                          onOpenSeller: widget.onOpenSeller == null
                              ? null
                              : () => widget.onOpenSeller!(
                                  context,
                                  thread.listing!,
                                ),
                        ),
                      ),
                    if (state.error != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                ChatText.error.of(context),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF6E5353),
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: _load,
                              child: Text(ChatText.retry.of(context)),
                            ),
                          ],
                        ),
                      ),
                    Expanded(
                      child: state.loading && state.messages.isEmpty
                          ? const Center(
                              child: CircularProgressIndicator(
                                color: Color(0xFF545B65),
                              ),
                            )
                          : state.messages.isEmpty && state.pending.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  ChatText.emptyMessages.of(context),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Color(0xFF6D7480),
                                  ),
                                ),
                              ),
                            )
                          : ListView(
                              controller: _scroll,
                              reverse: true,
                              key: const ValueKey('live-message-list'),
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              padding: const EdgeInsets.fromLTRB(
                                14,
                                10,
                                14,
                                16,
                              ),
                              children: [
                                for (final pending in state.pending.reversed)
                                  _PendingBubble(
                                    key: ValueKey(
                                      'pending-${pending.requestId}',
                                    ),
                                    pending: pending,
                                    avatarUrl: _controller.api.userAvatarUrl,
                                    listing: thread.listing,
                                    onRetry: () =>
                                        _controller.retry(_id, pending),
                                    onDiscard: () =>
                                        _controller.discard(_id, pending),
                                  ),
                                for (final message in state.messages.reversed)
                                  _MessageBubble(
                                    key: ValueKey('live-message-${message.id}'),
                                    message: message,
                                    thread: thread,
                                    seen:
                                        message.id <=
                                            thread.otherLastReadMessageId ||
                                        message.id <= state.peerReadThrough,
                                    outgoing:
                                        message.senderId == _controller.userId,
                                    excluded: _controller.isExcluded(_id),
                                    controller: _controller,
                                    onOpenListing: widget.onOpenListing,
                                    listing: message.listing ?? thread.listing,
                                  ),
                                if (state.hasEarlier)
                                  TextButton(
                                    onPressed: state.loadingEarlier
                                        ? null
                                        : () => _controller.loadMessages(
                                            _id,
                                            earlier: true,
                                          ),
                                    child: Text(
                                      state.loadingEarlier
                                          ? '…'
                                          : ChatText.earlier.of(context),
                                    ),
                                  ),
                              ],
                            ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
                      child: GlassSurface(
                        radius: 25,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 4,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              ChatAttachmentButton(
                                enabled: !_picking,
                                shareListing: thread.listing != null,
                                onSelected: _attach,
                              ),
                              Expanded(
                                child: TextField(
                                  key: const ValueKey('live-chat-input'),
                                  controller: _input,
                                  minLines: 1,
                                  maxLines: 4,
                                  maxLength: 4000,
                                  cursorColor: const Color(0xFF424A55),
                                  textCapitalization:
                                      TextCapitalization.sentences,
                                  decoration: InputDecoration(
                                    hintText: ChatText.message.of(context),
                                    counterText: '',
                                    border: InputBorder.none,
                                    contentPadding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    hintStyle: const TextStyle(
                                      fontSize: 14,
                                      color: Color(0xFF858B95),
                                    ),
                                  ),
                                ),
                              ),
                              ValueListenableBuilder(
                                valueListenable: _input,
                                builder: (context, value, _) => IconButton(
                                  key: const ValueKey('live-chat-send'),
                                  tooltip: ChatText.send.of(context),
                                  onPressed:
                                      value.text.trim().isEmpty ||
                                          value.text.runes.length > 4000
                                      ? null
                                      : _send,
                                  icon: const Icon(Icons.arrow_upward_rounded),
                                  style: IconButton.styleFrom(
                                    backgroundColor: const Color(0xFF424A55),
                                    foregroundColor: Colors.white,
                                    disabledBackgroundColor: const Color(
                                      0xFFE1E4E9,
                                    ),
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
      );
    },
  );
}

class LiveChatListingCard extends StatelessWidget {
  const LiveChatListingCard({
    super.key,
    required this.listing,
    this.onTap,
    this.onOpenSeller,
  });
  final Listing listing;
  final VoidCallback? onTap;
  final Future<void> Function()? onOpenSeller;

  @override
  Widget build(BuildContext context) => GlassSurface(
    radius: 18,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 58,
                height: 48,
                child: listing.imageUrl == null
                    ? const ColoredBox(
                        color: Color(0xFFE0E4EA),
                        child: Icon(
                          Icons.inventory_2_outlined,
                          color: Color(0xFF6D7480),
                        ),
                      )
                    : Image.network(
                        listing.imageUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                            const Icon(Icons.image_outlined),
                      ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    listing.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    listing.formattedPrice,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            if (onOpenSeller != null) ...[
              const SizedBox(width: 6),
              ChatSellerButton(onOpen: onOpenSeller!),
            ] else if (onTap != null)
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFF6D7480),
                size: 20,
              ),
          ],
        ),
      ),
    ),
  );
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    super.key,
    required this.message,
    required this.thread,
    required this.outgoing,
    required this.excluded,
    required this.seen,
    required this.controller,
    required this.onOpenListing,
    this.listing,
  });
  final LiveChatMessage message;
  final LiveChatThread thread;
  final bool outgoing;
  final bool excluded;
  final bool seen;
  final LiveChatController controller;
  final Listing? listing;
  final ValueChanged<Listing> onOpenListing;

  @override
  Widget build(BuildContext context) {
    final time = message.createdAt?.toLocal();
    final dimmed = excluded && !outgoing;
    final file = message.attachment;
    return ChatBubble(
      outgoing: outgoing,
      excluded: excluded,
      sender: thread.otherUserName,
      avatarUrl: outgoing
          ? controller.api.userAvatarUrl
          : thread.otherUserAvatarUrl,
      seen: seen,
      time: time == null
          ? null
          : '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (message.type == 'listing' && listing != null)
            LiveChatListingCard(
              listing: listing!,
              onTap: () => onOpenListing(listing!),
            )
          else if (message.type == 'photo' && message.photoPath != null)
            _PrivatePhoto(controller: controller, message: message)
          else if (file != null)
            ChatFileTile(
              file: file,
              loadBytes: () => controller.downloadAttachment(file),
            )
          else if (message.type == 'listing')
            Text(ChatText.listing.of(context)),
          if (file == null && message.text.isNotEmpty)
            SelectableText(
              message.text,
              style: TextStyle(
                fontSize: 15,
                height: 1.35,
                color: dimmed ? excludedMessageColor : const Color(0xFF202A3C),
              ),
            ),
        ],
      ),
    );
  }
}

class _PendingBubble extends StatelessWidget {
  const _PendingBubble({
    super.key,
    required this.pending,
    required this.avatarUrl,
    this.listing,
    required this.onRetry,
    required this.onDiscard,
  });
  final PendingChatMessage pending;
  final String? avatarUrl;
  final Listing? listing;
  final VoidCallback onRetry, onDiscard;

  @override
  Widget build(BuildContext context) => ChatBubble(
    outgoing: true,
    sender: ChatText.you.of(context),
    avatarUrl: avatarUrl,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (pending.type == 'photo' && pending.bytes != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.memory(
              pending.bytes!,
              height: 130,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const Icon(Icons.image_outlined),
            ),
          )
        else if (pending.bytes != null)
          ChatFileTile(
            file: ChatAttachment.local(
              pending.type,
              pending.fileName!,
              pending.bytes!,
            ),
            allowSave: false,
          )
        else if (pending.type == 'listing' && listing != null)
          LiveChatListingCard(listing: listing!)
        else
          Text(pending.text, style: const TextStyle(fontSize: 15)),
        const SizedBox(height: 6),
        Text(
          (pending.delivery == ChatDelivery.sending
                  ? ChatText.sending
                  : ChatText.failed)
              .of(context),
          style: const TextStyle(fontSize: 11, color: Color(0xFF796365)),
        ),
        if (pending.delivery == ChatDelivery.failed)
          Wrap(
            children: [
              TextButton(
                onPressed: onRetry,
                child: Text(ChatText.retry.of(context)),
              ),
              TextButton(
                onPressed: onDiscard,
                child: Text(ChatText.remove.of(context)),
              ),
            ],
          ),
      ],
    ),
  );
}

class _PrivatePhoto extends StatefulWidget {
  const _PrivatePhoto({required this.controller, required this.message});
  final LiveChatController controller;
  final LiveChatMessage message;
  @override
  State<_PrivatePhoto> createState() => _PrivatePhotoState();
}

class _PrivatePhotoState extends State<_PrivatePhoto> {
  late Future<Uint8List> _bytes = widget.controller.photo(widget.message);
  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
    future: _bytes,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return SizedBox(
          height: 130,
          child: Center(
            child: TextButton.icon(
              onPressed: () => setState(
                () => _bytes = widget.controller.photo(widget.message),
              ),
              icon: const Icon(Icons.broken_image_outlined),
              label: Text(ChatText.retry.of(context)),
            ),
          ),
        );
      }
      if (!snapshot.hasData) {
        return const SizedBox(
          height: 130,
          child: Center(
            child: CircularProgressIndicator(color: Color(0xFF626973)),
          ),
        );
      }
      return Semantics(
        label: ChatText.privatePhoto.of(context),
        child: GestureDetector(
          onTap: () => showDialog<void>(
            context: context,
            builder: (context) => Dialog(
              child: Stack(
                children: [
                  InteractiveViewer(
                    child: Image.memory(snapshot.data!, fit: BoxFit.contain),
                  ),
                  Positioned(
                    right: 0,
                    top: 0,
                    child: IconButton(
                      tooltip: ChatText.close.of(context),
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ),
                ],
              ),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.memory(
              snapshot.data!,
              height: 170,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => SizedBox(
                height: 130,
                child: Center(child: Text(ChatText.photoError.of(context))),
              ),
            ),
          ),
        ),
      );
    },
  );
}
