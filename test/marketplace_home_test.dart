import 'dart:convert';

import 'package:avto_market/data/public_cache.dart';
import 'package:avto_market/filters/market_filters.dart';
import 'package:avto_market/home/marketplace_home.dart';
import 'package:avto_market/l10n/app_language.dart';
import 'package:avto_market/marketplace_api.dart';
import 'package:avto_market/settings/language_controller.dart';
import 'package:avto_market/widgets/category_switch.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'marketplace_cache_test.dart' show MemoryPublicStore;

void main() {
  late MarketplaceApi api;
  late LanguageController language;
  late List<Uri> requests;
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    requests = [];
    language = LanguageController(DeviceLanguageStore())
      ..language = AppLanguage.russian;
    api = MarketplaceApi(
      cache: PublicCache(store: MemoryPublicStore()),
      client: MockClient((request) async {
        requests.add(request.url);
        final parts = request.url.queryParameters['section'] == 'parts';
        return http.Response(
          jsonEncode({
            'data': [
              for (var i = 1; i <= 6; i++)
                {
                  'id': i,
                  'section': parts ? 'parts' : 'cars',
                  'condition':
                      request.url.queryParameters['condition'] ?? 'new',
                  'title': '${parts ? 'Brake pads' : 'Chevrolet Cobalt'} $i',
                  'price': '155000000',
                  'currency': 'UZS',
                  'images': [],
                },
            ],
            'meta': {'current_page': 1, 'last_page': 2},
          }),
          200,
        );
      }),
    );
  });
  tearDown(() {
    language.dispose();
    api.close();
  });

  Widget page(Widget child, {double scale = 1}) => LanguageScope(
    controller: language,
    child: MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(
        body: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    ),
  );

  testWidgets(
    'new and used are distinct queries and collection retains the condition',
    (tester) async {
      var filters = const MarketFilters(category: MarketCategory.parts);
      HomeCollection? opened;
      await tester.pumpWidget(
        page(
          StatefulBuilder(
            builder: (context, update) => MarketplaceHomeSection(
              api: api,
              filters: filters,
              onConditionChanged: (condition) => update(
                () => filters = filters.copyWith(
                  parts: filters.parts.copyWith(condition: condition),
                ),
              ),
              onBrowse: (collection) => opened = collection,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(requests.last.queryParameters['condition'], 'new');
      expect(find.byKey(const ValueKey('home-shortcut-leasing')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('home-condition-used')));
      await tester.pumpAndSettle();
      expect(requests.last.queryParameters['condition'], 'used');
      expect(requests.length, 2);
      await tester.tap(find.byKey(const ValueKey('home-shortcut-brakes')));
      expect(opened!.filters.parts.condition, ItemCondition.used);
      expect(opened!.query['part_category'], 'brakes');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('both home layouts tolerate a narrow screen and enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final category in MarketCategory.values) {
      await tester.pumpWidget(
        page(
          MarketplaceHomeSection(
            key: ValueKey(category),
            api: api,
            filters: MarketFilters(category: category),
          ),
          scale: 1.7,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final scroll = find.byType(CustomScrollView);
      for (var i = 0; i < 4; i++) {
        await tester.drag(scroll, const Offset(0, -300));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    }
  });
}
