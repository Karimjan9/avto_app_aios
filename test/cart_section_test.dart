import 'dart:io';
import 'dart:ui' as ui;

import 'package:avto_market/l10n/app_language.dart';
import 'package:avto_market/main.dart';
import 'package:avto_market/screens/cart_section.dart';
import 'package:avto_market/settings/language_controller.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final boundaryKey = GlobalKey();
  const screenshotDirectory = String.fromEnvironment('CART_SCREENSHOT_DIR');

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  Future<LanguageController> openCart(
    WidgetTester tester, {
    Size size = const Size(393, 852),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await DeviceLanguageStore().writeCode('ru');
    final settings = LanguageController(DeviceLanguageStore());
    addTearDown(settings.dispose);
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: MainApp(languageController: settings),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Корзина'));
    await tester.pumpAndSettle();
    return settings;
  }

  Finder key(String name) => find.byKey(ValueKey(name));
  Future<void> tap(WidgetTester tester, String name) async {
    await tester.ensureVisible(key(name));
    await tester.tap(key(name));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'seller groups, quantities, selection, save, restore and undo work',
    (tester) async {
      await openCart(tester);
      expect(find.byType(CartSection), findsOneWidget);
      expect(find.text('AutoParts Tashkent'), findsOneWidget);
      expect(tester.widget<Text>(key('cart-subtotal')).data, '1 255 000 сум');
      await tap(tester, 'cart-plus-brake-pads');
      expect(tester.widget<Text>(key('cart-subtotal')).data, '1 575 000 сум');
      expect(key('cart-plus-headlight'), findsNothing);
      await tap(tester, 'cart-seller-autoparts');
      expect(tester.widget<Text>(key('cart-subtotal')).data, '850 000 сум');
      await tap(tester, 'cart-select-all');
      expect(tester.widget<Text>(key('cart-subtotal')).data, '1 575 000 сум');
      await tap(tester, 'cart-save-brake-pads');
      expect(tester.widget<Text>(key('cart-subtotal')).data, '935 000 сум');
      await tap(tester, 'cart-restore-brake-pads');
      expect(tester.widget<Text>(key('cart-subtotal')).data, '1 575 000 сум');
      await tap(tester, 'cart-remove-brake-pads');
      expect(tester.widget<Text>(key('cart-subtotal')).data, '935 000 сум');
      await tester.tap(find.text('Отменить'));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(key('cart-subtotal')).data, '1 575 000 сум');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'vehicle prices stay outside checkout and navigation preserves changes',
    (tester) async {
      await openCart(tester);
      await tap(tester, 'cart-plus-brake-pads');
      await tap(tester, 'cart-tab-cars');
      expect(find.text('125 000 000 сум'), findsOneWidget);
      expect(key('cart-checkout'), findsNothing);
      await tester.tap(find.widgetWithText(TextButton, 'Главная'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Корзина'));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(key('cart-subtotal')).data, '1 575 000 сум');
      await tap(tester, 'cart-select-all');
      expect(
        tester.widget<FilledButton>(key('cart-checkout')).onPressed,
        isNull,
      );
    },
  );

  testWidgets(
    'review contains selected parts only and preserves cart on return',
    (tester) async {
      await openCart(tester);
      await tap(tester, 'cart-select-brake-pads');
      await tap(tester, 'cart-checkout');
      expect(find.byType(CartReviewPage), findsOneWidget);
      expect(key('cart-review-item-brake-pads'), findsNothing);
      expect(key('cart-review-item-oil-filter'), findsOneWidget);
      expect(key('cart-review-item-headlight'), findsOneWidget);
      expect(
        tester.widget<Text>(key('cart-review-subtotal')).data,
        '935 000 сум',
      );
      expect(find.text('125 000 000 сум'), findsNothing);
      await tester.tap(find.byTooltip('Назад'));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(key('cart-subtotal')).data, '935 000 сум');
    },
  );

  testWidgets('private seller chat retains the actual listing and seller', (
    tester,
  ) async {
    await openCart(tester);
    await tap(tester, 'cart-seller-chat-aziz');
    expect(find.text('Aziz'), findsOneWidget);
    expect(find.text('Фара Gentra'), findsOneWidget);
    await tester.enterText(key('message-input'), 'Фара ещё в наличии?');
    await tester.pumpAndSettle();
    await tester.tap(key('send-message'));
    await tester.pumpAndSettle();
    expect(find.text('Фара ещё в наличии?'), findsOneWidget);
    await tester.tap(find.byTooltip('Назад'));
    await tester.pumpAndSettle();
    await tap(tester, 'cart-seller-chat-aziz');
    expect(find.text('Фара ещё в наличии?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cart follows Uzbek and English language changes', (
    tester,
  ) async {
    final language = await openCart(tester);
    await language.select(AppLanguage.uzbek);
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(key('cart-subtotal')).data, '1 255 000 so‘m');
    expect(find.text('Rasmiylashtirish'), findsOneWidget);
    await language.select(AppLanguage.english);
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(key('cart-subtotal')).data, '1 255 000 UZS');
    expect(find.text('Review order'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final size in [
    const Size(320, 568),
    const Size(393, 852),
    const Size(440, 956),
    const Size(568, 320),
  ]) {
    testWidgets('cart and review fit ${size.width}px at 1.6 text scale', (
      tester,
    ) async {
      await openCart(tester, size: size, textScale: 1.6);
      expect(tester.takeException(), isNull);
      await tap(tester, 'cart-saved-cars');
      expect(tester.takeException(), isNull);
      await tap(tester, 'cart-tab-parts');
      await tap(tester, 'cart-checkout');
      expect(tester.takeException(), isNull);
      expect(find.byType(CartReviewPage), findsOneWidget);
    });
  }

  if (screenshotDirectory.isNotEmpty) {
    testWidgets('capture implemented cart for visual review', (tester) async {
      final flutterRoot =
          Platform.environment['FLUTTER_ROOT'] ??
          'C:/x_programs/avto-toolchain/flutter';
      final font = FontLoader('Roboto');
      final fontBytes = await tester.runAsync(
        () => File(
          '$flutterRoot/bin/cache/artifacts/material_fonts/roboto-regular.ttf',
        ).readAsBytes(),
      );
      font.addFont(Future.value(ByteData.sublistView(fontBytes!)));
      await font.load();
      final icon = Icons.add_rounded;
      final iconFamily = icon.fontPackage == null
          ? icon.fontFamily!
          : 'packages/${icon.fontPackage}/${icon.fontFamily}';
      final iconFont = FontLoader(iconFamily);
      final iconBytes = await tester.runAsync(
        () => File(
          '$flutterRoot/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
        ).readAsBytes(),
      );
      iconFont.addFont(Future.value(ByteData.sublistView(iconBytes!)));
      await iconFont.load();
      await openCart(tester, size: const Size(440, 956));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)),
      );
      await tester.pumpAndSettle();
      final boundary =
          boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await Directory(screenshotDirectory).create(recursive: true);
        await File('$screenshotDirectory/implementation-ru.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
      expect(tester.takeException(), isNull);
    });
  }
}
