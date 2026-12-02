import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../marketplace_api.dart';
import 'commerce_api.dart';
import 'order_models.dart';
import 'order_store.dart';

class LiveCartController extends ChangeNotifier {
  LiveCartController({
    required this.api,
    required this.catalog,
    OrderCartStore? cartStore,
    PendingOrderStore? pendingStore,
    String Function()? requestId,
  }) : _cartStore = cartStore ?? PreferencesOrderCartStore(),
       _pendingStore = pendingStore ?? const SecurePendingOrderStore(),
       _requestId = requestId ?? _uuid {
    _session = api.sessionRevision;
    api.addListener(_sessionChanged);
  }

  final CommerceApi api;
  final MarketplaceApi catalog;
  final OrderCartStore _cartStore;
  final PendingOrderStore _pendingStore;
  final String Function() _requestId;
  final Map<int, LiveCartLine> _lines = {};
  final Map<int, String> _lineTokens = {};
  final List<LiveOrder> _orders = [];
  final Set<String> _appliedRequests = {};
  final Map<String, Future<void>> _completions = {};
  Future<void>? _load;
  Future<void> _saves = Future.value();
  Map<String, dynamic>? _pending;
  String? _pendingScope;
  Future<void>? _pendingLoad;
  int _session = 0, _revision = 0;
  bool _disposed = false, loaded = false, storageError = false;
  bool _pendingReadError = false;
  bool checking = false, submitting = false, loadingOrders = false;
  Object? ordersError;
  int _ordersPage = 0, _ordersLastPage = 1;
  bool get hasMoreOrders => _ordersPage < _ordersLastPage;
  int get count => _lines.values.fold(0, (sum, line) => sum + line.quantity);
  bool get hasPending => _pending != null;
  List<LiveCartLine> get lines => List.unmodifiable(_lines.values);
  List<LiveOrder> get orders => List.unmodifiable(_orders);
  List<LiveCartGroup> get groups {
    final grouped = <String, List<LiveCartLine>>{};
    for (final line in _lines.values) {
      grouped.putIfAbsent(line.groupKey, () => []).add(line);
    }
    return grouped.entries
        .map((entry) => LiveCartGroup(entry.key, entry.value))
        .toList();
  }

  String get _origin => base64Url
      .encode(utf8.encode(catalog.baseUri.toString()))
      .replaceAll('=', '');
  String get _accountScope =>
      '${base64Url.encode(utf8.encode(api.baseUri.toString())).replaceAll('=', '')}.${api.userId}';
  bool _current(int revision) => !_disposed && api.sessionRevision == revision;
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() => _load ??= _restore();
  Future<void> _restore() async {
    try {
      final saved = await _cartStore.read(_origin);
      for (final raw in saved.take(201)) {
        try {
          final json = Map<String, dynamic>.from(raw as Map);
          if (json['applied_order_requests'] is List) {
            _appliedRequests.addAll(
              (json['applied_order_requests'] as List).whereType<String>(),
            );
            continue;
          }
          final listing = Listing.fromJson(
            Map<String, dynamic>.from(json['listing'] as Map),
            catalog.baseUri,
          );
          final quantity = (json['quantity'] as num).toInt();
          if (listing.section == 'parts' && quantity > 0 && quantity <= 1000) {
            _lines.putIfAbsent(
              listing.id,
              () => LiveCartLine(
                listing,
                quantity: quantity,
                selected: json['selected'] == true,
              ),
            );
            _lineTokens.putIfAbsent(
              listing.id,
              () => json['cart_token'] as String? ?? _uuid(),
            );
          }
        } catch (_) {
          /* Ignore a single outdated public cart entry. */
        }
      }
    } catch (_) {
      storageError = true;
    }
    loaded = true;
    _notify();
    await restorePending();
  }

  bool add(Listing listing) {
    if (listing.section != 'parts' ||
        listing.status != 'published' ||
        listing.businessId == null ||
        (listing.stockQuantity ?? 0) <= 0 ||
        !listing.deliveryAvailable && !listing.pickupAvailable ||
        listing.sellerId == api.userId && api.userId != null) {
      return false;
    }
    final existing = _lines[listing.id];
    final quantity = (existing?.quantity ?? 0) + 1;
    if (quantity > min(listing.stockQuantity!, 1000) ||
        _lines.length >= 200 && existing == null) {
      return false;
    }
    _lines[listing.id] = LiveCartLine(listing, quantity: quantity);
    _lineTokens.putIfAbsent(listing.id, _uuid);
    _changed();
    return true;
  }

  void quantity(int id, int quantity) {
    final line = _lines[id];
    if (line == null || quantity < 1 || quantity > 1000) return;
    _lines[id] = line.copyWith(quantity: quantity);
    _changed();
  }

  void select(int id, bool selected) {
    final line = _lines[id];
    if (line == null) return;
    _lines[id] = line.copyWith(selected: selected);
    _changed();
  }

  void remove(int id) {
    if (_lines.remove(id) != null) {
      _lineTokens.remove(id);
      _changed();
    }
  }

  void _changed() {
    _revision++;
    _save();
    _notify();
  }

  void _save() {
    final snapshot = _lines.values
        .map(
          (line) => {
            // Only public listing metadata is persisted here. Delivery data and order
            // responses never enter SharedPreferences.
            'listing': line.listing.toJson()..remove('contact_phone'),
            'quantity': line.quantity,
            'selected': line.selected,
            'cart_token': _lineTokens[line.id],
          },
        )
        .toList();
    snapshot.insert(0, {
      'applied_order_requests': _appliedRequests
          .toList()
          .reversed
          .take(200)
          .toList(),
    });
    _saves = _saves.then((_) async {
      try {
        await _cartStore.write(_origin, snapshot);
        storageError = false;
      } catch (_) {
        storageError = true;
      }
      _notify();
    });
  }

  Future<void> flush() => _saves;
  void retrySave() => _save();

  void _sessionChanged() {
    if (_session == api.sessionRevision) return;
    _session = api.sessionRevision;
    _pending = null;
    _pendingScope = null;
    _pendingLoad = null;
    _pendingReadError = false;
    _orders.clear();
    _ordersPage = 0;
    _ordersLastPage = 1;
    ordersError = null;
    loadingOrders = false;
    checking = false;
    submitting = false;
    _notify();
    if (api.isAuthenticated) unawaited(restorePending());
  }

  Future<void> restorePending() async {
    if (!api.isAuthenticated) return;
    if (_pendingScope == _accountScope && !_pendingReadError) {
      return _pendingLoad;
    }
    final session = api.sessionRevision;
    final scope = _accountScope;
    _pendingScope = scope;
    _pendingLoad = () async {
      try {
        final pending = await _pendingStore.read(scope);
        if (!_current(session)) return;
        _pendingReadError = false;
        if (pending != null &&
            pending['body'] is Map &&
            pending['quantities'] is Map &&
            (pending['body'] as Map)['client_request_id'] is String) {
          _pending = pending;
        }
      } catch (_) {
        if (_current(session)) {
          storageError = true;
          _pendingReadError = true;
        }
      }
      if (_current(session)) _notify();
    }();
    return _pendingLoad;
  }

  Future<OrderReview> review(String groupKey) async {
    if (checking || submitting) throw const OrderFlowException('busy');
    checking = true;
    _notify();
    try {
      return await _check(groupKey);
    } finally {
      checking = false;
      _notify();
    }
  }

  Future<OrderReview> _check(String groupKey) async {
    final selected = _lines.values
        .where((line) => line.groupKey == groupKey && line.selected)
        .toList();
    if (selected.isEmpty || selected.length > 20) {
      throw const OrderFlowException('selection');
    }
    final revision = _revision;
    final session = api.sessionRevision;
    final issues = <int, OrderCheckIssue>{};
    final freshLines = await Future.wait(
      selected.map((line) async {
        try {
          final response = await catalog.detail(line.id, refresh: true);
          if (response.stale || response.offline) {
            throw const OrderFlowException('offline');
          }
          final listing = Listing.fromJson(
            Map<String, dynamic>.from(response.data['data'] as Map),
            catalog.baseUri,
          );
          final fresh = line.copyWith(listing: listing);
          if (listing.section != 'parts' ||
              listing.status != 'published' ||
              listing.businessId == null) {
            issues[line.id] = OrderCheckIssue.unavailable;
          } else if (listing.sellerId == api.userId && api.userId != null) {
            issues[line.id] = OrderCheckIssue.ownListing;
          } else if (fresh.groupKey != groupKey) {
            issues[line.id] = OrderCheckIssue.groupChanged;
          } else if ((listing.stockQuantity ?? 0) < line.quantity) {
            issues[line.id] = OrderCheckIssue.stock;
          } else if (!listing.deliveryAvailable && !listing.pickupAvailable) {
            issues[line.id] = OrderCheckIssue.fulfillment;
          }
          return fresh;
        } on MarketplaceException catch (error) {
          if (![403, 404, 410].contains(error.statusCode)) rethrow;
          issues[line.id] = OrderCheckIssue.unavailable;
          return line;
        }
      }),
    );
    if (!_current(session)) throw const OrderFlowException('session');
    if (revision != _revision) throw const OrderFlowException('cartChanged');
    var changed = false;
    for (final line in freshLines) {
      final previous = _lines[line.id]!;
      if (previous.listing.price != line.listing.price ||
          previous.listing.stockQuantity != line.listing.stockQuantity ||
          previous.groupKey != line.groupKey ||
          previous.listing.deliveryAvailable !=
              line.listing.deliveryAvailable ||
          previous.listing.pickupAvailable != line.listing.pickupAvailable) {
        changed = true;
      }
      _lines[line.id] = line;
    }
    _save();
    _notify();
    return OrderReview(
      groupKey: groupKey,
      lines: freshLines,
      issues: Map.unmodifiable(issues),
      changed: changed,
      cartRevision: _revision,
    );
  }

  Future<LiveOrder> submit(OrderReview review, OrderDelivery delivery) async {
    if (!api.isAuthenticated) throw const OrderFlowException('auth');
    if (submitting || checking) throw const OrderFlowException('busy');
    if (!delivery.valid) throw const OrderFlowException('delivery');
    submitting = true;
    _notify();
    final session = api.sessionRevision;
    try {
      await restorePending();
      if (!_current(session)) throw const OrderFlowException('session');
      if (_pendingReadError) throw const OrderFlowException('secureStorage');
      if (_pending != null) throw const OrderFlowException('pending');
      if (review.cartRevision != _revision) {
        throw const OrderFlowException('cartChanged');
      }
      final latest = await _check(review.groupKey);
      if (!latest.canSubmit || latest.fingerprint != review.fingerprint) {
        throw OrderReviewChanged(latest);
      }
      if (delivery.fulfillment == 'delivery'
          ? !latest.deliveryAvailable
          : !latest.pickupAvailable) {
        throw const OrderFlowException('delivery');
      }
      final pending = <String, dynamic>{
        'body': <String, dynamic>{
          'client_request_id': _requestId(),
          'expected_currency': latest.currency,
          'items': latest.lines
              .map(
                (line) => {
                  'listing_id': line.id,
                  'quantity': line.quantity,
                  'expected_unit_price': line.listing.price,
                },
              )
              .toList(),
          ...delivery.toJson(),
        },
        'quantities': {
          for (final line in latest.lines) '${line.id}': line.quantity,
        },
        'cart_tokens': {
          for (final line in latest.lines) '${line.id}': _lineTokens[line.id],
        },
      };
      // Persist the exact request before sending. If this fails, no order is
      // sent: reliable retry must survive a process or connection interruption.
      try {
        await _pendingStore.write(_accountScope, pending);
      } catch (_) {
        throw const OrderFlowException('secureStorage');
      }
      if (!_current(session)) throw const OrderFlowException('session');
      if (_pendingReadError) throw const OrderFlowException('secureStorage');
      _pending = pending;
      return await _sendPending(session);
    } finally {
      if (_current(session)) {
        submitting = false;
        _notify();
      }
    }
  }

  Future<LiveOrder> retryPending() async {
    if (!api.isAuthenticated) throw const OrderFlowException('auth');
    if (submitting) throw const OrderFlowException('busy');
    submitting = true;
    _notify();
    final session = api.sessionRevision;
    try {
      await restorePending();
      if (!_current(session)) throw const OrderFlowException('session');
      if (_pendingReadError) throw const OrderFlowException('secureStorage');
      if (_pending == null) throw const OrderFlowException('pendingMissing');
      return await _sendPending(session);
    } finally {
      if (_current(session)) {
        submitting = false;
        _notify();
      }
    }
  }

  Future<LiveOrder> _sendPending(int session) async {
    final pending = _pending!;
    final scope = _accountScope;
    try {
      final response = await api.post(
        'me/orders',
        body: Map<String, dynamic>.from(pending['body'] as Map),
      );
      if (!_current(session)) throw const OrderFlowException('session');
      final order = LiveOrder.fromJson(
        Map<String, dynamic>.from(response['data'] as Map),
      );
      await _complete(order, pending, scope);
      return order;
    } on CommerceException catch (error) {
      // Timeouts and server failures are ambiguous. The original UUID and all
      // request fields stay frozen for a safe retry, even after restarting.
      if (_current(session) &&
          error.statusCode >= 400 &&
          error.statusCode < 500 &&
          ![401, 408, 429].contains(error.statusCode)) {
        await _pendingStore.write(scope, null);
        _pending = null;
      }
      rethrow;
    }
  }

  Future<void> _complete(
    LiveOrder order,
    Map<String, dynamic> pending,
    String scope,
  ) {
    final request = (pending['body'] as Map)['client_request_id'];
    final key = '$scope.$request';
    return _completions.putIfAbsent(key, () {
      final operation = _applyCompletion(order, pending, scope);
      return operation.whenComplete(() {
        _completions.remove(key);
      });
    });
  }

  Future<void> _applyCompletion(
    LiveOrder order,
    Map<String, dynamic> pending,
    String scope,
  ) async {
    final session = api.sessionRevision;
    final request = (pending['body'] as Map)['client_request_id'] as String;
    if (scope != _accountScope ||
        (_pending?['body'] as Map?)?['client_request_id'] != request) {
      return;
    }
    // Mark the successful result before touching the cart so a failed cleanup
    // write cannot cause a second quantity subtraction on retry.
    final completed = {...pending, 'completed_order_id': order.id};
    await _pendingStore.write(scope, completed);
    if (!_current(session)) throw const OrderFlowException('session');
    _pending = completed;
    if (!_appliedRequests.contains(request)) {
      final quantities = Map<String, dynamic>.from(
        pending['quantities'] as Map,
      );
      final tokens = pending['cart_tokens'] as Map?;
      for (final entry in quantities.entries) {
        final id = int.tryParse(entry.key);
        final line = _lines[id];
        if (line == null) continue;
        if (tokens != null && tokens[entry.key] != _lineTokens[id]) continue;
        final remaining = line.quantity - (entry.value as num).toInt();
        if (remaining <= 0) {
          _lines.remove(id);
          _lineTokens.remove(id);
        } else {
          _lines[id!] = line.copyWith(quantity: remaining);
        }
      }
      _appliedRequests.add(request);
      _changed();
    }
    _save();
    await flush();
    if (!_current(session)) throw const OrderFlowException('session');
    _orders.removeWhere((existing) => existing.id == order.id);
    _orders.insert(0, order);
    try {
      if (!storageError &&
          (_pending?['body'] as Map?)?['client_request_id'] == request) {
        await _pendingStore.write(scope, null);
        if (_current(session)) _pending = null;
      }
    } catch (_) {
      storageError = true;
    }
    _notify();
  }

  Future<void> refreshOrders({bool more = false}) async {
    if (!api.isAuthenticated || loadingOrders || more && !hasMoreOrders) return;
    final session = api.sessionRevision;
    loadingOrders = true;
    ordersError = null;
    _notify();
    try {
      await restorePending();
      final page = more ? _ordersPage + 1 : 1;
      final response = await api.get('me/orders', query: {'page': '$page'});
      if (!_current(session)) return;
      final received = (response['data'] as List)
          .map(
            (json) =>
                LiveOrder.fromJson(Map<String, dynamic>.from(json as Map)),
          )
          .toList();
      if (!more) _orders.clear();
      for (final order in received) {
        _orders.removeWhere((existing) => existing.id == order.id);
        _orders.add(order);
      }
      _ordersPage = (response['current_page'] as num?)?.toInt() ?? page;
      _ordersLastPage = (response['last_page'] as num?)?.toInt() ?? page;
      final pending = _pending;
      if (pending != null) {
        final id = (pending['body'] as Map)['client_request_id'];
        for (final order in received) {
          if (order.clientRequestId == id) {
            await _complete(order, pending, _accountScope);
            break;
          }
        }
      }
    } catch (error) {
      if (_current(session)) ordersError = error;
    } finally {
      if (_current(session)) {
        loadingOrders = false;
        _notify();
      }
    }
  }

  Future<LiveOrder> refreshOrder(int id) async {
    final session = api.sessionRevision;
    final response = await api.get('me/orders/$id');
    if (!_current(session)) throw const OrderFlowException('session');
    final order = LiveOrder.fromJson(
      Map<String, dynamic>.from(response['data'] as Map),
    );
    _replaceOrder(order);
    return order;
  }

  final Set<int> _cancelling = {};
  Future<LiveOrder> cancelOrder(int id) async {
    if (!_cancelling.add(id)) throw const OrderFlowException('busy');
    final session = api.sessionRevision;
    try {
      final response = await api.patch('me/orders/$id/cancel');
      if (!_current(session)) throw const OrderFlowException('session');
      final order = LiveOrder.fromJson(
        Map<String, dynamic>.from(response['data'] as Map),
      );
      _replaceOrder(order);
      return order;
    } finally {
      _cancelling.remove(id);
    }
  }

  void _replaceOrder(LiveOrder order) {
    final index = _orders.indexWhere((current) => current.id == order.id);
    if (index < 0) {
      _orders.insert(0, order);
    } else {
      _orders[index] = order;
    }
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    api.removeListener(_sessionChanged);
    super.dispose();
  }

  static String _uuid() {
    final random = Random.secure();
    final bytes = List.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final value = bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${value.substring(0, 8)}-${value.substring(8, 12)}-${value.substring(12, 16)}-${value.substring(16, 20)}-${value.substring(20)}';
  }
}
