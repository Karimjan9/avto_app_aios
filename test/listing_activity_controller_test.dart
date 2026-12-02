import 'dart:async';
import 'dart:convert';

import 'package:avto_market/home/listing_activity_controller.dart';
import 'package:avto_market/marketplace_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

Listing listing(int id, {String? title, String section = 'parts'}) =>
    Listing.fromJson({
      'id': id,
      'title': title ?? 'Listing $id',
      'price': '240000.00',
      'currency': 'UZS',
      'section': section,
      'city': 'Ташкент',
      'description': 'Seller description',
      'images': [
        {'thumbnail_url': '/storage/$id.jpg'},
      ],
    }, Uri.parse('https://market.test/api/v1/'));

class _DelayedPreferences extends SharedPreferencesAsync {
  final read = Completer<String?>();
  final firstWrite = Completer<void>();
  final values = <String>[];
  final _counts = <String, int>{'active': 0, 'maximum': 0};
  int get activeWrites => _counts['active']!;
  int get maxConcurrentWrites => _counts['maximum']!;

  @override
  Future<String?> getString(String key) => read.future;

  @override
  Future<void> setString(String key, String value) async {
    _counts['active'] = activeWrites + 1;
    if (activeWrites > maxConcurrentWrites) _counts['maximum'] = activeWrites;
    if (values.isEmpty) await firstWrite.future;
    values.add(value);
    _counts['active'] = activeWrites - 1;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  test('new visitor has no invented recently viewed listings', () async {
    final activity = ListingActivityController();
    addTearDown(activity.dispose);
    await activity.load();
    expect(activity.recent, isEmpty);
    expect(() => activity.recent.add(listing(1)), throwsUnsupportedError);
  });

  test(
    'reopening moves updated listing first and persists real metadata',
    () async {
      final activity = ListingActivityController();
      addTearDown(activity.dispose);
      await activity.record(listing(1));
      await activity.record(listing(2));
      await activity.record(
        listing(1, title: 'Updated listing', section: 'cars'),
      );
      await activity.flush();

      final restored = ListingActivityController();
      addTearDown(restored.dispose);
      await restored.load();
      expect(restored.recent.map((item) => item.id), [1, 2]);
      final item = restored.recent.first;
      expect(item.title, 'Updated listing');
      expect(item.section, 'cars');
      expect(item.imageUrl, 'https://market.test/storage/1.jpg');
      expect(item.price, '240000.00');
      expect(item.currency, 'UZS');
      expect(item.city, 'Ташкент');
      expect(item.description, 'Seller description');
    },
  );

  test('history stays bounded and invalid identities are ignored', () async {
    final activity = ListingActivityController();
    addTearDown(activity.dispose);
    await Future.wait([
      for (var id = 1; id <= 25; id++) activity.record(listing(id)),
    ]);
    await activity.record(listing(0));
    await activity.record(listing(26, title: '  '));
    expect(activity.recent.length, ListingActivityController.maxEntries);
    expect(activity.recent.first.id, 25);
    expect(activity.recent.last.id, 6);
    final restored = ListingActivityController();
    addTearDown(restored.dispose);
    await restored.load();
    expect(
      restored.recent.map((item) => item.id),
      activity.recent.map((item) => item.id),
    );
  });

  test(
    'corrupt entries do not discard valid neighbors or duplicate identities',
    () async {
      final preferences = SharedPreferencesAsync();
      await preferences.setString(
        ListingActivityController.storageKey,
        jsonEncode({
          'version': 1,
          'entries': [
            null,
            {'id': 'bad'},
            listing(2).toJson(),
            {...listing(3).toJson(), 'price': -1},
            listing(2, title: 'Older duplicate').toJson(),
            listing(0).toJson(),
            {...listing(4).toJson(), 'title': 123},
            listing(1).toJson(),
          ],
        }),
      );
      final activity = ListingActivityController();
      addTearDown(activity.dispose);
      await activity.load();
      expect(activity.recent.map((item) => item.id), [2, 1]);
      expect(activity.recent.first.title, 'Listing 2');

      await preferences.setString(
        ListingActivityController.storageKey,
        '{broken',
      );
      final corrupted = ListingActivityController();
      addTearDown(corrupted.dispose);
      await corrupted.load();
      expect(corrupted.recent, isEmpty);
    },
  );

  test(
    'opens during restore preserve history and serialize delayed writes',
    () async {
      final preferences = _DelayedPreferences();
      final activity = ListingActivityController(preferences: preferences);
      addTearDown(activity.dispose);
      final loading = activity.load();
      final first = activity.record(listing(2));
      final second = activity.record(listing(3));
      final flushed = activity.flush();
      preferences.read.complete(
        jsonEncode({
          'version': 1,
          'entries': [listing(1).toJson()],
        }),
      );
      await loading;
      await Future<void>.delayed(Duration.zero);
      expect(preferences.activeWrites, 1);
      preferences.firstWrite.complete();
      await Future.wait([first, second, flushed]);
      expect(activity.recent.map((item) => item.id), [3, 2, 1]);
      expect(preferences.maxConcurrentWrites, 1);
      final stored = jsonDecode(preferences.values.last) as Map;
      expect((stored['entries'] as List).map((item) => item['id']), [3, 2, 1]);
    },
  );

  test(
    'accepted views finish saving after disposal without notifying listeners',
    () async {
      final preferences = _DelayedPreferences();
      final activity = ListingActivityController(preferences: preferences);
      var notifications = 0;
      activity.addListener(() => notifications++);
      final pending = activity.record(listing(1));
      activity.dispose();
      preferences.read.complete(null);
      preferences.firstWrite.complete();
      await pending;
      expect(notifications, 0);
      expect(preferences.values, hasLength(1));
      await activity.record(listing(2));
      expect(preferences.values, hasLength(1));
    },
  );
}
