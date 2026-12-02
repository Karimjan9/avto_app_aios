import 'dart:async';
import 'dart:convert';

import 'package:avto_market/commerce/commerce_api.dart';
import 'package:avto_market/commerce/order_controller.dart';
import 'package:avto_market/commerce/order_models.dart';
import 'package:avto_market/commerce/order_store.dart';
import 'package:avto_market/data/public_cache.dart';
import 'package:avto_market/marketplace_api.dart';
import 'package:avto_market/screens/live_cart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'marketplace_cache_test.dart' show MemoryPublicStore;

class MemoryOrderCart implements OrderCartStore {
  List<dynamic> data = [];
  @override
  Future<List<dynamic>> read(String scope) async =>
      jsonDecode(jsonEncode(data)) as List;
  @override
  Future<void> write(String scope, List<Map<String, dynamic>> lines) async {
    data = jsonDecode(jsonEncode(lines)) as List;
  }
}

class MemoryOrderPending implements PendingOrderStore {
  final Map<String, Map<String, dynamic>> records = {};
  bool fail = false;
  Completer<void>? completionBlock;
  Completer<void>? completionStarted;
  int completionWrites = 0;
  @override
  Future<Map<String, dynamic>?> read(String scope) async {
    if (fail) throw StateError('secure store unavailable');
    final value = records[scope];
    return value == null
        ? null
        : Map<String, dynamic>.from(jsonDecode(jsonEncode(value)) as Map);
  }

  @override
  Future<void> write(String scope, Map<String, dynamic>? pending) async {
    if (fail) throw StateError('secure store unavailable');
    if (pending?['completed_order_id'] != null) {
      completionWrites++;
      if (completionStarted?.isCompleted == false) {
        completionStarted!.complete();
      }
      await completionBlock?.future;
    }
    if (pending == null) {
      records.remove(scope);
    } else {
      records[scope] = Map<String, dynamic>.from(
        jsonDecode(jsonEncode(pending)) as Map,
      );
    }
  }
}

class MemoryOrderSession implements CommerceSessionStore {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String token) async {}
  @override
  Future<void> clear() async {}
}

Map<String, dynamic> offer(
  int id, {
  String price = '240000.00',
  int stock = 10,
  int business = 2,
  int? branch,
  bool delivery = true,
  bool pickup = true,
  String section = 'parts',
  String status = 'published',
}) => {
  'id': id,
  'title': 'Колодки Chevrolet Cobalt $id',
  'price': price,
  'currency': 'UZS',
  'city': 'Ташкент',
  'images': [],
  'description': '',
  'section': section,
  'status': status,
  'business_id': business,
  'business_branch_id': branch,
  'seller': {'id': 22, 'name': 'Avto parts'},
  'details': {
    'stock_quantity': stock,
    'delivery_available': delivery,
    'pickup_available': pickup,
  },
};
Map<String, dynamic> orderData({
  String status = 'pending',
  String? requestId,
  int id = 50,
}) => {
  'id': id,
  'status': status,
  'currency': 'UZS',
  'total': '240000.00',
  'fulfillment': 'delivery',
  'recipient_name': 'Buyer',
  'contact_phone': '+998901234567',
  'delivery_address': 'Tashkent, street 10',
  'client_request_id': requestId,
  'items': [
    {
      'listing_id': 1,
      'quantity': 1,
      'unit_price': '240000.00',
      'snapshot': {'title': 'Колодки'},
    },
  ],
};
http.Response response(Object data, [int status = 200]) => http.Response(
  jsonEncode(data),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);
const delivery = OrderDelivery(
  fulfillment: 'delivery',
  recipientName: 'Buyer',
  contactPhone: '+998901234567',
  address: 'Tashkent, street 10',
);

class OrderHarness {
  OrderHarness({MemoryOrderCart? cart, MemoryOrderPending? pending})
    : cartStore = cart ?? MemoryOrderCart(),
      pendingStore = pending ?? MemoryOrderPending() {
    api = CommerceApi(
      baseUrl: 'https://orders.example/api/v1',
      sessionStore: MemoryOrderSession(),
      client: MockClient((request) async {
        if (request.url.path.endsWith('auth/login')) {
          return response({
            'token': 'token',
            'user': {
              'id': loginUser,
              'name': 'Buyer',
              'email': 'buyer@example.com',
            },
          });
        }
        if (request.url.path.endsWith('auth/logout')) return response({});
        if (request.method == 'POST' &&
            request.url.path.endsWith('me/orders')) {
          final body = Map<String, dynamic>.from(
            jsonDecode(request.body) as Map,
          );
          sent.add(body);
          if (onPost != null) return onPost!(body);
          return response({
            'data': orderData(requestId: body['client_request_id'] as String),
          }, 201);
        }
        if (request.url.path.endsWith('/cancel')) {
          return response({'data': orderData(status: 'cancelled')});
        }
        if (request.url.path.endsWith('me/orders')) {
          if (onOrders != null) return onOrders!();
          return response({
            'data': serverOrders,
            'current_page': int.parse(
              request.url.queryParameters['page'] ?? '1',
            ),
            'last_page': lastPage,
          });
        }
        return response({'data': orderData(status: detailStatus)});
      }),
    );
    catalog = MarketplaceApi(
      baseUrl: 'https://orders.example/api/v1',
      cache: PublicCache(store: MemoryPublicStore()),
      client: MockClient((request) async {
        if (offline) throw http.ClientException('offline');
        final id = int.parse(request.url.pathSegments.last);
        final data = offers[id];
        return data == null ? response({}, 404) : response({'data': data});
      }),
    );
    controller = LiveCartController(
      api: api,
      catalog: catalog,
      cartStore: cartStore,
      pendingStore: pendingStore,
      requestId: () =>
          '00000000-0000-4000-8000-${(++_sequence).toString().padLeft(12, '0')}',
    );
  }
  final MemoryOrderCart cartStore;
  final MemoryOrderPending pendingStore;
  late final CommerceApi api;
  late final MarketplaceApi catalog;
  late final LiveCartController controller;
  final Map<int, Map<String, dynamic>> offers = {1: offer(1)};
  final List<Map<String, dynamic>> sent = [];
  List<Map<String, dynamic>> serverOrders = [];
  int _sequence = 0, lastPage = 1, loginUser = 7;
  bool offline = false;
  String detailStatus = 'confirmed';
  Future<http.Response> Function(Map<String, dynamic>)? onPost;
  Future<http.Response> Function()? onOrders;
  Future<void> start() async {
    await api.login(email: 'buyer@example.com', password: 'password');
    await controller.load();
  }

  Listing listing(int id) => Listing.fromJson(offers[id]!, catalog.baseUri);
  Future<OrderReview> review() =>
      controller.review(controller.groups.first.key);
  void close() {
    controller.dispose();
    catalog.close();
    api.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'live cart is empty by default and accepts only eligible parts',
    () async {
      final harness = OrderHarness();
      addTearDown(harness.close);
      await harness.start();
      expect(harness.controller.lines, isEmpty);
      harness.offers[2] = offer(2, section: 'cars');
      harness.offers[3] = offer(3, stock: 0);
      expect(harness.controller.add(harness.listing(2)), false);
      expect(harness.controller.add(harness.listing(3)), false);
      expect(harness.controller.add(harness.listing(1)), true);
      expect(harness.controller.count, 1);
    },
  );

  test('groups separate business branch and currency, reviews use common fulfillment', () async {
    final harness = OrderHarness();
    addTearDown(harness.close);
    await harness.start();
    harness.offers[1] = offer(1, delivery: false);
    harness.offers[2] = offer(2, pickup: false);
    harness.offers[3] = offer(3, business: 3);
    harness.offers[4] = offer(4, branch: 9);
    for (var id = 1; id <= 4; id++) {
      harness.controller.add(harness.listing(id));
    }
    expect(harness.controller.groups, hasLength(3));
    final review = await harness.review();
    expect(review.canSubmit, false);
    expect(review.deliveryAvailable, false);
    expect(review.pickupAvailable, false);
  });

  test('price change before submit requires a new explicit review and sends no order', () async {
    final harness = OrderHarness();
    addTearDown(harness.close);
    await harness.start();
    harness.controller.add(harness.listing(1));
    final original = await harness.review();
    harness.offers[1] = offer(1, price: '260000.00');
    OrderReview? updated;
    try {
      await harness.controller.submit(original, delivery);
    } on OrderReviewChanged catch (error) {
      updated = error.review;
    }
    expect(updated, isNotNull);
    expect(updated!.changed, true);
    expect(updated.total, 26000000);
    expect(harness.sent, isEmpty);
    await harness.controller.submit(updated, delivery);
    expect(harness.sent, hasLength(1));
    expect(
      (harness.sent.single['items'] as List).single['expected_unit_price'],
      '260000.00',
    );
    expect(harness.controller.lines, isEmpty);
    expect(harness.sent.single['expected_currency'], 'UZS');
  });

  test('stock drop blocks submit and retains cart', () async {
    final harness = OrderHarness();
    addTearDown(harness.close);
    await harness.start();
    harness.controller.add(harness.listing(1));
    harness.controller.quantity(1, 3);
    final review = await harness.review();
    harness.offers[1] = offer(1, stock: 2);
    await expectLater(
      harness.controller.submit(review, delivery),
      throwsA(isA<OrderReviewChanged>()),
    );
    expect(harness.sent, isEmpty);
    expect(harness.controller.count, 3);
    expect((await harness.review()).issues[1], OrderCheckIssue.stock);
  });

  test(
    'cached offline listing is never accepted as a fresh order review',
    () async {
      final harness = OrderHarness();
      addTearDown(harness.close);
      await harness.start();
      harness.controller.add(harness.listing(1));
      await harness.review();
      harness.offline = true;
      await expectLater(harness.review(), throwsA(isA<OrderFlowException>()));
      expect(harness.sent, isEmpty);
    },
  );

  test('ambiguous error retries exact persisted body after restart, preserving later additions', () async {
    final harness = OrderHarness();
    await harness.start();
    harness.controller.add(harness.listing(1));
    harness.onPost = (_) async =>
        response({'message': 'Temporary failure'}, 503);
    await expectLater(
      harness.controller.submit(await harness.review(), delivery),
      throwsA(isA<CommerceException>()),
    );
    expect(harness.controller.hasPending, true);
    expect(harness.controller.count, 1);
    final original = jsonEncode(harness.sent.single);
    harness.controller.add(harness.listing(1));
    await harness.controller.flush();
    final restored = OrderHarness(
      cart: harness.cartStore,
      pending: harness.pendingStore,
    );
    addTearDown(restored.close);
    harness.close();
    await restored.start();
    expect(restored.controller.hasPending, true);
    await restored.controller.retryPending();
    expect(jsonEncode(restored.sent.single), original);
    expect(restored.controller.count, 1);
    expect(restored.controller.hasPending, false);
    expect(restored.pendingStore.records, isEmpty);
    expect(
      jsonEncode(restored.cartStore.data),
      isNot(contains('Tashkent, street')),
    );
    expect(
      jsonEncode(restored.cartStore.data),
      isNot(contains('+998901234567')),
    );
  });

  test(
    'order reconciliation removes committed snapshot once without another POST',
    () async {
      final harness = OrderHarness();
      addTearDown(harness.close);
      await harness.start();
      harness.controller.add(harness.listing(1));
      harness.onPost = (_) async =>
          response({'message': 'Temporary failure'}, 503);
      await expectLater(
        harness.controller.submit(await harness.review(), delivery),
        throwsA(isA<CommerceException>()),
      );
      harness.serverOrders = [
        orderData(
          requestId: harness.sent.single['client_request_id'] as String,
        ),
      ];
      await harness.controller.refreshOrders();
      expect(harness.controller.count, 0);
      expect(harness.controller.hasPending, false);
      harness.controller.add(harness.listing(1));
      await harness.controller.refreshOrders();
      expect(harness.controller.count, 1);
      expect(harness.sent, hasLength(1));
    },
  );

  test(
    'duplicate taps send one mutation and remove only approved quantities',
    () async {
      final harness = OrderHarness();
      addTearDown(harness.close);
      await harness.start();
      harness.controller.add(harness.listing(1));
      final review = await harness.review();
      final completion = Completer<http.Response>();
      final started = Completer<void>();
      harness.onPost = (_) {
        started.complete();
        return completion.future;
      };
      final submitted = harness.controller.submit(review, delivery);
      await started.future;
      await expectLater(
        harness.controller.submit(review, delivery),
        throwsA(isA<OrderFlowException>()),
      );
      harness.controller.add(harness.listing(1));
      completion.complete(
        response({
          'data': orderData(
            requestId: harness.sent.single['client_request_id'] as String,
          ),
        }, 201),
      );
      await submitted;
      expect(harness.sent, hasLength(1));
      expect(harness.controller.count, 1);
    },
  );

  test('definitive stock rejection keeps cart and permits re-review', () async {
    final harness = OrderHarness();
    addTearDown(harness.close);
    await harness.start();
    harness.controller.add(harness.listing(1));
    harness.onPost = (_) async => response({'message': 'Stock changed'}, 409);
    await expectLater(
      harness.controller.submit(await harness.review(), delivery),
      throwsA(isA<CommerceException>()),
    );
    expect(harness.controller.count, 1);
    expect(harness.controller.hasPending, false);
    expect(harness.pendingStore.records, isEmpty);
  });

  test(
    'secure storage failure prevents a mutation that cannot be recovered',
    () async {
      final harness = OrderHarness();
      addTearDown(harness.close);
      await harness.start();
      harness.controller.add(harness.listing(1));
      harness.pendingStore.fail = true;
      await expectLater(
        harness.controller.submit(await harness.review(), delivery),
        throwsA(isA<OrderFlowException>()),
      );
      expect(harness.sent, isEmpty);
      expect(harness.controller.count, 1);
    },
  );

  test(
    'real order statuses refresh/cancel and signout hides private state',
    () async {
      final harness = OrderHarness();
      addTearDown(harness.close);
      await harness.start();
      harness.serverOrders = [orderData()];
      await harness.controller.refreshOrders();
      expect(harness.controller.orders.single.status, 'pending');
      expect((await harness.controller.refreshOrder(50)).status, 'confirmed');
      expect(harness.controller.orders.single.status, 'confirmed');
      expect((await harness.controller.cancelOrder(50)).status, 'cancelled');
      await harness.api.logout();
      expect(harness.controller.orders, isEmpty);
      expect(harness.controller.hasPending, false);
      await expectLater(
        harness.controller.retryPending(),
        throwsA(isA<OrderFlowException>()),
      );
    },
  );

  test(
    'later removed and re-added cart item survives the original pending order',
    () async {
      final harness = OrderHarness();
      addTearDown(harness.close);
      await harness.start();
      harness.controller.add(harness.listing(1));
      harness.onPost = (_) async =>
          response({'message': 'Temporary failure'}, 503);
      await expectLater(
        harness.controller.submit(await harness.review(), delivery),
        throwsA(isA<CommerceException>()),
      );
      harness.controller.remove(1);
      harness.controller.add(harness.listing(1));
      harness.onPost = null;
      await harness.controller.retryPending();
      expect(harness.controller.count, 1);
    },
  );

  test('concurrent refresh and retry share one completion and cannot clear a newer request', () async {
    final harness = OrderHarness();
    addTearDown(harness.close);
    await harness.start();
    harness.controller.add(harness.listing(1));
    harness.onPost = (_) async =>
        response({'message': 'Temporary failure'}, 503);
    await expectLater(
      harness.controller.submit(await harness.review(), delivery),
      throwsA(isA<CommerceException>()),
    );
    final firstId = harness.sent.single['client_request_id'] as String;
    harness.onPost = null;
    harness.pendingStore.completionBlock = Completer<void>();
    harness.pendingStore.completionStarted = Completer<void>();
    final retry = harness.controller.retryPending();
    await harness.pendingStore.completionStarted!.future;
    harness.serverOrders = [orderData(requestId: firstId)];
    final refresh = harness.controller.refreshOrders();
    await Future<void>.delayed(Duration.zero);
    harness.pendingStore.completionBlock!.complete();
    await Future.wait([retry, refresh]);
    expect(harness.pendingStore.completionWrites, 1);
    expect(harness.controller.count, 0);
    harness.controller.add(harness.listing(1));
    harness.onPost = (_) async =>
        response({'message': 'Temporary failure'}, 503);
    await expectLater(
      harness.controller.submit(await harness.review(), delivery),
      throwsA(isA<CommerceException>()),
    );
    final nextId = harness.sent.last['client_request_id'];
    expect(nextId, isNot(firstId));
    expect(
      (harness.pendingStore.records.values.single['body']
          as Map)['client_request_id'],
      nextId,
    );
    expect(harness.controller.hasPending, true);
  });

  testWidgets(
    'pending retry click cannot act on another account after a delayed refresh',
    (tester) async {
      final harness = OrderHarness();
      addTearDown(harness.close);
      await harness.start();
      harness.controller.add(harness.listing(1));
      harness.onPost = (_) async =>
          response({'message': 'Temporary failure'}, 503);
      await expectLater(
        harness.controller.submit(await harness.review(), delivery),
        throwsA(isA<CommerceException>()),
      );
      final previous = harness.pendingStore.records.entries.single;
      final next = Map<String, dynamic>.from(
        jsonDecode(jsonEncode(previous.value)) as Map,
      );
      (next['body'] as Map)['client_request_id'] =
          '00000000-0000-4000-8000-111111111111';
      harness.pendingStore.records[previous.key.replaceFirst(
            RegExp(r'\.7$'),
            '.8',
          )] =
          next;
      final started = Completer<void>();
      final delayed = Completer<http.Response>();
      harness.onOrders = () {
        started.complete();
        return delayed.future;
      };
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LiveCartSection(
              controller: harness.controller,
              ensureAuthenticated: () async => true,
              onBrowse: () {},
              onProductChat: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Check and continue'));
      await tester.pump();
      expect(started.isCompleted, true);
      harness.loginUser = 8;
      await harness.api.login(
        email: 'another@example.com',
        password: 'password',
      );
      await harness.controller.restorePending();
      delayed.complete(
        response({'data': [], 'current_page': 1, 'last_page': 1}),
      );
      await tester.pumpAndSettle();
      expect(harness.sent, hasLength(1));
      expect(harness.controller.hasPending, true);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'checkout never submits previous account contact details after reauthentication',
    (tester) async {
      final harness = OrderHarness();
      addTearDown(harness.close);
      await harness.start();
      harness.controller.add(harness.listing(1));
      final review = await harness.review();
      await tester.pumpWidget(
        MaterialApp(
          home: LiveCheckoutPage(
            controller: harness.controller,
            review: review,
            ensureAuthenticated: () async {
              harness.loginUser = 8;
              await harness.api.login(
                email: 'another@example.com',
                password: 'password',
              );
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('order-phone')));
      await tester.enterText(
        find.byKey(const ValueKey('order-phone')),
        '+998901234567',
      );
      await tester.ensureVisible(find.byKey(const ValueKey('order-address')));
      await tester.enterText(
        find.byKey(const ValueKey('order-address')),
        'Private old address',
      );
      await tester.ensureVisible(find.byKey(const ValueKey('order-confirm')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('order-confirm')));
      await tester.pumpAndSettle();
      expect(harness.api.userId, 8);
      expect(harness.sent, isEmpty);
      expect(find.text('Private old address'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'checkout submits entered delivery details and opens the live order status',
    (tester) async {
      final harness = OrderHarness();
      addTearDown(harness.close);
      await harness.start();
      harness.controller.add(harness.listing(1));
      final review = await harness.review();
      await tester.pumpWidget(
        MaterialApp(
          home: LiveCheckoutPage(
            controller: harness.controller,
            review: review,
            ensureAuthenticated: () async => true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('order-phone')));
      await tester.enterText(
        find.byKey(const ValueKey('order-phone')),
        '+998901234567',
      );
      await tester.ensureVisible(find.byKey(const ValueKey('order-address')));
      await tester.enterText(
        find.byKey(const ValueKey('order-address')),
        'Tashkent, street 10',
      );
      await tester.ensureVisible(find.byKey(const ValueKey('order-confirm')));
      await tester.tap(find.byKey(const ValueKey('order-confirm')));
      await tester.pumpAndSettle();
      expect(harness.sent, hasLength(1));
      expect(harness.sent.single['delivery_address'], 'Tashkent, street 10');
      expect(harness.controller.count, 0);
      expect(find.byType(LiveOrderPage), findsOneWidget);
      expect(find.text('Confirmed'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'cart and checkout fit 320px width and keyboard with enlarged text',
    (tester) async {
      final harness = OrderHarness();
      addTearDown(harness.close);
      await harness.start();
      harness.controller.add(harness.listing(1));
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: Scaffold(
            body: LiveCartSection(
              controller: harness.controller,
              ensureAuthenticated: () async => true,
              onBrowse: () {},
              onProductChat: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final checkout = find.byKey(
        ValueKey('checkout-${harness.controller.groups.single.key}'),
      );
      await tester.ensureVisible(checkout);
      await tester.pumpAndSettle();
      await tester.tap(checkout);
      await tester.pumpAndSettle();
      expect(find.byType(LiveCheckoutPage), findsOneWidget);
      expect(tester.takeException(), isNull);
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      final formScroll = find
          .descendant(
            of: find.byKey(const ValueKey('order-checkout-scroll')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('order-phone')),
        150,
        scrollable: formScroll,
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('order-phone')),
        'wrong',
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('order-confirm')),
        150,
        scrollable: formScroll,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('order-confirm')));
      await tester.pumpAndSettle();
      expect(harness.sent, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
}
