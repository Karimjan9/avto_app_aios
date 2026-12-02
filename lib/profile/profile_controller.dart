import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';

enum ProfileActivity { listings, purchases, favorites, savedSearches }

@immutable
class ProfileItem {
  const ProfileItem({
    required this.id,
    this.title,
    this.customTitle,
    this.price,
    this.image,
    this.isDraft = false,
  });

  final String id;
  final AppText? title;
  final String? customTitle;
  final int? price;
  final String? image;
  final bool isDraft;

  String label(AppLanguage language) =>
      customTitle ?? title!.inLanguage(language);
}

class ProfileController extends ChangeNotifier {
  ProfileController({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const storageKey = 'marketplace_profile_v1';
  final SharedPreferencesAsync _preferences;
  String name = 'Aziz Karimov';
  bool notificationsEnabled = true;
  bool loading = false;
  bool loaded = false;
  bool saving = false;
  bool failed = false;
  bool _disposed = false;
  bool _readFailed = false;
  Future<void>? _loadFuture;
  List<ProfileItem> _drafts = [];

  static const _samples = [
    ProfileItem(
      id: 'cobalt',
      title: AppText.cobaltTitle,
      price: 125000000,
      image: 'cobalt.jpg',
    ),
    ProfileItem(
      id: 'headlight',
      title: AppText.headlightTitle,
      price: 850000,
      image: 'headlight.jpg',
    ),
    ProfileItem(
      id: 'kia',
      title: AppText.kiaTitle,
      price: 365000000,
      image: 'kia_k5.jpg',
    ),
    ProfileItem(
      id: 'wheels',
      title: AppText.wheelsTitle,
      price: 4500000,
      image: 'wheels.jpg',
    ),
    ProfileItem(
      id: 'pads',
      title: AppText.brakePadsTitle,
      price: 320000,
      image: 'brake_pads.jpg',
    ),
    ProfileItem(
      id: 'filter',
      title: AppText.oilFilterTitle,
      price: 85000,
      image: 'assets/images/cart/oil_filter.jpg',
    ),
  ];

  List<ProfileItem> get listings =>
      List.unmodifiable([..._drafts, ..._samples]);
  List<ProfileItem> get purchases =>
      List.unmodifiable([_samples[1], _samples[4]]);
  List<ProfileItem> get favorites => const [
    ..._samples,
    ProfileItem(id: 'battery', title: AppText.batteryTitle, price: 950000),
    ProfileItem(id: 'oil', title: AppText.engineOilTitle, price: 450000),
    ProfileItem(id: 'mirror', title: AppText.mirrorTitle, price: 280000),
    ProfileItem(id: 'plugs', title: AppText.sparkPlugsTitle, price: 180000),
    ProfileItem(id: 'shock', title: AppText.shockAbsorberTitle, price: 620000),
    ProfileItem(
      id: 'steering',
      title: AppText.steeringWheelTitle,
      price: 780000,
    ),
  ];
  List<ProfileItem> get savedSearches => const [
    ProfileItem(id: 'search-cobalt', title: AppText.cobaltSearch),
    ProfileItem(id: 'search-kia', title: AppText.kiaSearch),
    ProfileItem(id: 'search-parts', title: AppText.partsSearch),
  ];
  int get listingsCount => listings.length;
  int get purchasesCount => purchases.length;
  int get favoritesCount => favorites.length;
  int get savedSearchesCount => savedSearches.length;

  List<ProfileItem> items(ProfileActivity activity) => switch (activity) {
    ProfileActivity.listings => listings,
    ProfileActivity.purchases => purchases,
    ProfileActivity.favorites => favorites,
    ProfileActivity.savedSearches => savedSearches,
  };

  Future<void> load() => _loadFuture ??= _load().whenComplete(() {
    // A failed read must be retried before a later edit can replace stored data.
    if (_readFailed) {
      _loadFuture = null;
    }
  });

  Future<void> _load() async {
    loading = true;
    failed = false;
    _readFailed = false;
    _emit();
    try {
      final raw = await _preferences.getString(storageKey);
      if (raw != null) {
        final data = jsonDecode(raw);
        if (data is! Map || data['version'] != 1) {
          throw const FormatException('Invalid profile');
        }
        final storedName = data['name'];
        final drafts = <ProfileItem>[];
        if (data['drafts'] is List) {
          for (final value in data['drafts'] as List) {
            if (value is! Map) continue;
            final id = value['id'];
            final title = value['title'];
            final price = value['price'];
            if (id is String &&
                title is String &&
                validTitle(title) &&
                price is int &&
                price > 0) {
              drafts.add(
                ProfileItem(
                  id: id,
                  customTitle: title,
                  price: price,
                  isDraft: true,
                ),
              );
            }
          }
        }
        if (!_disposed) {
          if (storedName is String && validName(storedName)) name = storedName;
          notificationsEnabled = data['notifications'] != false;
          _drafts = drafts;
        }
      }
    } catch (_) {
      _readFailed = true;
      failed = true;
    } finally {
      loaded = true;
      loading = false;
      _emit();
    }
  }

  static bool validName(String value) =>
      value.trim().length >= 2 && value.trim().length <= 80;
  static bool validTitle(String value) =>
      value.trim().length >= 3 && value.trim().length <= 120;

  Future<bool> saveProfile(String value) async {
    if (!validName(value)) return false;
    return _save(nextName: value.trim());
  }

  Future<bool> setNotifications(bool value) => _save(nextNotifications: value);

  Future<bool> createDraft({required String title, required int price}) async {
    if (!validTitle(title) || price <= 0) return false;
    return _save(
      addDraft: ProfileItem(
        id: 'draft-${DateTime.now().microsecondsSinceEpoch}',
        customTitle: title.trim(),
        price: price,
        isDraft: true,
      ),
    );
  }

  Future<bool> _save({
    String? nextName,
    bool? nextNotifications,
    ProfileItem? addDraft,
  }) async {
    await load();
    if (_readFailed || loading || saving || _disposed) return false;
    saving = true;
    failed = false;
    _emit();
    final savedName = nextName ?? name;
    final savedNotifications = nextNotifications ?? notificationsEnabled;
    final savedDrafts = addDraft == null ? _drafts : [addDraft, ..._drafts];
    try {
      await _preferences.setString(
        storageKey,
        jsonEncode({
          'version': 1,
          'name': savedName,
          'notifications': savedNotifications,
          'drafts': [
            for (final item in savedDrafts)
              {'id': item.id, 'title': item.customTitle, 'price': item.price},
          ],
        }),
      );
      if (_disposed) return false;
      name = savedName;
      notificationsEnabled = savedNotifications;
      _drafts = savedDrafts;
      return true;
    } catch (_) {
      failed = true;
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
