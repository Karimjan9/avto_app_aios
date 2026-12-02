import 'dart:convert';

import 'package:avto_market/profile/profile_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _ReadState {
  _ReadState(this.raw);
  String raw;
  int failingReads = 2;
  int writes = 0;
}

class _TransientReadPreferences extends SharedPreferencesAsync {
  _TransientReadPreferences(String raw) : _state = _ReadState(raw);

  final _ReadState _state;
  String get raw => _state.raw;
  int get writes => _state.writes;

  @override
  Future<String?> getString(String key) async {
    if (_state.failingReads > 0) {
      _state.failingReads--;
      throw StateError('Temporary read failure');
    }
    return raw;
  }

  @override
  Future<void> setString(String key, String value) async {
    _state.writes++;
    _state.raw = value;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'failed profile reads block writes until recovery preserves saved data',
    () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final original = jsonEncode({
        'version': 1,
        'name': 'Madina Aliyeva',
        'notifications': false,
        'drafts': [
          {'id': 'stored-draft', 'title': 'Cobalt disklar', 'price': 4500000},
        ],
      });
      final preferences = _TransientReadPreferences(original);
      final controller = ProfileController(preferences: preferences);
      addTearDown(controller.dispose);

      await controller.load();
      expect(controller.failed, isTrue);

      // The first edit retries the read, and leaves storage untouched if it fails.
      expect(await controller.setNotifications(true), isFalse);
      expect(preferences.writes, 0);
      expect(preferences.raw, original);
      expect(controller.failed, isTrue);

      // Once reads recover, the edit keeps the existing name and local draft.
      expect(await controller.setNotifications(true), isTrue);
      expect(preferences.writes, 1);
      expect(controller.name, 'Madina Aliyeva');
      expect(controller.notificationsEnabled, isTrue);
      expect(controller.listingsCount, 7);
      final saved = jsonDecode(preferences.raw) as Map<String, dynamic>;
      expect(saved['name'], 'Madina Aliyeva');
      expect(saved['notifications'], isTrue);
      expect(saved['drafts'], [
        {'id': 'stored-draft', 'title': 'Cobalt disklar', 'price': 4500000},
      ]);
    },
  );
}
