import 'dart:math';

import 'package:flutter/foundation.dart';

import '../marketplace_api.dart';
import 'chat_models.dart';
import 'commerce_api.dart';

class LiveChatController extends ChangeNotifier {
  LiveChatController({required this.api}) : _revision = api.sessionRevision {
    api.addListener(_sessionChanged);
  }

  final CommerceApi api;
  final _threads = <LiveChatThread>[];
  final _conversations = <int, LiveConversationState>{};
  final _random = Random.secure();
  int _revision, _inboxRequest = 0, _page = 0;
  bool _disposed = false;
  bool inboxLoading = false, inboxLoadingMore = false, inboxHasMore = false;
  Object? inboxError;

  bool get isAuthenticated => api.isAuthenticated;
  int? get userId => api.userId;
  List<LiveChatThread> get threads => List.unmodifiable(_threads);
  int get totalUnread => _threads.fold(0, (sum, t) => sum + t.unreadCount);
  LiveConversationState conversation(int id) =>
      _conversations.putIfAbsent(id, LiveConversationState.new);
  LiveChatThread currentThread(LiveChatThread thread) =>
      _threads.where((item) => item.id == thread.id).firstOrNull ?? thread;

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  bool _valid(int revision) =>
      !_disposed && revision == api.sessionRevision && api.isAuthenticated;

  void _sessionChanged() {
    if (_revision == api.sessionRevision) return;
    _revision = api.sessionRevision;
    _inboxRequest++;
    _threads.clear();
    _conversations.clear();
    _page = 0;
    inboxLoading = inboxLoadingMore = inboxHasMore = false;
    inboxError = null;
    _emit();
  }

  Future<void> loadInbox({bool more = false}) async {
    if (!isAuthenticated || _disposed) return;
    if (more && (!inboxHasMore || inboxLoading || inboxLoadingMore)) return;
    if (!more && inboxLoading) return;
    final revision = api.sessionRevision;
    final request = ++_inboxRequest;
    final page = more ? _page + 1 : 1;
    if (more) {
      inboxLoadingMore = true;
    } else {
      inboxLoading = true;
    }
    inboxError = null;
    _emit();
    try {
      final json = await api.get(
        'me/conversations',
        query: {'page': '$page', 'per_page': '20'},
      );
      if (!_valid(revision) || request != _inboxRequest) return;
      final items = (json['data'] as List).map(
        (value) => LiveChatThread.fromJson(
          Map<String, dynamic>.from(value as Map),
          api.baseUri,
        ),
      );
      final retained = !more && _page > 1 ? [..._threads] : <LiveChatThread>[];
      if (!more) _threads.clear();
      for (final item in items) {
        _threads.removeWhere((current) => current.id == item.id);
        _threads.add(item);
      }
      for (final item in retained) {
        if (!_threads.any((current) => current.id == item.id)) {
          _threads.add(item);
        }
      }
      final meta = json['meta'] as Map? ?? const {};
      _page = more ? page : max(page, _page);
      inboxHasMore = _page < ((meta['last_page'] as num?)?.toInt() ?? _page);
    } catch (error) {
      if (_valid(revision) && request == _inboxRequest) inboxError = error;
    } finally {
      if (_valid(revision) && request == _inboxRequest) {
        inboxLoading = inboxLoadingMore = false;
        _emit();
      }
    }
  }

  Future<LiveChatThread> openListing(Listing listing) async {
    final revision = api.sessionRevision;
    final json = await api.post(
      'me/conversations',
      body: {'listing_id': listing.id},
    );
    if (!_valid(revision)) throw StateError('Session changed');
    final thread = LiveChatThread.fromJson(
      Map<String, dynamic>.from(json['data'] as Map),
      api.baseUri,
    );
    _threads.removeWhere((item) => item.id == thread.id);
    _threads.insert(0, thread);
    _emit();
    return thread;
  }

  Future<void> loadMessages(int id, {bool earlier = false}) async {
    if (!isAuthenticated || _disposed) return;
    final state = conversation(id);
    if (state.loading || state.refreshing || state.loadingEarlier) return;
    if (earlier && (!state.hasEarlier || state.messages.isEmpty)) return;
    final revision = api.sessionRevision;
    final refreshing = state.loaded && !earlier;
    if (earlier) {
      state.loadingEarlier = true;
    } else if (refreshing) {
      state.refreshing = true;
    } else {
      state.loading = true;
    }
    state.error = null;
    _emit();
    try {
      var more = true;
      var after = refreshing ? state.syncCursor : null;
      while (more) {
        final json = await api.get(
          'me/conversations/$id/messages',
          query: {
            'limit': '40',
            if (earlier) 'before_id': '${state.messages.first.id}',
            if (after != null) 'after_id': '$after',
          },
        );
        if (!_valid(revision)) return;
        if (json['conversation'] is Map) {
          final thread = LiveChatThread.fromJson(
            Map<String, dynamic>.from(json['conversation'] as Map),
            api.baseUri,
          );
          final index = _threads.indexWhere((item) => item.id == id);
          if (index >= 0) _threads[index] = thread;
        }
        final items = (json['data'] as List)
            .map(
              (value) => LiveChatMessage.fromJson(
                Map<String, dynamic>.from(value as Map),
                api.baseUri,
              ),
            )
            .toList();
        final meta = json['meta'] as Map? ?? const {};
        final hasMore = meta['has_more'] == true;
        if (!refreshing || after == null) state.hasEarlier = hasMore;
        _merge(state, items);
        if (!earlier && items.isNotEmpty) {
          state.syncCursor = max(state.syncCursor ?? 0, items.last.id);
        }
        state.loaded = true;
        // Drain newer messages without skipping any cursor interval.
        more = refreshing && after != null && hasMore && items.isNotEmpty;
        final next = items.isEmpty ? after : items.last.id;
        if (next == after) more = false;
        after = next;
      }
    } catch (error) {
      if (_valid(revision)) state.error = error;
    } finally {
      if (_valid(revision)) {
        state.loading = state.refreshing = state.loadingEarlier = false;
        _emit();
      }
    }
  }

  void _merge(LiveConversationState state, List<LiveChatMessage> incoming) {
    final byId = {for (final item in state.messages) item.id: item};
    for (final item in incoming) {
      byId[item.id] = item;
      if (item.requestId != null) {
        state.pending.removeWhere(
          (pending) => pending.requestId == item.requestId,
        );
      }
    }
    state.messages
      ..clear()
      ..addAll(byId.values.toList()..sort((a, b) => a.id.compareTo(b.id)));
  }

  Future<void> markRead(int id, int displayedMessageId) async {
    if (!isAuthenticated || _disposed) return;
    final state = conversation(id);
    // Only acknowledge messages fetched and actually displayed by the caller.
    if (displayedMessageId <= state.readThrough ||
        displayedMessageId > (state.syncCursor ?? 0) ||
        !state.messages.any((message) => message.id == displayedMessageId)) {
      return;
    }
    final revision = api.sessionRevision;
    try {
      await api.patch(
        'me/conversations/$id/read',
        body: {'last_read_message_id': displayedMessageId},
      );
      if (!_valid(revision)) return;
      state.readThrough = max(state.readThrough, displayedMessageId);
      _emit();
    } catch (_) {
      // A failed read receipt never hides unread messages. Retry next view/poll.
    }
  }

  String _requestId() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  Future<void> sendText(int id, String value) async {
    final text = value.trim();
    if (text.isEmpty || text.runes.length > 5000 || !isAuthenticated) return;
    await _newPending(
      id,
      PendingChatMessage(requestId: _requestId(), type: 'text', text: text),
    );
  }

  Future<void> shareListing(int id) => _newPending(
    id,
    PendingChatMessage(requestId: _requestId(), type: 'listing'),
  );

  static String validatePhoto(Uint8List bytes) {
    if (bytes.length > 8 * 1024 * 1024) throw const ChatPhotoException(true);
    final jpeg =
        bytes.length >= 3 &&
        bytes[0] == 255 &&
        bytes[1] == 216 &&
        bytes[2] == 255;
    final png =
        bytes.length >= 8 &&
        listEquals(bytes.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
    final webp =
        bytes.length >= 12 &&
        String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
        String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP';
    if (!jpeg && !png && !webp) throw const ChatPhotoException(false);
    return jpeg
        ? 'jpg'
        : png
        ? 'png'
        : 'webp';
  }

  Future<void> sendPhoto(int id, Uint8List bytes) {
    final extension = validatePhoto(bytes);
    return _newPending(
      id,
      PendingChatMessage(
        requestId: _requestId(),
        type: 'photo',
        bytes: bytes,
        fileName: 'photo.$extension',
      ),
    );
  }

  Future<void> _newPending(int id, PendingChatMessage pending) async {
    if (!isAuthenticated || _disposed) return;
    conversation(id).pending.add(pending);
    await _deliver(id, pending);
  }

  Future<void> retry(int id, PendingChatMessage pending) async {
    if (pending.delivery == ChatDelivery.sending) return;
    await _deliver(id, pending);
  }

  void discard(int id, PendingChatMessage pending) {
    if (pending.delivery == ChatDelivery.sending) return;
    conversation(id).pending.remove(pending);
    _emit();
  }

  Future<void> _deliver(int id, PendingChatMessage pending) async {
    if (!isAuthenticated || _disposed) return;
    final revision = api.sessionRevision;
    final state = conversation(id);
    pending.delivery = ChatDelivery.sending;
    pending.error = null;
    _emit();
    try {
      final fields = {
        'type': pending.type,
        'client_request_id': pending.requestId,
      };
      final json = pending.type == 'photo'
          ? await api.multipart(
              'me/conversations/$id/messages',
              bytes: pending.bytes!,
              fileName: pending.fileName!,
              fields: fields,
            )
          : await api.post(
              'me/conversations/$id/messages',
              body: {
                ...fields,
                if (pending.type == 'text') 'text': pending.text,
              },
            );
      if (!_valid(revision)) return;
      _merge(state, [
        LiveChatMessage.fromJson(
          Map<String, dynamic>.from(json['data'] as Map),
          api.baseUri,
        ),
      ]);
      state.pending.remove(pending);
    } catch (error) {
      if (!_valid(revision)) return;
      pending.delivery = ChatDelivery.failed;
      pending.error = error;
    } finally {
      if (_valid(revision)) _emit();
    }
  }

  Future<Uint8List> photo(LiveChatMessage message) =>
      api.getBytes(message.photoPath!);

  @override
  void dispose() {
    _disposed = true;
    api.removeListener(_sessionChanged);
    _threads.clear();
    _conversations.clear();
    super.dispose();
  }
}
