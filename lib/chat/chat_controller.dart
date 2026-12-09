import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';
import 'chat_data.dart';

/// Local inbox state. The sample conversations can later be supplied by an API.
class ChatInboxController extends ChangeNotifier {
  static const _storageKey = 'avto.preview-chat-inbox.v1';
  static const _legacyPinsKey = 'avto.preview-chat-pins.v1';

  final _threads = [...sampleChatThreads];
  final _messages = {
    for (final thread in sampleChatThreads) thread.id: [...thread.messages],
  };
  final _updated = <String>{};
  final _preferences = SharedPreferencesAsync();
  final _pinnedIds = [
    for (final thread in sampleChatThreads)
      if (thread.initiallyPinned) thread.id,
  ];
  final _deletedSampleIds = <String>{};
  Future<void>? _loading;
  Future<void> _writes = Future.value();
  bool _disposed = false;
  var _sequence = 0;

  List<ChatThread> get threads => List.unmodifiable(_threads);
  bool isPinned(ChatThread thread) => _pinnedIds.contains(thread.id);

  Iterable<ChatThread> get pinnedThreads {
    final byId = {for (final thread in _threads) thread.id: thread};
    return _pinnedIds.map((id) => byId[id]).nonNulls;
  }

  Future<void> load() => _loading ??= _restore();

  Future<void> _restore() async {
    try {
      final saved = await _preferences.getString(_storageKey);
      final state = saved == null ? null : jsonDecode(saved) as Map;
      final pins = state == null
          ? await _preferences.getStringList(_legacyPinsKey)
          : List<String>.from(state['pinned'] as List);
      final deleted = state == null
          ? const <String>[]
          : List<String>.from(state['deleted'] as List);
      if (_disposed || pins == null) return;
      _pinnedIds
        ..clear()
        ..addAll(pins.toSet());
      _deletedSampleIds.addAll(deleted);
      for (final thread in sampleChatThreads) {
        if (_deletedSampleIds.contains(thread.id)) _removeThread(thread);
      }
      notifyListeners();
    } catch (_) {
      // Keep the default inbox when local preferences are unavailable.
    }
  }

  Future<void> setPinned(ChatThread thread, bool pinned) =>
      _editThread(thread, () {
        if (pinned) {
          if (isPinned(thread)) return false;
          _pinnedIds.insert(0, thread.id);
          return true;
        }
        return _pinnedIds.remove(thread.id);
      });

  Future<void> deleteThread(ChatThread thread) => _editThread(thread, () {
    if (sampleChatThreads.any((sample) => sample.id == thread.id)) {
      _deletedSampleIds.add(thread.id);
    }
    _removeThread(thread);
    return true;
  });

  void _removeThread(ChatThread thread) {
    _threads.remove(thread);
    _messages.remove(thread.id);
    _pinnedIds.remove(thread.id);
    _updated.remove(thread.id);
  }

  Future<void> _editThread(ChatThread thread, bool Function() edit) {
    _writes = _writes.then((_) async {
      await load();
      if (_disposed || !_threads.contains(thread) || !edit()) return;
      notifyListeners();
      try {
        await _preferences.setString(
          _storageKey,
          jsonEncode({
            'pinned': _pinnedIds,
            'deleted': _deletedSampleIds.toList(),
          }),
        );
      } catch (_) {
        // Keep the edit in memory for this session if saving fails.
      }
    });
    return _writes;
  }

  int unreadFor(ChatThread thread) =>
      _messages[thread.id]?.where((message) => message.unread).length ?? 0;
  List<ChatMessage> messagesFor(ChatThread thread) =>
      List.unmodifiable(_messages[thread.id]!);

  String previewFor(ChatThread thread, AppLanguage language) {
    final messages = _messages[thread.id]!;
    return messages.isEmpty
        ? thread.preview.inLanguage(language)
        : messages.last.textFor(language);
  }

  /// Open the listing's own conversation, preserving its actual seller.
  Future<ChatThread> listingThread({
    required String id,
    required AppText title,
    required ChatListingCategory category,
    required String productImage,
    required String avatarImage,
    required String sellerName,
    required int price,
  }) async {
    await load();
    for (final thread in _threads) {
      if (thread.id == id) return thread;
    }
    final thread = ChatThread(
      id: id,
      title: title,
      category: category,
      preview: AppText.cartStartConversation,
      productImage: productImage,
      avatarImage: avatarImage,
      sellerName: sellerName,
      price: price,
      time: '',
      side: ChatSide.purchase,
      messages: const [],
    );
    _threads.insert(0, thread);
    _messages[id] = [];
    if (!_disposed) notifyListeners();
    return thread;
  }

  String timeFor(ChatThread thread, AppLanguage language) =>
      _updated.contains(thread.id)
      ? _messages[thread.id]!.last.time
      : thread.timeLabel(language);

  void markRead(ChatThread thread) {
    final messages = _messages[thread.id];
    if (messages == null || !messages.any((message) => message.unread)) return;
    _messages[thread.id] = [for (final message in messages) message.asRead()];
    notifyListeners();
  }

  bool send(ChatThread thread, String value) {
    final text = value.trim();
    if (text.isEmpty) return false;
    final now = DateTime.now();
    _messages[thread.id]!.add(
      ChatMessage(
        id: '${thread.id}-local-${_sequence++}',
        text: text,
        outgoing: true,
        time:
            '${now.hour.toString().padLeft(2, '0')}:'
            '${now.minute.toString().padLeft(2, '0')}',
      ),
    );
    _updated.add(thread.id);
    _threads
      ..remove(thread)
      ..insert(0, thread);
    notifyListeners();
    return true;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
