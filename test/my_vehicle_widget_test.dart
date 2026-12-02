import 'package:avto_market/garage/my_vehicle_controller.dart';
import 'package:avto_market/garage/vehicle_api.dart';
import 'package:avto_market/garage/vehicle_models.dart';
import 'package:avto_market/garage/vehicle_store.dart';
import 'package:avto_market/marketplace_api.dart';
import 'package:avto_market/screens/my_vehicle.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

const _variant = VehicleVariant(
  id: 41,
  makeId: 1,
  makeName: 'Chevrolet',
  modelId: 11,
  modelName: 'Cobalt',
  generationId: 21,
  generationName: 'Generation II',
  yearFrom: 2021,
  yearTo: 2023,
  engineLabel: '1.5',
);

class _MemoryStore implements VehicleStore {
  _MemoryStore([this.value]);
  SavedVehicle? value;
  bool failRead = false, failWrite = false, corrupted = false;
  @override
  Future<SavedVehicle?> read() async {
    if (corrupted) throw const FormatException('Damaged saved vehicle');
    if (failRead) throw StateError('Device storage unavailable');
    return value;
  }

  @override
  Future<void> write(SavedVehicle? vehicle) async {
    if (failWrite) throw StateError('Device storage unavailable');
    value = vehicle;
    corrupted = false;
  }
}

class _Catalog extends VehicleCatalogApi {
  _Catalog() : super(api: MarketplaceApi());
  bool failMakes = false, failParts = false, failOffers = false;
  final partsPages = <int>[];
  final offerPages = <int>[];

  @override
  Future<List<VehicleMake>> makes() async {
    if (failMakes) throw StateError('Offline');
    return const [
      VehicleMake(id: 1, name: 'Chevrolet'),
      VehicleMake(id: 2, name: 'Toyota'),
    ];
  }

  @override
  Future<List<VehicleModel>> models(int makeId) async => makeId == 1
      ? const [VehicleModel(id: 11, name: 'Cobalt')]
      : const [VehicleModel(id: 12, name: 'Camry')];
  @override
  Future<List<VehicleGeneration>> generations(int modelId) async => const [
    VehicleGeneration(
      id: 21,
      modelId: 11,
      name: 'Generation II',
      yearFrom: 2021,
      yearTo: 2023,
    ),
  ];
  @override
  Future<List<VehicleVariant>> variants(int generationId) async => const [
    _variant,
  ];
  @override
  Future<GaragePartsPage> parts(SavedVehicle vehicle, {int page = 1}) async {
    partsPages.add(page);
    if (failParts) throw StateError('Offline');
    return GaragePartsPage(
      items: [
        CompatiblePart(
          id: 100 + page,
          name: page == 1 ? 'Brake pads' : 'Headlight',
          brand: 'Catalog brand',
        ),
      ],
      currentPage: page,
      lastPage: 2,
    );
  }

  @override
  Future<MarketplaceResponse> offers(int partId, {int page = 1}) async {
    offerPages.add(page);
    if (failOffers) throw StateError('Offline');
    return MarketplaceResponse({
      'data': [
        {
          'id': 200 + page,
          'title': 'Offer $page',
          'price': 240000,
          'currency': 'UZS',
          'city': 'Bukhara',
          'section': 'parts',
          'seller': {'id': 3, 'name': 'Real seller'},
        },
      ],
      'meta': {'current_page': page, 'last_page': 2},
    });
  }
}

Future<void> _show(
  WidgetTester tester,
  MyVehicleController controller, {
  ValueChanged<Listing>? onOpenListing,
  double scale = 1,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: MyVehiclePage(controller: controller, onOpenListing: onOpenListing),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapKey(WidgetTester tester, String value) async {
  final finder = find.byKey(ValueKey(value));
  await _reveal(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _reveal(
  WidgetTester tester,
  Finder finder, {
  double delta = 180,
}) async {
  await tester.scrollUntilVisible(
    finder,
    delta,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await Scrollable.ensureVisible(tester.element(finder), alignment: .5);
  await tester.pumpAndSettle();
}

Future<void> _choose(WidgetTester tester, String field, String choice) async {
  await _tapKey(tester, 'my-vehicle-$field');
  await tester.tap(find.widgetWithText(ListTile, choice));
  await tester.pumpAndSettle();
}

Future<void> _completeDraft(WidgetTester tester) async {
  await _choose(tester, 'make', 'Chevrolet');
  await _choose(tester, 'model', 'Cobalt');
  await _choose(tester, 'year', '2022');
  await _choose(tester, 'engine', '1.5 · Generation II');
}

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  testWidgets(
    '320px profile flow saves all four choices and survives reopen at large text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = _Catalog();
      addTearDown(api.api.close);
      final store = _MemoryStore();
      final controller = MyVehicleController(api: api, store: store);
      addTearDown(controller.dispose);
      await _show(tester, controller, scale: 1.5);
      await _reveal(tester, find.byKey(const ValueKey('my-vehicle-model')));
      expect(
        tester
            .widget<InkWell>(find.byKey(const ValueKey('my-vehicle-model')))
            .onTap,
        isNull,
      );
      await _completeDraft(tester);
      await _tapKey(tester, 'my-vehicle-save');
      expect(store.value?.year, 2022);
      expect(store.value?.id, 41);
      expect(controller.saved?.displayName, 'Chevrolet Cobalt');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      final reopened = MyVehicleController(api: api, store: store);
      addTearDown(reopened.dispose);
      await _show(tester, reopened, scale: 1.5);
      expect(find.text('Chevrolet Cobalt'), findsOneWidget);
      await _tapKey(tester, 'my-vehicle-part-101');
      expect(find.text('Offer 1'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'editing is a draft, cancel preserves saved vehicle and removal requires confirmation',
    (tester) async {
      final api = _Catalog();
      addTearDown(api.api.close);
      final store = _MemoryStore(SavedVehicle.fromVariant(_variant, 2022));
      final controller = MyVehicleController(api: api, store: store);
      addTearDown(controller.dispose);
      await _show(tester, controller);
      await _tapKey(tester, 'my-vehicle-edit');
      await _choose(tester, 'make', 'Toyota');
      expect(controller.selectedModel, isNull);
      expect(store.value?.makeName, 'Chevrolet');
      await _tapKey(tester, 'my-vehicle-cancel');
      expect(find.text('Chevrolet Cobalt'), findsOneWidget);
      await _tapKey(tester, 'my-vehicle-remove');
      expect(find.text('Remove this vehicle?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(store.value, isNotNull);
      await _tapKey(tester, 'my-vehicle-remove');
      await tester.tap(find.byKey(const ValueKey('my-vehicle-confirm-remove')));
      await tester.pumpAndSettle();
      expect(store.value, isNull);
      expect(find.text('Choose your vehicle'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'save failure keeps all selections and Retry retries the same save',
    (tester) async {
      final api = _Catalog();
      addTearDown(api.api.close);
      final store = _MemoryStore()..failWrite = true;
      final controller = MyVehicleController(api: api, store: store);
      addTearDown(controller.dispose);
      await _show(tester, controller);
      await _completeDraft(tester);
      await _tapKey(tester, 'my-vehicle-save');
      expect(store.value, isNull);
      expect(controller.selectedEngine?.id, 41);
      store.failWrite = false;
      await _reveal(tester, find.text('Retry'), delta: -180);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(store.value?.id, 41);
      expect(find.text('Chevrolet Cobalt'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'read errors cannot overwrite saved vehicle and recover through Retry',
    (tester) async {
      final api = _Catalog();
      addTearDown(api.api.close);
      final store = _MemoryStore(SavedVehicle.fromVariant(_variant, 2022))
        ..failRead = true;
      final controller = MyVehicleController(api: api, store: store);
      addTearDown(controller.dispose);
      await _show(tester, controller);
      expect(
        find.text('Could not read or save your vehicle. Please try again.'),
        findsOneWidget,
      );
      expect(controller.canSave, isFalse);
      expect(find.byKey(const ValueKey('my-vehicle-reset')), findsNothing);
      store.failRead = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Chevrolet Cobalt'), findsOneWidget);
      expect(store.value?.id, 41);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'corrupt saved selection resets only after explicit confirmation',
    (tester) async {
      final api = _Catalog();
      addTearDown(api.api.close);
      final store = _MemoryStore(SavedVehicle.fromVariant(_variant, 2022))
        ..corrupted = true;
      final controller = MyVehicleController(api: api, store: store);
      addTearDown(controller.dispose);
      await _show(tester, controller);
      await _tapKey(tester, 'my-vehicle-reset');
      expect(find.text('Reset the saved selection?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(store.value, isNotNull);
      await _tapKey(tester, 'my-vehicle-reset');
      await tester.tap(find.byKey(const ValueKey('my-vehicle-confirm-reset')));
      await tester.pumpAndSettle();
      expect(store.value, isNull);
      expect(controller.savedLoaded, isTrue);
      expect(controller.storageCorrupted, isFalse);
      expect(find.text('Choose your vehicle'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'catalog retries, searched options and narrow on-screen keyboard remain usable',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      final api = _Catalog()..failMakes = true;
      addTearDown(api.api.close);
      final controller = MyVehicleController(api: api, store: _MemoryStore());
      addTearDown(controller.dispose);
      await _show(tester, controller, scale: 1.5);
      api.failMakes = false;
      await _reveal(tester, find.text('Retry'));
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      await _tapKey(tester, 'my-vehicle-make');
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      await tester.enterText(
        find.byKey(const ValueKey('my-vehicle-choice-search')),
        'chev',
      );
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ListTile, 'Toyota'), findsNothing);
      await tester.tap(find.widgetWithText(ListTile, 'Chevrolet'));
      await tester.pumpAndSettle();
      expect(controller.selectedMake?.name, 'Chevrolet');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'exact fitment parts and seller offers paginate with real listing navigation',
    (tester) async {
      final api = _Catalog();
      addTearDown(api.api.close);
      final controller = MyVehicleController(
        api: api,
        store: _MemoryStore(SavedVehicle.fromVariant(_variant, 2022)),
      );
      addTearDown(controller.dispose);
      var opened = 0;
      await _show(
        tester,
        controller,
        onOpenListing: (listing) => opened = listing.id,
      );
      await _tapKey(tester, 'my-vehicle-more-parts');
      expect(api.partsPages, [1, 2]);
      expect(controller.parts.map((part) => part.id), [101, 102]);
      await _tapKey(tester, 'my-vehicle-part-102');
      expect(find.text('Fits your vehicle'), findsOneWidget);
      api.failOffers = true;
      await _tapKey(tester, 'my-vehicle-more-offers');
      expect(find.text('Offer 1'), findsOneWidget);
      api.failOffers = false;
      await tester.ensureVisible(find.text('Retry'));
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(api.offerPages, [1, 2, 2]);
      await _tapKey(tester, 'my-vehicle-offer-202');
      expect(opened, 202);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'profile card updates immediately after shared controller saves and removes',
    (tester) async {
      final api = _Catalog();
      addTearDown(api.api.close);
      final controller = MyVehicleController(
        api: api,
        store: _MemoryStore(SavedVehicle.fromVariant(_variant, 2022)),
      );
      addTearDown(controller.dispose);
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MyVehicleCard(controller: controller, onTap: () => taps++),
          ),
        ),
      );
      await controller.load();
      await tester.pumpAndSettle();
      expect(find.text('Chevrolet Cobalt'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('profile-my-vehicle')));
      expect(taps, 1);
      await controller.remove();
      await tester.pumpAndSettle();
      expect(find.text('Choose your vehicle'), findsOneWidget);
      expect(find.text('Chevrolet Cobalt'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
