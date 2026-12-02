import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_language.dart';

abstract interface class LanguageStore {
  Future<String?> readCode();
  Future<void> writeCode(String code);
}

class DeviceLanguageStore implements LanguageStore {
  DeviceLanguageStore({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const languageKey = 'app_language';
  final SharedPreferencesAsync _preferences;

  @override
  Future<String?> readCode() => _preferences.getString(languageKey);

  @override
  Future<void> writeCode(String code) =>
      _preferences.setString(languageKey, code);
}

class LanguageController extends ChangeNotifier {
  LanguageController(this._store);

  final LanguageStore _store;
  AppLanguage? language;
  bool loaded = false;
  bool loading = false;
  bool saving = false;
  bool loadFailed = false;
  bool _disposed = false;

  Future<void> load() async {
    if (loading) return;
    loading = true;
    loadFailed = false;
    _emit();
    try {
      language = AppLanguage.fromCode(await _store.readCode());
      loaded = true;
    } catch (_) {
      loadFailed = true;
    } finally {
      loading = false;
      _emit();
    }
  }

  Future<bool> select(AppLanguage value) async {
    if (saving) return false;
    if (value == language) return true;
    saving = true;
    _emit();
    try {
      await _store.writeCode(value.code);
      language = value;
      return true;
    } catch (_) {
      return false;
    } finally {
      saving = false;
      _emit();
    }
  }

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class LanguageScope extends InheritedNotifier<LanguageController> {
  const LanguageScope({
    super.key,
    required LanguageController controller,
    required super.child,
  }) : super(notifier: controller);

  static LanguageController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LanguageScope>()!.notifier!;
}
