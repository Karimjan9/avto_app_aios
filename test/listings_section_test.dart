import 'dart:async';
import 'dart:convert';

import 'package:avto_market/data/public_cache.dart';
import 'package:avto_market/filters/market_filters.dart';
import 'package:avto_market/l10n/app_language.dart';
import 'package:avto_market/marketplace_api.dart';
import 'package:avto_market/screens/listings_section.dart';
import 'package:avto_market/settings/language_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'marketplace_cache_test.dart' show MemoryPublicStore, listingPage;

http.Response response(int id, {int page = 1}) {
  final data = listingPage(id);
  data['data'][0]['images'] = [];
  data['meta']['current_page'] = page;
  return http.Response(jsonEncode(data), 200);
}

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );
  testWidgets(
    'search is debounced and late responses cannot replace new results',
    (tester) async {
      final requests = <String, Completer<http.Response>>{};
      final cache = PublicCache(store: MemoryPublicStore());
      final api = MarketplaceApi(
        cache: cache,
        client: MockClient((request) {
          return (requests[request.url.queryParameters['q'] ?? ''] =
                  Completer<http.Response>())
              .future;
        }),
      );
      final settings = LanguageController(DeviceLanguageStore())
        ..language = AppLanguage.english;
      addTearDown(settings.dispose);
      addTearDown(api.close);
      Widget page(String search) => LanguageScope(
        controller: settings,
        child: MaterialApp(
          home: Scaffold(
            body: ListingsSection(
              api: api,
              filters: const MarketFilters(),
              search: search,
            ),
          ),
        ),
      );

      await tester.pumpWidget(page('old'));
      await tester.pump();
      expect(requests.keys, ['old']);
      await tester.pumpWidget(page('n'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpWidget(page('new'));
      await tester.pump(const Duration(milliseconds: 299));
      expect(requests.keys, ['old']);
      await tester.pump(const Duration(milliseconds: 1));
      requests['new']!.complete(response(2));
      await tester.pump();
      await tester.pump();
      expect(find.text('Car 2'), findsOneWidget);
      requests['old']!.complete(response(1));
      await tester.pump();
      await tester.pump();
      expect(find.text('Car 2'), findsOneWidget);
      expect(find.text('Car 1'), findsNothing);
      await cache.flush();
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('pagination appends results and failure retains previous page', (
    tester,
  ) async {
    var failPageTwo = true;
    final cache = PublicCache(store: MemoryPublicStore());
    final api = MarketplaceApi(
      cache: cache,
      client: MockClient((request) async {
        final page = int.parse(request.url.queryParameters['page']!);
        if (page == 2 && failPageTwo) return http.Response('{}', 503);
        return response(page, page: page);
      }),
    );
    final settings = LanguageController(DeviceLanguageStore())
      ..language = AppLanguage.english;
    addTearDown(settings.dispose);
    addTearDown(api.close);
    await tester.pumpWidget(
      LanguageScope(
        controller: settings,
        child: MaterialApp(
          home: Scaffold(
            body: ListingsSection(api: api, filters: const MarketFilters()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Car 1'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Load more'), 220);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Load more'));
    await tester.pumpAndSettle();
    expect(find.text('Car 1'), findsOneWidget);
    expect(find.text('Could not load listings.'), findsOneWidget);
    failPageTwo = false;
    await tester.ensureVisible(find.text('Try again'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Car 1'), findsOneWidget);
    expect(find.text('Car 2'), findsOneWidget);
    expect(find.text('Load more'), findsNothing);
    await cache.flush();
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
