import 'dart:convert';
import 'dart:typed_data';

import 'package:avto_market/chat/chat_attachment.dart';
import 'package:avto_market/commerce/chat_controller.dart';
import 'package:avto_market/commerce/chat_models.dart';
import 'package:avto_market/commerce/commerce_api.dart';
import 'package:avto_market/screens/live_chat_conversation.dart';
import 'package:avto_market/widgets/chat_photo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'live_chat_test.dart'
    show chatJson, chatTestApi, chatTestThread, chatTestMessage;

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  Future<LiveChatController> mount(
    WidgetTester tester,
    CommerceApi api, {
    Future<ChatAttachment?> Function(String)? pickFile,
    String? avatar,
  }) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = LiveChatController(api: api);
    addTearDown(api.dispose);
    addTearDown(controller.dispose);
    final thread = LiveChatThread.fromJson({
      ...chatTestThread(),
      'other_user': {'id': 12, 'name': 'Aziz', 'avatar_url': avatar},
    }, api.baseUri);
    await tester.pumpWidget(
      MaterialApp(
        home: LiveChatConversationPage(
          controller: controller,
          thread: thread,
          ensureAuthenticated: () async => true,
          onOpenListing: (_) {},
          pickFile: pickFile,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  testWidgets('one check becomes two only when the peer read cursor advances', (
    tester,
  ) async {
    var peer = 1;
    final api = await chatTestApi((request) async {
      if (request.url.path.endsWith('/stream')) return chatJson({}, 503);
      if (request.method == 'PATCH') {
        return chatJson({'data': chatTestThread()});
      }
      return chatJson({
        'data': [
          if (!request.url.queryParameters.containsKey('after_id')) ...[
            {...chatTestMessage(2, text: 'Hello'), 'sender_id': 12},
            chatTestMessage(3, text: 'Good morning'),
          ],
        ],
        'meta': {'has_more': false},
        'receipts': {
          'last_read_message_id': 3,
          'other_last_read_message_id': peer,
        },
      });
    });
    final controller = await mount(tester, api, avatar: '/images/aziz.jpg');
    final incoming = find.byKey(const ValueKey('live-message-2'));
    final outgoing = find.byKey(const ValueKey('live-message-3'));
    expect(
      find.descendant(of: incoming, matching: find.text('Aziz')),
      findsOneWidget,
    );
    final avatar = find.descendant(
      of: incoming,
      matching: find.byType(ChatAvatar),
    );
    expect(
      tester.widget<ChatAvatar>(avatar).source,
      'https://market.example/images/aziz.jpg',
    );
    expect(
      find.descendant(of: outgoing, matching: find.text('You')),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.done_rounded), findsOneWidget);
    expect(find.byIcon(Icons.done_all_rounded), findsNothing);
    await controller.loadMessages(7);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.done_rounded), findsOneWidget);
    peer = 3;
    await controller.loadMessages(7);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.done_rounded), findsNothing);
    expect(
      find.descendant(
        of: outgoing,
        matching: find.byIcon(Icons.done_all_rounded),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: incoming,
        matching: find.byIcon(Icons.done_all_rounded),
      ),
      findsNothing,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final (type, title, name) in [
    ('audio', 'Audio', 'Music.mp3'),
    ('video', 'Video', 'Drive.mp4'),
    ('file', 'Document', 'Price list.pdf'),
  ]) {
    testWidgets('$type has cancel, authenticated upload and private download', (
      tester,
    ) async {
      final bytes = Uint8List.fromList([1, 2, 3, 4, 5]);
      var uploads = 0;
      var downloads = 0;
      final api = await chatTestApi((request) async {
        if (request.url.path.endsWith('/stream')) return chatJson({}, 503);
        if (request.method == 'POST') {
          uploads++;
          final body = latin1.decode(request.bodyBytes);
          expect(body, contains('name="attachment"; filename="$name"'));
          expect(body, contains('name="client_request_id"'));
          return chatJson({
            'data': {
              ...chatTestMessage(5, type: type, text: name),
              'attachment': {
                'name': name,
                'bytes': bytes.length,
                'url': 'me/conversations/7/messages/5/attachment',
              },
            },
          });
        }
        if (request.url.path.endsWith('/attachment')) {
          downloads++;
          return http.Response.bytes(
            bytes,
            200,
            headers: {'content-type': 'application/octet-stream'},
          );
        }
        return chatJson({
          'data': [],
          'meta': {'has_more': false},
        });
      });
      final controller = await mount(
        tester,
        api,
        pickFile: (selected) async {
          expect(selected, type);
          return ChatAttachment.local(type, name, bytes);
        },
      );
      for (final confirm in [false, true]) {
        await tester.tap(find.byIcon(Icons.attach_file_rounded));
        await tester.pumpAndSettle();
        await tester.tap(find.text(title));
        await tester.pumpAndSettle();
        expect(uploads, 0);
        expect(find.text(name), findsOneWidget);
        await tester.tap(
          confirm
              ? find.byKey(const ValueKey('chat-file-confirm'))
              : find.text('Cancel'),
        );
        await tester.pumpAndSettle();
      }
      expect(uploads, 1);
      expect(downloads, 0);
      expect(find.text(name), findsOneWidget);
      expect(find.byIcon(Icons.download_rounded), findsOneWidget);
      if (type == 'audio') expect(find.byTooltip('Play'), findsOneWidget);
      final file = controller.conversation(7).messages.single.attachment!;
      expect(await controller.downloadAttachment(file), bytes);
      expect(downloads, 1);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  test('bad file names and oversize files never reach the upload queue', () {
    for (final name in ['bad.exe', '../test.pdf', 'report.pdf\n', 'bad.mp3']) {
      expect(
        () => ChatAttachment.local('file', name, Uint8List(1)),
        throwsA(ChatFileProblem.format),
      );
    }
    expect(
      () => ChatAttachment.local(
        'video',
        'large.mp4',
        Uint8List(ChatAttachment.maxBytes + 1),
      ),
      throwsA(ChatFileProblem.size),
    );
  });
}
