import 'package:avto_market/main.dart';
import 'package:avto_market/l10n/app_language.dart';
import 'package:avto_market/settings/language_controller.dart';
import 'package:avto_market/widgets/chat_unread_badge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

const _threadIds = [
  'cobalt',
  'headlight',
  'cobalt-white',
  'kia-k5',
  'oil-filter',
  'gentra-headlight',
  'wheels',
  'brake-pads',
  'kia-black',
];
const _unreadIds = [
  'cobalt',
  'headlight',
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
    expectThreads(tester, _threadIds);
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
    expectThreads(tester, _threadIds);
    expect(tester.takeException(), isNull);
  });

  testWidgets('inbox styles the title, latest message and unread count', (
    tester,
  ) async {
    await openChats(tester);
    expectThreads(tester, _threadIds);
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
    final mountedUnread = _unreadIds.where(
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
    for (final id in ['cobalt', 'headlight']) {
      final counter = pinnedBadge(id);
      expect(
        find.descendant(of: pinnedThread(id), matching: counter),
        findsOneWidget,
      );
      expect(
        tester.widget<ChatUnreadBadge>(counter).count,
        tester.widget<ChatUnreadBadge>(unreadBadge(id)).count,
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
      expectThreads(tester, _unreadIds);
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
      expectThreads(tester, _unreadIds.where((id) => id != 'cobalt'));
      expect(find.text('Непрочитанные · 8'), findsOneWidget);

      await tester.tap(thread('kia-k5'));
      await tester.pumpAndSettle();
      await goBack(tester);
      expectThreads(
        tester,
        _unreadIds.where((id) => id != 'cobalt' && id != 'kia-k5'),
      );
      expect(find.text('Непрочитанные · 7'), findsOneWidget);

      await selectFilter(tester, 'Все');
      expectThreads(tester, _threadIds);
      expect(unreadBadge('cobalt'), findsNothing);
      expect(pinnedBadge('cobalt'), findsNothing);
      expect(unreadBadge('kia-k5'), findsNothing);
    },
  );

  testWidgets('pinning and unpinning keep the conversation and unread counts', (
    tester,
  ) async {
    await openChats(tester);
    const id = 'cobalt-white';
    expect(pinnedThread(id), findsNothing);

    await selectChatAction(tester, thread(id), 'Закрепить');
    expect(pinnedThread(id).hitTestable(), findsOneWidget);
    expect(
      tester.getRect(pinnedThread(id)).left,
      lessThan(tester.getRect(pinnedThread('cobalt')).left),
    );
    expect(tester.widget<ChatUnreadBadge>(pinnedBadge(id)).count, 2);
    expect(tester.widget<ChatUnreadBadge>(unreadBadge(id)).count, 2);
    expect(
      find.descendant(
        of: thread(id),
        matching: find.byIcon(Icons.push_pin_rounded),
      ),
      findsOneWidget,
    );
    expect(pinnedThread('headlight').hitTestable(), findsNothing);
    await tester.drag(pinnedThread('cobalt'), const Offset(-170, 0));
    await tester.pumpAndSettle();
    expect(pinnedThread('headlight').hitTestable(), findsOneWidget);
    await tester.drag(pinnedThread('cobalt'), const Offset(170, 0));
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
    await selectChatAction(tester, thread('headlight'), 'Открепить');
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

  testWidgets('long press shows colored actions and opens chat details', (
    tester,
  ) async {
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
      'Подробности',
    ]);
    expect(
      buttons.map((row) => (row.leading! as CircleAvatar).backgroundColor),
      [
        const Color(0xFFFCEDDA),
        const Color(0xFFFBE2E5),
        const Color(0xFFDFEAFF),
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

    await tester.tap(find.widgetWithText(ListTile, 'Подробности'));
    await tester.pumpAndSettle();
    final details = find.byType(BottomSheet);
    expect(
      find.descendant(of: details, matching: find.text('132 000 000 сум')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: details, matching: find.text('Jasur')),
      findsOneWidget,
    );
    final unread = tester.widget<ListTile>(
      find.widgetWithText(ListTile, 'Непрочитанные'),
    );
    expect((unread.trailing! as Text).data, '2');
    await tester.tap(find.text('Открыть чат'));
    await tester.pumpAndSettle();
    expect(composer, findsOneWidget);
    await goBack(tester);
    expect(unreadBadge('cobalt-white'), findsNothing);
    expect(tester.takeException(), isNull);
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
    expect(thread('cobalt'), findsOneWidget);
    expect(pinnedBadge('cobalt'), findsOneWidget);

    await selectChatAction(tester, thread('cobalt'), 'Удалить');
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
    expectThreads(tester, _threadIds.where((id) => id != 'cobalt'));
    expect(pinnedThread('cobalt'), findsNothing);
    expect(pinnedThread('headlight'), findsOneWidget);
  });

  testWidgets('listing filters combine with search and can be cleared', (
    tester,
  ) async {
    await openChats(tester);
    await selectFilter(tester, 'Автотранспорт');
    expectThreads(tester, ['cobalt', 'cobalt-white', 'kia-k5', 'kia-black']);
    expect(
      tester.getRect(filterMenu).top,
      greaterThan(tester.getRect(pinnedThread('cobalt')).bottom),
    );

    await selectFilter(tester, 'Запчасти');
    expectThreads(tester, [
      'headlight',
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
    expectThreads(tester, _threadIds);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'sending updates the conversation and inbox without blank sends',
    (tester) async {
      await openChats(tester);
      await tester.tap(thread('cobalt'));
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
        find.descendant(of: thread('cobalt'), matching: find.text(message)),
        findsOneWidget,
      );
      await tester.tap(thread('cobalt'));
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
          of: thread('headlight'),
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
          of: thread('headlight'),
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
    await tester.tap(thread('cobalt'));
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
