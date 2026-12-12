import 'dart:typed_data';

import '../chat/chat_attachment.dart';
import '../marketplace_api.dart';

Listing? chatListing(Object? value, Uri baseUri, {Object? seller}) {
  if (value is! Map) return null;
  final data = Map<String, dynamic>.from(value);
  if (data['id'] == null || data['title'] == null || data['price'] == null) {
    return null;
  }
  data['currency'] ??= 'UZS';
  // The conversation supplies the original seller separately from its snapshot.
  if (seller is Map && seller['id'] is int) data['seller'] = seller;
  if (data['images'] == null && data['image_url'] is String) {
    data['images'] = [
      {'url': data['image_url']},
    ];
  }
  return Listing.fromJson(data, baseUri);
}

class LiveChatMessage {
  const LiveChatMessage({
    required this.id,
    required this.senderId,
    required this.type,
    required this.text,
    this.createdAt,
    this.photoPath,
    this.attachment,
    this.listing,
    this.requestId,
  });

  factory LiveChatMessage.fromJson(Map<String, dynamic> json, Uri baseUri) =>
      LiveChatMessage(
        id: (json['id'] as num).toInt(),
        senderId: (json['sender_id'] as num).toInt(),
        type: json['type'] as String? ?? 'text',
        text: json['text'] as String? ?? '',
        createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
        photoPath: json['photo_url'] as String?,
        attachment: ChatAttachment.fromJson(
          json['type'] as String? ?? '',
          json['attachment'],
        ),
        listing: chatListing(json['listing'], baseUri),
        requestId: json['client_request_id'] as String?,
      );

  final int id, senderId;
  final String type, text;
  final DateTime? createdAt;
  final String? photoPath, requestId;
  final ChatAttachment? attachment;
  final Listing? listing;
}

class LiveChatThread {
  const LiveChatThread({
    required this.id,
    required this.otherUserId,
    required this.otherUserName,
    this.otherUserAvatarUrl,
    this.listing,
    this.unreadCount = 0,
    this.lastReadMessageId = 0,
    this.otherLastReadMessageId = 0,
    this.lastMessage,
  });

  factory LiveChatThread.fromJson(Map<String, dynamic> json, Uri baseUri) {
    final other = json['other_user'] as Map? ?? const {};
    final avatar = other['avatar_url'];
    final avatarUri = avatar is String && avatar.trim().isNotEmpty
        ? Uri.tryParse(avatar.trim())
        : null;
    return LiveChatThread(
      id: (json['id'] as num).toInt(),
      otherUserId: (other['id'] as num?)?.toInt() ?? 0,
      otherUserName: other['name'] as String? ?? '',
      otherUserAvatarUrl: avatarUri == null
          ? null
          : baseUri.resolveUri(avatarUri).toString(),
      listing: chatListing(json['listing'], baseUri, seller: json['seller']),
      unreadCount: (json['unread_count'] as num?)?.toInt() ?? 0,
      lastReadMessageId: (json['last_read_message_id'] as num?)?.toInt() ?? 0,
      otherLastReadMessageId:
          (json['other_last_read_message_id'] as num?)?.toInt() ?? 0,
      lastMessage: json['last_message'] is Map
          ? LiveChatMessage.fromJson(
              Map<String, dynamic>.from(json['last_message'] as Map),
              baseUri,
            )
          : null,
    );
  }

  final int id, otherUserId, unreadCount;
  final int lastReadMessageId, otherLastReadMessageId;
  final String otherUserName;
  final String? otherUserAvatarUrl;
  final Listing? listing;
  final LiveChatMessage? lastMessage;

  LiveChatThread withReceipts(int mine, int peer) => LiveChatThread(
    id: id,
    otherUserId: otherUserId,
    otherUserName: otherUserName,
    otherUserAvatarUrl: otherUserAvatarUrl,
    listing: listing,
    lastMessage: lastMessage,
    lastReadMessageId: mine > lastReadMessageId ? mine : lastReadMessageId,
    otherLastReadMessageId: peer > otherLastReadMessageId
        ? peer
        : otherLastReadMessageId,
    unreadCount: mine >= (lastMessage?.id ?? 1 << 62) ? 0 : unreadCount,
  );
}

enum ChatDelivery { sending, failed }

/// An unacknowledged request keeps the same id when retried after a timeout.
class PendingChatMessage {
  PendingChatMessage({
    required this.requestId,
    required this.type,
    this.text = '',
    this.bytes,
    this.fileName,
  });

  final String requestId, type, text;
  final Uint8List? bytes;
  final String? fileName;
  ChatDelivery delivery = ChatDelivery.sending;
  Object? error;
}

class LiveConversationState {
  final List<LiveChatMessage> messages = [];
  final List<PendingChatMessage> pending = [];
  bool loading = false, refreshing = false, loadingEarlier = false;
  bool loaded = false, hasEarlier = false;
  Object? error;
  int readThrough = 0;
  int peerReadThrough = 0;
  bool reading = false, refreshQueued = false;

  /// Advances only from a fetched batch, never from an outgoing send response.
  int? syncCursor;
}

class ChatPhotoException implements Exception {
  const ChatPhotoException(this.tooLarge);
  final bool tooLarge;
}
