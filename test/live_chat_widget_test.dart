import 'dart:convert';

import 'package:avto_market/commerce/chat_controller.dart';
import 'package:avto_market/commerce/chat_models.dart';
import 'package:avto_market/commerce/commerce_api.dart';
import 'package:avto_market/screens/live_chat_conversation.dart';
import 'package:avto_market/screens/live_chat_section.dart';
import 'package:avto_market/widgets/chat_unread_badge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'live_chat_test.dart'
    show
        chatJson,
        chatTestApi,
        chatTestThread,
        chatTestMessage,
        ChatTestSessionStore;

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  testWidgets(
    'narrow keyboard keeps composer reachable; failed send retries and product opens',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      var sends = 0, opened = 0, sellerOpens = 0;
      final ids = <String>[];
      final api = await chatTestApi((request) async {
        if (request.method == 'POST') {
          sends++;
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          ids.add(body['client_request_id'] as String);
          return sends == 1
              ? chatJson({'message': 'Retry'}, 503)
              : chatJson({
                  'data': chatTestMessage(
                    3,
                    requestId: ids.last,
                    text: 'Still available?',
                  ),
                });
        }
        if (request.method == 'PATCH') {
          return chatJson({'data': chatTestThread()});
        }
        return chatJson({
          'data': [chatTestMessage(1, type: 'listing', text: '')],
          'meta': {'has_more': false},
        });
      });
      final controller = LiveChatController(api: api);
      addTearDown(api.dispose);
      addTearDown(controller.dispose);
      final thread = LiveChatThread.fromJson(chatTestThread(), api.baseUri);
      await tester.pumpWidget(
        MaterialApp(
          home: LiveChatConversationPage(
            controller: controller,
            thread: thread,
            ensureAuthenticated: () async => true,
            onOpenListing: (listing) {
              opened++;
              expect(listing.id, 42);
            },
            onOpenSeller: (context, listing) async {
              sellerOpens++;
              expect(listing.id, 42);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('More listings from this seller'));
      await tester.pumpAndSettle();
      expect(sellerOpens, 1);
      expect(opened, 0);
      await tester.tap(find.text('Cobalt headlight').first);
      expect(opened, 1);
      expect(sellerOpens, 1);
      tester.view.viewInsets = const FakeViewPadding(bottom: 230);
      await tester.pump();
      await tester.enterText(
        find.byKey(const ValueKey('live-chat-input')),
        'Still available?',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('live-chat-send')));
      await tester.pumpAndSettle();
      expect(find.text('Not sent'), findsOneWidget);
      expect(controller.conversation(7).messages, hasLength(1));
      expect(
        tester.getBottomRight(find.byKey(const ValueKey('live-chat-send'))).dy,
        lessThanOrEqualTo(338),
      );
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(ids, hasLength(2));
      expect(ids[0], ids[1]);
      expect(find.text('Not sent'), findsNothing);
      expect(controller.conversation(7).messages, hasLength(2));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'gallery photo requires preview confirmation before authenticated upload',
    (tester) async {
      var uploads = 0;
      final api = await chatTestApi((request) async {
        if (request.method == 'POST') {
          uploads++;
          return chatJson({
            'data': chatTestMessage(5, type: 'photo', text: ''),
          });
        }
        if (request.method == 'PATCH') {
          return chatJson({'data': chatTestThread()});
        }
        if (request.url.path.endsWith('/photo')) {
          return chatJson({'message': 'Photo temporarily unavailable'}, 503);
        }
        return chatJson({
          'data': [],
          'meta': {'has_more': false},
        });
      });
      final controller = LiveChatController(api: api);
      addTearDown(api.dispose);
      addTearDown(controller.dispose);
      final bytes = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: LiveChatConversationPage(
            controller: controller,
            thread: LiveChatThread.fromJson(chatTestThread(), api.baseUri),
            ensureAuthenticated: () async => true,
            onOpenListing: (_) {},
            pickImage: () async =>
                XFile.fromData(bytes, name: 'photo.png', mimeType: 'image/png'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Photo'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('live-photo-confirm')), findsOneWidget);
      expect(uploads, 0);
      await tester.tap(find.byKey(const ValueKey('live-photo-confirm')));
      await tester.pumpAndSettle();
      expect(uploads, 1);
      expect(controller.conversation(7).messages.single.type, 'photo');
      expect(find.text('Retry'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('excluded live chats stay grey across new incoming messages', (
    tester,
  ) async {
    var text = 'Incoming message';
    final api = await chatTestApi((request) async {
      if (request.url.path.endsWith('/stream')) return chatJson({}, 503);
      return chatJson({
        'data': [
          {
            ...chatTestThread(),
            'last_message': {
              ...chatTestMessage(2, text: text),
              'sender_id': 12,
            },
          },
        ],
      });
    });
    final controller = LiveChatController(api: api);
    addTearDown(api.dispose);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LiveChatsSection(
            controller: controller,
            ensureAuthenticated: () async => true,
            onOpenListing: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final tile = find.byKey(const ValueKey('live-thread-7'));
    await tester.longPress(tile);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exclude'));
    await tester.pumpAndSettle();
    expect(controller.isExcluded(7), isTrue);
    expect(controller.totalUnread, 3);
    text = 'New incoming message';
    await controller.loadInbox();
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.text(text)).style?.color,
      const Color(0xFF74777D),
    );
    expect(
      tester.widget<ChatUnreadBadge>(find.byType(ChatUnreadBadge)).excluded,
      isTrue,
    );
    await tester.longPress(tile);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    expect(controller.isExcluded(7), isFalse);
    expect(
      tester.widget<Text>(find.text(text)).style?.color,
      const Color(0xFF626973),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'signed-out inbox requests login and contains no fabricated conversations',
    (tester) async {
      final api = CommerceApi(sessionStore: ChatTestSessionStore());
      final controller = LiveChatController(api: api);
      addTearDown(api.dispose);
      addTearDown(controller.dispose);
      var logins = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LiveChatsSection(
              controller: controller,
              ensureAuthenticated: () async {
                logins++;
                return false;
              },
              onOpenListing: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sign in to message the seller.'), findsOneWidget);
      expect(controller.threads, isEmpty);
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      expect(logins, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
