import 'package:flutter/foundation.dart';

import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';
import 'chat_data.dart';

/// Local inbox state. The sample conversations can later be supplied by an API.
class ChatInboxController extends ChangeNotifier {
  final _threads = [...sampleChatThreads];
  final _messages = {
    for (final thread in sampleChatThreads) thread.id: [...thread.messages],
  };
  final _unread = {
    for (final thread in sampleChatThreads) thread.id: thread.unreadCount,
  };
  final _updated = <String>{};
  var _sequence = 0;

  List<ChatThread> get threads => List.unmodifiable(_threads);
  int get totalUnread => _unread.values.fold(0, (sum, value) => sum + value);
  int unreadFor(ChatThread thread) => _unread[thread.id] ?? 0;
  List<ChatMessage> messagesFor(ChatThread thread) =>
      List.unmodifiable(_messages[thread.id]!);

  String previewFor(ChatThread thread, AppLanguage language) {
    final messages = _messages[thread.id]!;
    return messages.isEmpty
        ? thread.preview.inLanguage(language)
        : messages.last.textFor(language);
  }

  /// Open the listing's own conversation, preserving its actual seller.
  ChatThread listingThread({
    required String id,
    required AppText title,
    required String productImage,
    required String avatarImage,
    required String sellerName,
    required int price,
  }) {
    for (final thread in _threads) {
      if (thread.id == id) return thread;
    }
    final thread = ChatThread(
      id: id,
      title: title,
      preview: AppText.cartStartConversation,
      productImage: productImage,
      avatarImage: avatarImage,
      sellerName: sellerName,
      price: price,
      time: '',
      side: ChatSide.purchase,
      unreadCount: 0,
      messages: const [],
    );
    _threads.insert(0, thread);
    _messages[id] = [];
    _unread[id] = 0;
    notifyListeners();
    return thread;
  }

  String timeFor(ChatThread thread, AppLanguage language) =>
      _updated.contains(thread.id)
      ? _messages[thread.id]!.last.time
      : thread.timeLabel(language);

  void markRead(ChatThread thread) {
    if (unreadFor(thread) == 0) return;
    _unread[thread.id] = 0;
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
}
