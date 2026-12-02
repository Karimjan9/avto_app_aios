import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';

@immutable
class CartProduct {
  const CartProduct({
    required this.id,
    required this.sellerId,
    required this.title,
    required this.subtitle,
    required this.condition,
    required this.image,
    required this.price,
    this.maxQuantity = 1,
    this.isSet = false,
  });

  final String id, sellerId, image;
  final AppText title, subtitle, condition;
  final int price, maxQuantity;
  final bool isSet;
}

@immutable
class CartLine {
  const CartLine({
    required this.product,
    this.quantity = 1,
    this.selected = true,
    this.savedForLater = false,
  });

  final CartProduct product;
  final int quantity;
  final bool selected, savedForLater;
  String get id => product.id;
  int get total => product.price * quantity;

  CartLine copyWith({int? quantity, bool? selected, bool? savedForLater}) =>
      CartLine(
        product: product,
        quantity: quantity ?? this.quantity,
        selected: selected ?? this.selected,
        savedForLater: savedForLater ?? this.savedForLater,
      );
}

@immutable
class CartSeller {
  const CartSeller(this.id, this.name, {this.isPrivate = false});
  final String id, name;
  final bool isPrivate;
}

@immutable
class CartGroup {
  CartGroup(this.seller, Iterable<CartLine> lines)
    : lines = List.unmodifiable(lines);
  final CartSeller seller;
  final List<CartLine> lines;
  bool get allSelected =>
      lines.isNotEmpty && lines.every((line) => line.selected);
  bool get anySelected => lines.any((line) => line.selected);
}

@immutable
class CartSavedCar {
  const CartSavedCar(this.id, this.title, this.seller, this.price, this.image);
  final String id, seller, image;
  final AppText title;
  final int price;
}

/// Only removed lines are restored, so Undo never replaces newer cart edits.
class CartRemoval {
  CartRemoval(Iterable<(int, CartLine)> entries)
    : entries = List.unmodifiable(entries);
  final List<(int, CartLine)> entries;
  bool get isEmpty => entries.isEmpty;
}

abstract interface class CartStore {
  Future<String?> read();
  Future<void> write(String value);
}

class PreferencesCartStore implements CartStore {
  PreferencesCartStore({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();
  static const key = 'avto.cart.v1';
  final SharedPreferencesAsync _preferences;

  @override
  Future<String?> read() => _preferences.getString(key);
  @override
  Future<void> write(String value) => _preferences.setString(key, value);
}

/// Local cart state, with the same sample inventory as the selected mockup.
/// Catalog and order APIs can supply this inventory when they are connected.
class CartController extends ChangeNotifier {
  CartController({this.store});

  static const sellers = [
    CartSeller('autoparts', 'AutoParts Tashkent'),
    CartSeller('aziz', 'Aziz', isPrivate: true),
  ];
  static const products = [
    CartProduct(
      id: 'brake-pads',
      sellerId: 'autoparts',
      title: AppText.brakePadsTitle,
      subtitle: AppText.cartForCobalt,
      condition: AppText.newItems,
      image: 'assets/images/cart/cart_brake_pads.jpg',
      price: 320000,
      maxQuantity: 99,
      isSet: true,
    ),
    CartProduct(
      id: 'oil-filter',
      sellerId: 'autoparts',
      title: AppText.oilFilterTitle,
      subtitle: AppText.cartForCobalt,
      condition: AppText.cartNewSingle,
      image: 'assets/images/cart/oil_filter.jpg',
      price: 85000,
      maxQuantity: 99,
    ),
    CartProduct(
      id: 'headlight',
      sellerId: 'aziz',
      title: AppText.headlightTitle,
      subtitle: AppText.cartRightSide,
      condition: AppText.usedParts,
      image: 'assets/images/cart/cart_headlight.jpg',
      price: 850000,
    ),
  ];
  static const cars = [
    CartSavedCar(
      'cobalt',
      AppText.cobaltTitle,
      'Aziz',
      125000000,
      'assets/images/chats/cobalt.jpg',
    ),
    CartSavedCar(
      'kia-k5',
      AppText.kiaTitle,
      'Timur',
      365000000,
      'assets/images/chats/kia_k5.jpg',
    ),
  ];

  final CartStore? store;
  List<CartLine> _lines = [
    for (final product in products) CartLine(product: product),
  ];
  List<CartSavedCar> _cars = List.of(cars);
  Future<void> _pending = Future.value();
  Timer? _saveTimer;
  bool _dirty = false;
  bool _writing = false;
  String? _lastSaved;
  _CartView? _view;
  Future<void>? _loadFuture;
  int _revision = 0;
  bool _disposed = false;
  bool loaded = false;
  bool storageError = false;

  _CartView get _snapshot => _view ??= _CartView(_lines, _cars);
  List<CartLine> get activeLines => _snapshot.active;
  List<CartLine> get savedLines => _snapshot.saved;
  List<CartLine> get selectedLines => _snapshot.selected;
  List<CartSavedCar> get savedCars => _snapshot.cars;
  List<CartGroup> get groups => _snapshot.groups;
  bool get allSelected =>
      activeLines.isNotEmpty && activeLines.every((line) => line.selected);
  bool get anySelected => selectedLines.isNotEmpty;
  int get selectedLineCount => selectedLines.length;
  int get selectedQuantity =>
      selectedLines.fold(0, (sum, line) => sum + line.quantity);
  int get subtotal => selectedLines.fold(0, (sum, line) => sum + line.total);

  void selectAll(bool selected) => _edit(
    (line) => !line.savedForLater && line.selected != selected
        ? line.copyWith(selected: selected)
        : line,
  );
  void selectSeller(String id, bool selected) => _edit(
    (line) =>
        !line.savedForLater &&
            line.product.sellerId == id &&
            line.selected != selected
        ? line.copyWith(selected: selected)
        : line,
  );
  void selectItem(String id, bool selected) => _edit(
    (line) => line.id == id && !line.savedForLater && line.selected != selected
        ? line.copyWith(selected: selected)
        : line,
  );
  void increment(String id) => _edit(
    (line) =>
        line.id == id &&
            !line.savedForLater &&
            line.quantity < line.product.maxQuantity
        ? line.copyWith(quantity: line.quantity + 1)
        : line,
  );
  void decrement(String id) => _edit(
    (line) => line.id == id && !line.savedForLater && line.quantity > 1
        ? line.copyWith(quantity: line.quantity - 1)
        : line,
  );
  void saveForLater(String id) => _edit(
    (line) => line.id == id && !line.savedForLater
        ? line.copyWith(savedForLater: true, selected: false)
        : line,
  );
  void restore(String id) => _edit(
    (line) => line.id == id && line.savedForLater
        ? line.copyWith(savedForLater: false, selected: true)
        : line,
  );

  CartRemoval removeItem(String id) => _remove((line) => line.id == id);
  CartRemoval removeSelected() =>
      _remove((line) => !line.savedForLater && line.selected);
  CartRemoval _remove(bool Function(CartLine) matches) {
    final removed = CartRemoval([
      for (var index = 0; index < _lines.length; index++)
        if (matches(_lines[index])) (index, _lines[index]),
    ]);
    if (removed.isEmpty) return removed;
    _lines = _lines.where((line) => !matches(line)).toList();
    _commit();
    return removed;
  }

  void undo(CartRemoval removal) {
    var changed = false;
    for (final (index, line) in removal.entries) {
      if (_lines.any((value) => value.id == line.id)) continue;
      _lines.insert(index.clamp(0, _lines.length), line);
      changed = true;
    }
    if (changed) _commit();
  }

  void removeCar(String id) {
    final next = _cars.where((car) => car.id != id).toList();
    if (next.length == _cars.length) return;
    _cars = next;
    _commit();
  }

  void restoreCar(CartSavedCar car) {
    if (_cars.any((value) => value.id == car.id)) return;
    _cars.add(car);
    _cars.sort((a, b) => cars.indexOf(a).compareTo(cars.indexOf(b)));
    _commit();
  }

  void _edit(CartLine Function(CartLine) update) {
    final next = _lines.map(update).toList();
    if (listEquals(next, _lines)) return;
    _lines = next;
    _commit();
  }

  void _commit() {
    _revision++;
    _view = null;
    if (_disposed) return;
    notifyListeners();
    _save();
  }

  void retrySave() {
    _dirty = true;
    unawaited(flush());
  }

  void _save() {
    if (store == null) return;
    _dirty = true;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 200), () {
      _saveTimer = null;
      unawaited(flush());
    });
  }

  String _encode() => jsonEncode({
    'version': 1,
    'items': [
      for (final line in _lines)
        {
          'id': line.id,
          'quantity': line.quantity,
          'selected': line.selected,
          'saved': line.savedForLater,
        },
    ],
    'cars': [for (final car in _cars) car.id],
  });

  Future<void> _writeLatest() async {
    final store = this.store;
    if (store == null) return;
    while (_dirty) {
      _saveTimer?.cancel();
      _saveTimer = null;
      _dirty = false;
      final encoded = _encode();
      if (encoded == _lastSaved && !storageError) continue;
      try {
        await store.write(encoded);
        _lastSaved = encoded;
        if (!_disposed && storageError) {
          storageError = false;
          notifyListeners();
        }
      } catch (_) {
        if (!_disposed) {
          storageError = true;
          notifyListeners();
        }
        // Keep the latest state retryable without spinning on a failed disk.
        _dirty = true;
        break;
      }
    }
  }

  Future<void> load() => _loadFuture ??= _load();
  Future<void> _load() async {
    final revision = _revision;
    try {
      final raw = await store?.read();
      if (raw != null && !_disposed && revision == _revision) {
        final data = jsonDecode(raw);
        if (data is! Map || data['version'] != 1 || data['items'] is! List) {
          throw const FormatException('Invalid cart data');
        }
        final catalog = {for (final product in products) product.id: product};
        final next = <CartLine>[];
        final seen = <String>{};
        final items = data['items'] as List;
        for (final item in items) {
          if (item is! Map) continue;
          final product = catalog[item['id']];
          if (product == null || !seen.add(product.id)) continue;
          final quantity = item['quantity'];
          final saved = item['saved'] == true;
          next.add(
            CartLine(
              product: product,
              quantity: (quantity is int ? quantity : 1).clamp(
                1,
                product.maxQuantity,
              ),
              selected: !saved && item['selected'] != false,
              savedForLater: saved,
            ),
          );
        }
        if (items.isNotEmpty && next.isEmpty) {
          throw const FormatException('Unknown cart items');
        }
        _lines = next;
        if (data['cars'] is List) {
          final ids = (data['cars'] as List).whereType<String>().toSet();
          _cars = cars.where((car) => ids.contains(car.id)).toList();
        }
        _view = null;
        _lastSaved = _encode();
      }
    } catch (_) {
      storageError = true;
    } finally {
      loaded = true;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> flush() {
    _saveTimer?.cancel();
    _saveTimer = null;
    if (_writing || !_dirty || store == null) return _pending;
    _writing = true;
    _pending = _writeLatest().whenComplete(() => _writing = false);
    return _pending;
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(flush());
    super.dispose();
  }
}

/// Immutable derived lists are built once per edit, not once per widget getter.
class _CartView {
  _CartView(List<CartLine> lines, List<CartSavedCar> savedCars)
    : active = List.unmodifiable(lines.where((line) => !line.savedForLater)),
      saved = List.unmodifiable(lines.where((line) => line.savedForLater)),
      selected = List.unmodifiable(
        lines.where((line) => !line.savedForLater && line.selected),
      ),
      cars = List.unmodifiable(savedCars);

  final List<CartLine> active, saved, selected;
  final List<CartSavedCar> cars;
  late final List<CartGroup> groups = List.unmodifiable([
    for (final seller in CartController.sellers)
      if (active.any((line) => line.product.sellerId == seller.id))
        CartGroup(
          seller,
          active.where((line) => line.product.sellerId == seller.id),
        ),
  ]);
}

String cartMoney(int value, AppLanguage language) {
  final amount = value.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ' ',
  );
  final currency = switch (language) {
    AppLanguage.uzbek => 'so‘m',
    AppLanguage.russian => 'сум',
    AppLanguage.english => 'UZS',
  };
  return '$amount $currency';
}
