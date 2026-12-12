import 'dart:ui' show PointerDeviceKind;

import 'package:avto_market/main.dart';
import 'package:avto_market/l10n/app_language.dart';
import 'package:avto_market/settings/language_controller.dart';
import 'package:avto_market/widgets/chat_photo.dart';
import 'package:avto_market/widgets/chat_unread_badge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

const _pinnedIds = ['cobalt', 'headlight'];
const _regularIds = [
  'cobalt-white',
  'kia-k5',
  'oil-filter',
  'gentra-headlight',
  'wheels',
  'brake-pads',
  'kia-black',
];
const _threadIds = [..._pinnedIds, ..._regularIds];
const _regularUnreadIds = [
  'cobalt-white',
  'kia-k5',
  'oil-filter',
  'gentra-headlight',
  'kia-black',
];

Finder thread(String id) => find.byKey(ValueKey('chat-$id'));
Finder pinnedThread(String id) => find.byKey(ValueKey('pinned-chat-$id'));
Finder unreadBadge(String id) => find.byKey(ValueKey('unread-$id'));
Finder pinnedBadge(String id) => find.byKey(ValueKey('pinned-unread-$id'));
Finder get search => find.byKey(const ValueKey('chat-search'));
Finder get filterMenu => find.byKey(const ValueKey('chat-filter-menu'));
Finder filterOption(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byWidgetPredicate((widget) => widget is PopupMenuItem),
);
Finder get composer => find.byKey(const ValueKey('message-input'));
Finder get send => find.byKey(const ValueKey('send-message'));
Finder get chatActions => find.byKey(const ValueKey('chat-actions'));
Finder get actionPreview => find.byKey(const ValueKey('chat-action-preview'));
Finder get inbox => find.byKey(const PageStorageKey('chat-inbox-scroll'));

void expectThreads(WidgetTester tester, Iterable<String> expected) {
  final ids = expected.toSet();
  final list = find.descendant(of: inbox, matching: find.byType(SliverList));
  if (ids.isEmpty) {
    expect(list, findsNothing);
    return;
  }
  final delegate = tester.widget<SliverList>(list).delegate;
  expect(delegate.estimatedChildCount, ids.length * 2 - 1);
  for (final id in _threadIds) {
    expect(
      delegate.findIndexByKey(ValueKey('chat-$id')),
      ids.contains(id) ? isNotNull : isNull,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  Future<LanguageController> openChats(
    WidgetTester tester, {
    String language = 'ru',
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await DeviceLanguageStore().writeCode(language);
    final settings = LanguageController(DeviceLanguageStore());
    addTearDown(settings.dispose);
    await tester.pumpWidget(MainApp(languageController: settings));
    await tester.pumpAndSettle();
    final label = switch (language) {
      'ru' => 'Чаты',
      'en' => 'Chats',
      _ => 'Chatlar',
    };
    await tester.tap(find.widgetWithText(TextButton, label));
    await tester.pumpAndSettle();
    return settings;
  }

  Future<void> goBack(WidgetTester tester, {String tooltip = 'Назад'}) async {
    await tester.tap(find.byTooltip(tooltip));
    await tester.pumpAndSettle();
  }

  Future<void> selectFilter(WidgetTester tester, String label) async {
    await tester.tap(filterMenu);
    await tester.pumpAndSettle();
    await tester.tap(filterOption(label));
    await tester.pumpAndSettle();
  }

  Future<void> selectChatAction(
    WidgetTester tester,
    Finder chat,
    String label,
  ) async {
    await tester.longPress(chat);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: chatActions,
        matching: find.widgetWithText(ListTile, label),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('inbox searches products, sellers and message previews', (
    tester,
  ) async {
    await openChats(tester);
    expectThreads(tester, _regularIds);
    expect(find.text('365 000 000 сум'), findsOneWidget);

    await tester.enterText(search, 'AutoParts');
    await tester.pumpAndSettle();
    expect(find.text('Закреплённые'), findsNothing);
    expectThreads(tester, ['headlight', 'brake-pads']);

    await tester.enterText(search, 'kia');
    await tester.pumpAndSettle();
    expectThreads(tester, ['kia-k5', 'kia-black']);

    await tester.enterText(search, 'адрес');
    await tester.pumpAndSettle();
    expectThreads(tester, ['kia-k5']);

    await tester.enterText(search, 'несуществующий товар');
    await tester.pumpAndSettle();
    expectThreads(tester, []);
    expect(find.text('Чаты не найдены'), findsOneWidget);

    await tester.enterText(search, '');
    await tester.pumpAndSettle();
    expectThreads(tester, _regularIds);
    expect(pinnedThread('headlight'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('seller photos and anonymous avatars follow the conversation', (
    tester,
  ) async {
    await openChats(tester);
    final seller = find.descendant(
      of: thread('cobalt-white'),
      matching: find.byType(ChatAvatar),
    );
    expect(tester.widget<ChatAvatar>(seller).source, isNotNull);
    final anonymous = find.image(const AssetImage(ChatAvatar.defaultAsset));
    expect(
      find.descendant(of: thread('oil-filter'), matching: anonymous),
      findsOneWidget,
    );
    await tester.tap(thread('oil-filter'));
    await tester.pumpAndSettle();
    expect(composer, findsOneWidget);
    expect(anonymous, findsOneWidget);
  });

  testWidgets(
    'seller button opens only the other listings of the same seller',
    (tester) async {
      await openChats(tester, size: const Size(320, 640));
      await tester.tap(pinnedThread('cobalt'));
      await tester.pumpAndSettle();
      final phone = find.byKey(const ValueKey('chat-call-seller'));
      expect(find.byIcon(Icons.phone_disabled_outlined), findsOneWidget);
      expect(tester.widget<IconButton>(phone).onPressed, isNull);
      expect(
        tester.getCenter(phone).dx,
        lessThan(tester.getCenter(find.text('Aziz').first).dx),
      );
      await tester.tap(find.byTooltip('Другие объявления продавца'));
      await tester.pumpAndSettle();
      expect(find.text('Aziz'), findsOneWidget);
      expect(find.text('Chevrolet Cobalt'), findsNothing);
      expect(find.text('Фара Gentra'), findsOneWidget);
      expect(find.text('Колодки Cobalt'), findsNothing);
      await tester.tap(find.text('Написать продавцу'));
      await tester.pumpAndSettle();
      expect(find.text('Aziz'), findsWidgets);
      expect(find.text('Фара Gentra'), findsOneWidget);
      expect(composer, findsOneWidget);
      await goBack(tester);
      expect(find.text('Chevrolet Cobalt'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('inbox styles the title, latest message and unread count', (
    tester,
  ) async {
    await openChats(tester);
    expectThreads(tester, _regularIds);
    expect(search, findsOneWidget);
    expect(find.text('Поиск сообщений'), findsOneWidget);
    expect(filterMenu, findsOneWidget);
    expect(find.text('Все'), findsOneWidget);
    expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsOneWidget);
    expect(find.byTooltip('Поиск'), findsNothing);
    for (final label in ['Все сообщения', 'Покупки', 'Продажи']) {
      expect(find.text(label), findsNothing);
    }

    final pinnedTitle = tester.getRect(find.text('Закреплённые'));
    final cobalt = tester.getRect(pinnedThread('cobalt'));
    final headlight = tester.getRect(pinnedThread('headlight'));
    expect(cobalt.top, greaterThan(pinnedTitle.bottom));
    expect(cobalt.top, headlight.top);
    expect(cobalt.bottom, headlight.bottom);
    expect(cobalt.right, lessThan(headlight.left));
    expect(cobalt.size, headlight.size);
    expect(tester.getRect(filterMenu).top, greaterThan(cobalt.bottom));

    final title = tester.widget<Text>(
      find.descendant(
        of: pinnedThread('cobalt'),
        matching: find.text('Chevrolet Cobalt'),
      ),
    );
    final pinnedPreview = find.descendant(
      of: pinnedThread('cobalt'),
      matching: find.text('Да, можно посмотреть сегодня.'),
    );
    expect(title.style?.color, const Color(0xFF626973));
    expect(
      tester.widget<Text>(pinnedPreview).style?.fontWeight,
      FontWeight.w700,
    );
    final mountedUnread = _regularUnreadIds.where(
      (id) => thread(id).evaluate().isNotEmpty,
    );
    expect(
      find.byType(ChatUnreadBadge),
      findsNWidgets(mountedUnread.length + 2),
    );
    for (final id in mountedUnread) {
      final counter = unreadBadge(id);
      expect(
        find.descendant(of: thread(id), matching: counter),
        findsOneWidget,
      );
      final badgeSurface = tester.widget<Container>(
        find.descendant(of: counter, matching: find.byType(Container)),
      );
      expect(
        (badgeSurface.decoration! as BoxDecoration).color,
        const Color(0xFFB91C1C),
      );
    }
    for (final id in _pinnedIds) {
      expect(thread(id), findsNothing);
      expect(unreadBadge(id), findsNothing);
      final counter = pinnedBadge(id);
      expect(
        find.descendant(of: pinnedThread(id), matching: counter),
        findsOneWidget,
      );
      expect(
        tester.widget<ChatUnreadBadge>(counter).count,
        id == 'cobalt' ? 2 : 1,
      );
    }
    final listPreview = find.descendant(
      of: thread('kia-k5'),
      matching: find.text('Пришлите, пожалуйста, адрес.'),
    );
    expect(
      tester.getRect(unreadBadge('kia-k5')).left,
      greaterThan(tester.getRect(listPreview).right),
    );
    expect(unreadBadge('wheels'), findsNothing);
    expect(unreadBadge('brake-pads'), findsNothing);
  });

  testWidgets(
    'opening a conversation marks it read and updates unread filter',
    (tester) async {
      await openChats(tester);
      await selectFilter(tester, 'Непрочитанные');
      expect(find.text('Непрочитанные · 10'), findsOneWidget);
      expectThreads(tester, _regularUnreadIds);
      expect(find.text('Закреплённые'), findsOneWidget);
      expect(
        tester.getRect(filterMenu).top,
        greaterThan(tester.getRect(pinnedThread('headlight')).bottom),
      );
      await tester.tap(pinnedThread('cobalt'));
      await tester.pumpAndSettle();
      expect(composer, findsOneWidget);
      expect(find.text('Да, можно посмотреть сегодня.'), findsOneWidget);
      await goBack(tester);
      expectThreads(tester, _regularUnreadIds);
      expect(pinnedThread('cobalt'), findsNothing);
      expect(find.text('Непрочитанные · 8'), findsOneWidget);

      await tester.tap(thread('kia-k5'));
      await tester.pumpAndSettle();
      await goBack(tester);
      expectThreads(tester, _regularUnreadIds.where((id) => id != 'kia-k5'));
      expect(find.text('Непрочитанные · 7'), findsOneWidget);

      await selectFilter(tester, 'Все');
      expectThreads(tester, _regularIds);
      expect(pinnedThread('cobalt'), findsOneWidget);
      expect(unreadBadge('cobalt'), findsNothing);
      expect(pinnedBadge('cobalt'), findsNothing);
      expect(unreadBadge('kia-k5'), findsNothing);
    },
  );

  testWidgets('pinned cards keep two equal slots and snap in both directions', (
    tester,
  ) async {
    await openChats(tester);
    final left = tester.getRect(pinnedThread('cobalt'));
    final right = tester.getRect(pinnedThread('headlight'));
    expect(left.left, greaterThanOrEqualTo(tester.getRect(inbox).left));
    expect(right.right, lessThanOrEqualTo(tester.getRect(inbox).right));
    expect(left.size, right.size);
    await tester.drag(pinnedThread('cobalt'), const Offset(130, 0));
    await tester.pumpAndSettle();
    expect(tester.getRect(pinnedThread('headlight')), left);
    expect(tester.getRect(pinnedThread('cobalt')), right);
    await tester.drag(
      pinnedThread('cobalt'),
      const Offset(-130, 0),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(pinnedThread('cobalt')), left);
    expect(tester.getRect(pinnedThread('headlight')), right);
    expect(composer, findsNothing);
    expectThreads(tester, _regularIds);
  });

  testWidgets('pinning and unpinning keep the conversation and unread counts', (
    tester,
  ) async {
    await openChats(tester);
    const id = 'cobalt-white';
    expect(pinnedThread(id), findsNothing);

    await selectChatAction(tester, thread(id), 'Закрепить');
    expect(pinnedThread(id).hitTestable(), findsOneWidget);
    final left = tester.getRect(pinnedThread(id));
    final right = tester.getRect(pinnedThread('cobalt'));
    expect(left.right, lessThan(right.left));
    expect(tester.widget<ChatUnreadBadge>(pinnedBadge(id)).count, 2);
    expect(thread(id), findsNothing);
    expect(unreadBadge(id), findsNothing);
    expectThreads(tester, _regularIds.where((other) => other != id));
    expect(pinnedThread('headlight').hitTestable(), findsNothing);
    await tester.drag(pinnedThread(id), const Offset(130, 0));
    await tester.pumpAndSettle();
    expect(tester.getRect(pinnedThread('headlight')), left);
    expect(tester.getRect(pinnedThread(id)), right);
    expect(pinnedThread('cobalt').hitTestable(), findsNothing);
    await tester.drag(pinnedThread(id), const Offset(-130, 0));
    await tester.pumpAndSettle();

    await selectChatAction(tester, pinnedThread(id), 'Открепить');
    expect(pinnedThread(id), findsNothing);
    expect(thread(id), findsOneWidget);
    expect(tester.widget<ChatUnreadBadge>(unreadBadge(id)).count, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an empty pinned section survives reopening the app', (
    tester,
  ) async {
    await openChats(tester);
    await selectChatAction(tester, pinnedThread('cobalt'), 'Открепить');
    await selectChatAction(tester, pinnedThread('headlight'), 'Открепить');
    expect(pinnedThread('cobalt'), findsNothing);
    expect(pinnedThread('headlight'), findsNothing);
    expect(
      find.text('Чтобы закрепить чат, нажмите и удерживайте его.'),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await openChats(tester);
    expect(pinnedThread('cobalt'), findsNothing);
    expect(pinnedThread('headlight'), findsNothing);
    expectThreads(tester, _threadIds);
  });

  testWidgets('a filter with only pinned chats does not show an empty inbox', (
    tester,
  ) async {
    await openChats(tester);
    await selectFilter(tester, 'Автотранспорт');
    for (final id in ['cobalt-white', 'kia-k5', 'kia-black']) {
      await selectChatAction(tester, thread(id), 'Закрепить');
      expect(pinnedThread(id).hitTestable(), findsOneWidget);
    }
    expectThreads(tester, []);
    expect(find.text('Чаты не найдены'), findsNothing);
    await selectChatAction(tester, pinnedThread('kia-black'), 'Открепить');
    expectThreads(tester, ['kia-black']);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Exclude greys only the selected chat and keeps its unread count',
    (tester) async {
      await openChats(tester, size: const Size(320, 568));
      expect(thread('kia-black'), findsNothing);
      await tester.scrollUntilVisible(
        thread('cobalt-white'),
        110,
        scrollable: find
            .descendant(of: inbox, matching: find.byType(Scrollable))
            .first,
      );
      await tester.pumpAndSettle();
      await tester.longPress(thread('cobalt-white'));
      await tester.pumpAndSettle();

      final rows = find.descendant(
        of: chatActions,
        matching: find.byType(ListTile),
      );
      final buttons = tester.widgetList<ListTile>(rows).toList();
      expect(buttons.map((row) => (row.title! as Text).data), [
        'Закрепить',
        'Удалить',
        'Исключить',
      ]);
      expect(
        buttons.map((row) => (row.leading! as CircleAvatar).backgroundColor),
        [
          const Color(0xFFFCEDDA),
          const Color(0xFFFBE2E5),
          const Color(0xFFE6E9EF),
        ],
      );
      expect(
        tester.getRect(chatActions).top,
        greaterThan(tester.getRect(actionPreview).bottom),
      );
      expect(
        find.descendant(of: actionPreview, matching: find.text('Jasur')),
        findsOneWidget,
      );

      expect(find.text('Подробности'), findsNothing);
      await tester.tap(find.widgetWithText(ListTile, 'Исключить'));
      await tester.pumpAndSettle();
      expect(chatActions, findsNothing);
      final counter = unreadBadge('cobalt-white');
      expect(tester.widget<ChatUnreadBadge>(counter).count, 2);
      final badge = tester.widget<Container>(
        find.descendant(of: counter, matching: find.byType(Container)),
      );
      expect(
        (badge.decoration! as BoxDecoration).color,
        const Color(0xFF70747B),
      );
      expect(
        tester.widget<ChatUnreadBadge>(unreadBadge('kia-k5')).excluded,
        isFalse,
      );
      const incoming = 'Машина рядом с метро «Чиланзар».';
      expect(
        tester.widget<Text>(find.text(incoming)).style?.color,
        const Color(0xFF74777D),
      );
      await tester.tap(thread('cobalt-white'));
      await tester.pumpAndSettle();
      expect(composer, findsOneWidget);
      expect(
        tester.widget<Text>(find.text(incoming)).style?.color,
        const Color(0xFF5B5E64),
      );
      expect(
        tester
            .widget<Text>(find.text('Мне удобно приехать утром.'))
            .style
            ?.color,
        const Color(0xFF202A3C),
      );
      await goBack(tester);
      expect(unreadBadge('cobalt-white'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('exclusion survives pinning and restart and can be undone', (
    tester,
  ) async {
    await openChats(tester);
    const id = 'cobalt-white';
    await selectChatAction(tester, thread(id), 'Исключить');
    await selectChatAction(tester, thread(id), 'Закрепить');
    expect(tester.widget<ChatUnreadBadge>(pinnedBadge(id)).excluded, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await openChats(tester);
    expect(tester.widget<ChatUnreadBadge>(pinnedBadge(id)).excluded, isTrue);
    await selectChatAction(tester, pinnedThread(id), 'Вернуть');
    final restored = tester.widget<ChatUnreadBadge>(pinnedBadge(id));
    expect(restored.excluded, isFalse);
    expect(restored.count, 2);
    await tester.pumpWidget(const SizedBox.shrink());
    await openChats(tester);
    expect(tester.widget<ChatUnreadBadge>(pinnedBadge(id)).excluded, isFalse);
  });

  testWidgets('confirmed deletion clears a pinned chat and persists', (
    tester,
  ) async {
    await openChats(tester);
    final confirmation = find.byType(AlertDialog);
    await selectChatAction(tester, pinnedThread('cobalt'), 'Удалить');
    expect(find.text('Удалить чат?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Отмена'));
    await tester.pumpAndSettle();
    expect(thread('cobalt'), findsNothing);
    expect(pinnedThread('cobalt'), findsOneWidget);
    expect(pinnedBadge('cobalt'), findsOneWidget);

    await selectChatAction(tester, pinnedThread('cobalt'), 'Удалить');
    await tester.tap(
      find.descendant(of: confirmation, matching: find.text('Удалить')),
    );
    await tester.pumpAndSettle();
    expect(thread('cobalt'), findsNothing);
    expect(pinnedThread('cobalt'), findsNothing);
    await selectFilter(tester, 'Непрочитанные');
    expect(find.text('Непрочитанные · 8'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await openChats(tester);
    expectThreads(tester, _regularIds);
    expect(pinnedThread('cobalt'), findsNothing);
    expect(pinnedThread('headlight'), findsOneWidget);
  });

  testWidgets('listing filters combine with search and can be cleared', (
    tester,
  ) async {
    await openChats(tester);
    await selectFilter(tester, 'Автотранспорт');
    expectThreads(tester, ['cobalt-white', 'kia-k5', 'kia-black']);
    expect(
      tester.getRect(filterMenu).top,
      greaterThan(tester.getRect(pinnedThread('cobalt')).bottom),
    );

    await selectFilter(tester, 'Запчасти');
    expectThreads(tester, [
      'oil-filter',
      'gentra-headlight',
      'wheels',
      'brake-pads',
    ]);
    expect(
      tester.getRect(filterMenu).top,
      greaterThan(tester.getRect(pinnedThread('headlight')).bottom),
    );
    await tester.enterText(search, 'Cobalt');
    await tester.pumpAndSettle();
    expectThreads(tester, ['brake-pads']);

    await selectFilter(tester, 'Все');
    expectThreads(tester, ['cobalt', 'cobalt-white', 'brake-pads']);
  });

  testWidgets('filter menu aligns with the trigger and marks the active row', (
    tester,
  ) async {
    await openChats(tester);
    final trigger = tester.getRect(filterMenu);
    await tester.tap(filterMenu);
    await tester.pumpAndSettle();

    final iconsByLabel = {
      'Все': Icons.format_list_bulleted_rounded,
      'Непрочитанные': Icons.mark_email_unread_outlined,
      'Автотранспорт': Icons.directions_car_outlined,
      'Запчасти': Icons.build_outlined,
    };
    for (final entry in iconsByLabel.entries) {
      final row = filterOption(entry.key);
      expect(row, findsOneWidget);
      expect(tester.getRect(row).width, trigger.width);
      expect(
        find.descendant(of: row, matching: find.byIcon(entry.value)),
        findsOneWidget,
      );
    }
    final all = filterOption('Все');
    final check = find.descendant(
      of: all,
      matching: find.byIcon(Icons.check_rounded),
    );
    expect(tester.getRect(all).top, greaterThan(trigger.bottom));
    expect(
      tester.getCenter(check).dx,
      greaterThan(
        tester
            .getCenter(find.descendant(of: all, matching: find.text('Все')))
            .dx,
      ),
    );
    await tester.tap(filterOption('Запчасти'));
    await tester.pumpAndSettle();
    expect(find.text('Запчасти'), findsOneWidget);

    tester.view.physicalSize = const Size(320, 568);
    await tester.pumpAndSettle();
    await tester.tap(filterMenu);
    await tester.pumpAndSettle();
    final lastRow = tester.getRect(filterOption('Запчасти'));
    expect(lastRow.width, tester.getRect(filterMenu).width);
    expect(lastRow.bottom, lessThanOrEqualTo(568));
    await tester.tap(filterOption('Все'));
    await tester.pumpAndSettle();
    expectThreads(tester, _regularIds);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'sending updates the conversation and inbox without blank sends',
    (tester) async {
      await openChats(tester);
      await tester.tap(pinnedThread('cobalt'));
      await tester.pumpAndSettle();
      expect(tester.widget<IconButton>(send).onPressed, isNull);

      await tester.enterText(composer, '   ');
      await tester.pumpAndSettle();
      expect(tester.widget<IconButton>(send).onPressed, isNull);

      const message = 'Bugun soat 16:00 da kelaman.';
      await tester.enterText(composer, message);
      await tester.pumpAndSettle();
      await tester.tap(send);
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(find.text(message), findsOneWidget);
      expect(tester.widget<TextField>(composer).controller!.text, isEmpty);
      expect(tester.widget<IconButton>(send).onPressed, isNull);

      await goBack(tester);
      expect(
        find.descendant(
          of: pinnedThread('cobalt'),
          matching: find.text(message),
        ),
        findsOneWidget,
      );
      expect(thread('cobalt'), findsNothing);
      await tester.tap(pinnedThread('cobalt'));
      await tester.pumpAndSettle();
      expect(find.text(message), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'inbox follows the saved language and translates when it changes',
    (tester) async {
      final settings = await openChats(tester, language: 'uz');
      expect(find.text('Xabarlarni qidirish'), findsOneWidget);
      expect(find.text('Mahkamlangan'), findsOneWidget);
      expect(find.text('Barchasi'), findsOneWidget);
      expect(
        find.descendant(
          of: pinnedThread('headlight'),
          matching: find.text('Gentra farasi'),
        ),
        findsOneWidget,
      );

      await settings.select(AppLanguage.english);
      await tester.pumpAndSettle();
      expect(find.text('Search messages'), findsOneWidget);
      expect(find.text('Pinned'), findsOneWidget);
      expect(find.text('All'), findsOneWidget);
      expect(
        find.descendant(
          of: pinnedThread('headlight'),
          matching: find.text('Gentra headlight'),
        ),
        findsOneWidget,
      );
      expect(find.text('365 000 000 UZS'), findsOneWidget);
      await tester.enterText(search, 'address');
      await tester.pumpAndSettle();
      expectThreads(tester, ['kia-k5']);
      await tester.tap(thread('kia-k5'));
      await tester.pumpAndSettle();
      expect(find.text('Write a message…'), findsOneWidget);
      expect(find.text('Please send me the address.'), findsOneWidget);
      expect(find.byTooltip('Back'), findsOneWidget);
    },
  );

  testWidgets('inbox and message composer fit a small phone with a keyboard', (
    tester,
  ) async {
    await openChats(tester, size: const Size(320, 568));
    expect(tester.takeException(), isNull);
    await tester.tap(pinnedThread('cobalt'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.tap(composer);
    const message =
        'Хорошо, спасибо!\nБуду сегодня.\nОколо 16:00.\nДо встречи!';
    await tester.enterText(composer, message);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getBottomRight(composer).dy, lessThanOrEqualTo(268));
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(find.text(message), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
