import 'dart:async';
import 'dart:convert';

import 'package:avto_market/commerce/chat_controller.dart';
import 'package:avto_market/commerce/commerce_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'live_chat_test.dart'
    show ChatTestSessionStore, chatTestMessage, chatTestThread;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'two screens share an authenticated stream and reconnect after a cut',
    () async {
      var streams = 0;
      final api = CommerceApi(
        sessionStore: ChatTestSessionStore(),
        baseUrl: 'https://market.example/api/v1',
        client: MockClient.streaming((req, _) async {
          if (req.url.path.endsWith('login')) {
            return http.StreamedResponse(
              Stream.value(
                utf8.encode('{"token":"t","user":{"id":9,"name":"Buyer"}}'),
              ),
              200,
            );
          }
          expect(req.url.path, '/api/v1/me/conversations/stream');
          expect(req.url.query, isEmpty);
          expect(req.headers['Authorization'], 'Bearer t');
          expect(req.headers['Accept'], 'text/event-stream');
          streams++;
          return http.StreamedResponse(
            Stream.fromIterable(
              [
                'data: rea',
                'dy\n\n: heartbeat\n\ndata: change\n\n',
              ].map(utf8.encode),
            ),
            200,
            headers: {'content-type': 'text/event-stream; charset=utf-8'},
          );
        }),
      );
      await api.login(email: 'buyer@example.com', password: 'password');
      final chat = LiveChatController(api: api);
      var first = 0, second = 0;
      final reconnected = Completer<void>();
      void a() {
        first++;
      }

      void b() {
        if (++second == 2) reconnected.complete();
      }

      chat.watch(a);
      chat.watch(b);
      await reconnected.future.timeout(const Duration(seconds: 6));
      expect(streams, 2);
      expect(first, 2);
      chat.unwatch(a);
      chat.unwatch(b);
      chat.dispose();
      api.dispose();
    },
  );

  test(
    'a change in flight is fetched after the active cursor request finishes',
    () async {
      final start = Completer<void>();
      final finish = Completer<void>();
      final followUp = Completer<void>();
      var gets = 0;
      final api = CommerceApi(
        sessionStore: ChatTestSessionStore(),
        baseUrl: 'https://market.example/api/v1',
        client: MockClient((r) async {
          if (r.url.path.endsWith('login')) {
            return http.Response(
              '{"token":"t","user":{"id":9,"name":"Buyer"}}',
              200,
            );
          }
          if (r.url.path.endsWith('conversations')) {
            return http.Response(
              jsonEncode({
                'data': [chatTestThread()],
              }),
              200,
            );
          }
          gets++;
          if (gets == 1) {
            start.complete();
            await finish.future;
            return http.Response(
              jsonEncode({
                'data': [chatTestMessage(4)],
              }),
              200,
            );
          }
          expect(r.url.queryParameters['after_id'], '4');
          expect(r.url.queryParameters['compact'], '1');
          followUp.complete();
          return http.Response(
            jsonEncode({
              'data': [],
              'receipts': {
                'last_read_message_id': 4,
                'other_last_read_message_id': 4,
              },
            }),
            200,
          );
        }),
      );
      await api.login(email: 'buyer@example.com', password: 'password');
      final chat = LiveChatController(api: api);
      await chat.loadInbox();
      final request = chat.loadMessages(7);
      await start.future;
      await chat.loadMessages(7);
      await chat.loadMessages(7);
      finish.complete();
      await request;
      await followUp.future.timeout(const Duration(seconds: 2));
      await Future<void>.delayed(Duration.zero);
      expect(gets, 2);
      expect(chat.conversation(7).readThrough, 4);
      expect(chat.threads.single.otherLastReadMessageId, 4);
      chat.dispose();
      api.dispose();
    },
  );
}
