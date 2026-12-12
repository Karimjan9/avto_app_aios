import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:avto_market/commerce/chat_controller.dart';
import 'package:avto_market/commerce/chat_models.dart';
import 'package:avto_market/commerce/commerce_api.dart';
import 'package:avto_market/marketplace_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class ChatTestSessionStore implements CommerceSessionStore {
  String? token;
  @override
  Future<String?> read() async => token;
  @override
  Future<void> write(String token) async {
    this.token = token;
  }

  @override
  Future<void> clear() async {
    token = null;
  }
}

Map<String, dynamic> chatTestListing() => {
  'id': 42,
  'title': 'Cobalt headlight',
  'section': 'parts',
  'price': '780000.00',
  'currency': 'UZS',
  'city': 'Tashkent',
  'image_url': null,
};

Map<String, dynamic> chatTestThread([int id = 7]) => {
  'id': id,
  'listing': chatTestListing(),
  'other_user': {'id': 12, 'name': 'Actual seller'},
  'unread_count': 3,
  'last_read_message_id': 1,
  'other_last_read_message_id': 1,
};

Map<String, dynamic> chatTestMessage(
  int id, {
  String? requestId,
  String text = 'Available?',
  String type = 'text',
}) => {
  'id': id,
  'sender_id': 9,
  'type': type,
  'text': text,
  'client_request_id': requestId,
  'created_at': '2026-12-01T12:30:00Z',
  if (type == 'listing') 'listing': chatTestListing(),
  if (type == 'photo') 'photo_url': 'me/conversations/7/messages/$id/photo',
};

http.Response chatJson(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

Future<CommerceApi> chatTestApi(
  Future<http.Response> Function(http.Request request) handle,
) async {
  final api = CommerceApi(
    baseUrl: 'https://market.example/api/v1',
    sessionStore: ChatTestSessionStore(),
    client: MockClient((request) async {
      if (request.url.path.endsWith('/auth/login')) {
        return chatJson({
          'token': 'test-token',
          'user': {'id': 9, 'name': 'Buyer', 'email': 'buyer@example.com'},
        });
      }
      if (request.url.path.endsWith('/auth/logout')) {
        return chatJson({'message': 'OK'});
      }
      expect(request.headers['Authorization'], 'Bearer test-token');
      return handle(request);
    }),
  );
  await api.login(email: 'buyer@example.com', password: 'test-password');
  return api;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('chat avatar is optional and resolves against the API origin', () {
    final base = Uri.parse('https://market.example/api/v1/');
    final data = chatTestThread();
    expect(LiveChatThread.fromJson(data, base).otherUserAvatarUrl, isNull);
    data['other_user'] = {'id': 12, 'avatar_url': '/avatars/seller.jpg'};
    expect(
      LiveChatThread.fromJson(data, base).otherUserAvatarUrl,
      'https://market.example/avatars/seller.jpg',
    );
    data['other_user'] = {'id': 12, 'avatar_url': '  '};
    expect(LiveChatThread.fromJson(data, base).otherUserAvatarUrl, isNull);
  });

  test(
    'starts listing chat with actual seller and loads all inbox pages',
    () async {
      final api = await chatTestApi((request) async {
        if (request.method == 'POST') {
          expect(jsonDecode(request.body), {'listing_id': 42});
          return chatJson({'data': chatTestThread()});
        }
        final page = int.parse(request.url.queryParameters['page']!);
        return chatJson({
          'data': [chatTestThread(page + 6)],
          'meta': {'current_page': page, 'last_page': 2},
        });
      });
      final controller = LiveChatController(api: api);
      addTearDown(controller.dispose);
      addTearDown(api.dispose);
      final thread = await controller.openListing(
        Listing.fromJson(chatTestListing(), api.baseUri),
      );
      expect(thread.otherUserId, 12);
      expect(thread.otherUserName, 'Actual seller');
      await controller.loadInbox();
      await controller.loadInbox(more: true);
      expect(controller.threads.map((thread) => thread.id), [7, 8]);
      expect(controller.inboxHasMore, false);
      await controller.loadInbox();
      expect(controller.threads.map((thread) => thread.id), [7, 8]);
    },
  );

  test('failed text stays unsent and retry preserves UUID until server acknowledgement', () async {
    final requests = <Map<String, dynamic>>[];
    final api = await chatTestApi((request) async {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      requests.add(body);
      if (requests.length == 1) {
        return chatJson({'message': 'Temporary failure'}, 503);
      }
      return chatJson({
        'data': chatTestMessage(
          100,
          requestId: body['client_request_id'] as String,
        ),
      });
    });
    final controller = LiveChatController(api: api);
    addTearDown(controller.dispose);
    addTearDown(api.dispose);
    await controller.sendText(7, ' Available? ');
    final state = controller.conversation(7);
    expect(state.messages, isEmpty);
    expect(state.pending.single.delivery, ChatDelivery.failed);
    await controller.retry(7, state.pending.single);
    expect(state.pending, isEmpty);
    expect(state.messages.single.id, 100);
    expect(requests[1], requests[0]);
    expect(
      requests[0]['client_request_id'],
      matches(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ),
      ),
    );
  });

  test(
    'message cursors drain new batches and acknowledge only fetched visible ID',
    () async {
      final reads = <int>[];
      final api = await chatTestApi((request) async {
        if (request.method == 'PATCH') {
          reads.add(jsonDecode(request.body)['last_read_message_id'] as int);
          return chatJson({'data': chatTestThread()});
        }
        final after = request.url.queryParameters['after_id'];
        final before = request.url.queryParameters['before_id'];
        final ids = before != null
            ? [1]
            : after == '3'
            ? [4, 5]
            : after == '5'
            ? [6]
            : [2, 3];
        return chatJson({
          'data': ids.map((id) => chatTestMessage(id)).toList(),
          'conversation': chatTestThread(),
          'meta': {
            'has_more': after == '3' || (after == null && before == null),
          },
        });
      });
      final controller = LiveChatController(api: api);
      addTearDown(controller.dispose);
      addTearDown(api.dispose);
      await controller.loadMessages(7);
      expect(controller.conversation(7).hasEarlier, true);
      await controller.loadMessages(7, earlier: true);
      await controller.loadMessages(7);
      expect(controller.conversation(7).messages.map((message) => message.id), [
        1,
        2,
        3,
        4,
        5,
        6,
      ]);
      expect(reads, isEmpty);
      await controller.markRead(7, 1000);
      expect(reads, isEmpty);
      await controller.markRead(7, 5);
      await controller.markRead(7, 3);
      expect(reads, [5]);
    },
  );

  test(
    'polling reconciles a timed-out send without duplicating messages',
    () async {
      String? requestId;
      final api = await chatTestApi((request) async {
        if (request.method == 'POST') {
          requestId = jsonDecode(request.body)['client_request_id'] as String;
          return chatJson({'message': 'Timeout'}, 504);
        }
        return chatJson({
          'data': [chatTestMessage(8, requestId: requestId)],
          'meta': {'has_more': false},
        });
      });
      final controller = LiveChatController(api: api);
      addTearDown(controller.dispose);
      addTearDown(api.dispose);
      await controller.sendText(7, 'Available?');
      expect(
        controller.conversation(7).pending.single.delivery,
        ChatDelivery.failed,
      );
      await controller.loadMessages(7);
      await controller.loadMessages(7);
      expect(controller.conversation(7).pending, isEmpty);
      expect(controller.conversation(7).messages, hasLength(1));
    },
  );

  test('photo validation rejects oversized and non-image payloads before uploading', () async {
    var requests = 0;
    final api = await chatTestApi((request) async {
      requests++;
      return chatJson({});
    });
    final controller = LiveChatController(api: api);
    addTearDown(controller.dispose);
    addTearDown(api.dispose);
    expect(
      () => controller.sendPhoto(7, Uint8List(8 * 1024 * 1024 + 1)),
      throwsA(
        isA<ChatPhotoException>().having((e) => e.tooLarge, 'tooLarge', true),
      ),
    );
    expect(
      () => controller.sendPhoto(7, Uint8List.fromList([1, 2, 3])),
      throwsA(isA<ChatPhotoException>()),
    );
    expect(requests, 0);
    expect(controller.conversation(7).pending, isEmpty);
  });

  test(
    'photo uses authenticated multipart and listing shares anchored thread',
    () async {
      var photo = false;
      final api = await chatTestApi((request) async {
        if (request.headers['content-type']?.startsWith(
              'multipart/form-data',
            ) ??
            false) {
          photo = true;
          final multipart = latin1.decode(request.bodyBytes);
          expect(multipart, contains('name="client_request_id"'));
          expect(multipart, contains('name="photo"; filename="photo.png"'));
          expect(multipart.toLowerCase(), contains('content-type: image/png'));
          return chatJson({'data': chatTestMessage(9, type: 'photo')});
        }
        expect(jsonDecode(request.body)['type'], 'listing');
        expect(jsonDecode(request.body).containsKey('listing_id'), false);
        return chatJson({'data': chatTestMessage(10, type: 'listing')});
      });
      final controller = LiveChatController(api: api);
      addTearDown(controller.dispose);
      addTearDown(api.dispose);
      await controller.sendPhoto(
        7,
        Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]),
      );
      expect(photo, true);
      await controller.shareListing(7);
      expect(
        controller.conversation(7).messages.map((message) => message.type),
        ['photo', 'listing'],
      );
    },
  );

  test(
    'sign-out clears private state and ignores an older account response',
    () async {
      final delayed = Completer<http.Response>();
      final api = await chatTestApi((request) => delayed.future);
      final controller = LiveChatController(api: api);
      addTearDown(controller.dispose);
      addTearDown(api.dispose);
      final pending = controller.loadMessages(7);
      await api.logout();
      delayed.complete(
        chatJson({
          'data': [chatTestMessage(99)],
          'meta': {'has_more': false},
        }),
      );
      await pending;
      expect(controller.isAuthenticated, false);
      expect(controller.threads, isEmpty);
      expect(controller.conversation(7).messages, isEmpty);
      expect(controller.conversation(7).error, isNull);
    },
  );

  test('disposing chat preserves shared authenticated API ownership', () async {
    final api = await chatTestApi((request) async => chatJson({'data': []}));
    addTearDown(api.dispose);
    final controller = LiveChatController(api: api);
    controller.dispose();
    expect(api.isAuthenticated, true);
    expect((await api.get('me/conversations'))['data'], isEmpty);
  });

  test('outgoing acknowledgement cannot skip unseen messages or advance read cursor', () async {
    final reads = <int>[];
    final api = await chatTestApi((request) async {
      if (request.method == 'POST') {
        final body = jsonDecode(request.body);
        return chatJson({
          'data': chatTestMessage(
            4,
            requestId: body['client_request_id'] as String,
          ),
        });
      }
      if (request.method == 'PATCH') {
        reads.add(jsonDecode(request.body)['last_read_message_id'] as int);
        return chatJson({'data': chatTestThread()});
      }
      final after = request.url.queryParameters['after_id'];
      if (after != null) expect(after, '1');
      return chatJson({
        'data': (after == null ? [1] : [2, 3, 4])
            .map((id) => chatTestMessage(id))
            .toList(),
        'meta': {'has_more': false},
      });
    });
    final controller = LiveChatController(api: api);
    addTearDown(controller.dispose);
    addTearDown(api.dispose);
    await controller.loadMessages(7);
    await controller.sendText(7, 'Available?');
    expect(controller.conversation(7).messages.map((m) => m.id), [1, 4]);
    await controller.markRead(7, 4);
    expect(reads, isEmpty);
    await controller.loadMessages(7);
    expect(controller.conversation(7).messages.map((m) => m.id), [1, 2, 3, 4]);
    await controller.markRead(7, 4);
    expect(reads, [4]);
  });
}
