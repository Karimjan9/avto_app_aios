import 'package:avto_market/main.dart';
import 'package:avto_market/l10n/app_language.dart';
import 'package:avto_market/settings/language_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

const _threadIds = ['cobalt', 'headlight', 'kia-k5', 'wheels', 'brake-pads'];

Finder thread(String id) => find.byKey(ValueKey('chat-$id'));
Finder get search => find.byKey(const ValueKey('chat-search'));
Finder get unread => find.byKey(const ValueKey('chat-unread'));
Finder get composer => find.byKey(const ValueKey('message-input'));
Finder get send => find.byKey(const ValueKey('send-message'));

void expectThreads(Iterable<String> expected) {
  final ids = expected.toSet();
  for (final id in _threadIds) {
    expect(thread(id), ids.contains(id) ? findsOneWidget : findsNothing);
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

  Future<void> filter(WidgetTester tester, String value) async {
    await tester.tap(find.byKey(ValueKey('chat-filter-$value')));
    await tester.pumpAndSettle();
  }

  Future<void> goBack(WidgetTester tester, {String tooltip = 'Назад'}) async {
    await tester.tap(find.byTooltip(tooltip));
    await tester.pumpAndSettle();
  }

  testWidgets('inbox searches products, sellers and message previews', (
    tester,
  ) async {
    await openChats(tester);
    expectThreads(_threadIds);
    expect(find.text('125 000 000 сум'), findsOneWidget);

    await tester.enterText(search, 'AutoParts');
    await tester.pumpAndSettle();
    expectThreads(['headlight', 'brake-pads']);

    await tester.enterText(search, 'kia');
    await tester.pumpAndSettle();
    expectThreads(['kia-k5']);

    await tester.enterText(search, 'адрес');
    await tester.pumpAndSettle();
    expectThreads(['kia-k5']);

    await tester.enterText(search, 'несуществующий товар');
    await tester.pumpAndSettle();
    expectThreads([]);
    expect(find.text('Чаты не найдены'), findsOneWidget);

    await tester.enterText(search, '');
    await tester.pumpAndSettle();
    expectThreads(_threadIds);
    expect(tester.takeException(), isNull);
  });

  testWidgets('purchase and sale filters combine with the search query', (
    tester,
  ) async {
    await openChats(tester);
    await filter(tester, 'purchases');
    expectThreads(['cobalt', 'headlight', 'brake-pads']);
    await filter(tester, 'sales');
    expectThreads(['kia-k5', 'wheels']);

    await tester.enterText(search, 'Cobalt');
    await tester.pumpAndSettle();
    expectThreads([]);
    await filter(tester, 'purchases');
    expectThreads(['cobalt', 'brake-pads']);
    await tester.enterText(search, '');
    await filter(tester, 'all');
    expectThreads(_threadIds);
  });

  testWidgets(
    'opening a conversation marks it read and updates unread filter',
    (tester) async {
      await openChats(tester);
      expect(
        find.descendant(of: unread, matching: find.textContaining('3')),
        findsOneWidget,
      );
      await tester.ensureVisible(unread);
      await tester.tap(unread);
      await tester.pumpAndSettle();
      expectThreads(['cobalt', 'headlight']);
      await tester.tap(thread('cobalt'));
      await tester.pumpAndSettle();
      expect(composer, findsOneWidget);
      expect(find.text('Да, можно посмотреть сегодня.'), findsOneWidget);
      await goBack(tester);
      expectThreads(['headlight']);
      expect(
        find.descendant(of: unread, matching: find.textContaining('1')),
        findsOneWidget,
      );

      await tester.ensureVisible(unread);
      await tester.tap(unread);
      await tester.pumpAndSettle();
      expectThreads(_threadIds);
      expect(
        find.descendant(of: thread('cobalt'), matching: find.text('2')),
        findsNothing,
      );
    },
  );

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
      expect(find.text('Mahsulot, sotuvchi yoki xabar'), findsOneWidget);
      expect(find.text('Xaridlar'), findsOneWidget);
      expect(find.text('Gentra farasi'), findsOneWidget);

      await settings.select(AppLanguage.english);
      await tester.pumpAndSettle();
      expect(find.text('Item, seller or message'), findsOneWidget);
      expect(find.text('Purchases'), findsOneWidget);
      expect(find.text('Gentra headlight'), findsOneWidget);
      expect(find.text('125 000 000 UZS'), findsOneWidget);
      await tester.enterText(search, 'address');
      await tester.pumpAndSettle();
      expectThreads(['kia-k5']);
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
