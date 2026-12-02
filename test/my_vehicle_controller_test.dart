import 'dart:async';
import 'dart:convert';

import 'package:avto_market/garage/my_vehicle_controller.dart';
import 'package:avto_market/garage/vehicle_api.dart';
import 'package:avto_market/garage/vehicle_models.dart';
import 'package:avto_market/garage/vehicle_store.dart';
import 'package:avto_market/marketplace_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

const engine = VehicleVariant(
  id: 30,
  makeId: 1,
  makeName: 'Chevrolet',
  modelId: 10,
  modelName: 'Onix',
  generationId: 20,
  generationName: 'II',
  yearFrom: 2020,
  yearTo: 2025,
  engineLabel: '1.2 л · Бензин',
);

class _Store implements VehicleStore {
  SavedVehicle? value;
  bool readFails = false, writeFails = false;
  int writes = 0;
  Completer<void>? writePending;
  @override
  Future<SavedVehicle?> read() async {
    if (readFails) throw StateError('read failed');
    return value;
  }

  @override
  Future<void> write(SavedVehicle? vehicle) async {
    writes++;
    if (writePending != null) await writePending!.future;
    if (writeFails) throw StateError('write failed');
    value = vehicle;
  }
}

class _Api extends VehicleCatalogApi {
  _Api({String? baseUrl}) : super(api: MarketplaceApi(baseUrl: baseUrl));
  Future<List<VehicleModel>> Function(int)? modelsHandler;
  Future<List<VehicleGeneration>> Function(int)? generationsHandler;
  Future<GaragePartsPage> Function(SavedVehicle, int)? partsHandler;
  @override
  Future<List<VehicleMake>> makes() async => [
    const VehicleMake(id: 1, name: 'Chevrolet'),
    const VehicleMake(id: 2, name: 'Kia'),
  ];
  @override
  Future<List<VehicleModel>> models(int makeId) async => modelsHandler != null
      ? modelsHandler!(makeId)
      : [
          const VehicleModel(id: 10, name: 'Onix'),
          const VehicleModel(id: 11, name: 'Tracker'),
        ];
  @override
  Future<List<VehicleGeneration>> generations(int modelId) async =>
      generationsHandler != null
      ? generationsHandler!(modelId)
      : [
          VehicleGeneration(
            id: 20,
            modelId: modelId,
            name: 'II',
            yearFrom: 2020,
            yearTo: 2025,
          ),
        ];
  @override
  Future<List<VehicleVariant>> variants(int generationId) async => [engine];
  @override
  Future<GaragePartsPage> parts(SavedVehicle vehicle, {int page = 1}) async =>
      partsHandler != null
      ? partsHandler!(vehicle, page)
      : const GaragePartsPage(items: [], currentPage: 1, lastPage: 1);
}

Future<void> _select(MyVehicleController controller, {int year = 2024}) async {
  await controller.startEditing();
  await controller.selectMake(controller.makes.first);
  await controller.selectModel(controller.models.first);
  controller.selectYear(year);
  controller.selectEngine(controller.engines.first);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Api api;
  late _Store store;
  late MyVehicleController controller;
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    api = _Api();
    store = _Store();
    controller = MyVehicleController(api: api, store: store);
  });
  tearDown(() {
    controller.dispose();
    api.api.close();
  });

  test(
    'hierarchy requires explicit year and engine and resets descendants',
    () async {
      await controller.startEditing();
      await controller.selectMake(controller.makes.first);
      await controller.selectModel(controller.models.first);
      expect(controller.years, [2025, 2024, 2023, 2022, 2021, 2020]);
      expect(controller.selectedYear, isNull);
      expect(controller.selectedEngine, isNull);
      expect(controller.canSave, isFalse);
      controller.selectYear(2024);
      expect(controller.selectedEngine, isNull);
      controller.selectEngine(engine);
      expect(controller.canSave, isTrue);
      controller.selectYear(2023);
      expect(controller.selectedEngine, isNull);
      await controller.selectMake(controller.makes.last);
      expect(controller.selectedModel, isNull);
      expect(controller.selectedYear, isNull);
      expect(controller.engines, isEmpty);
      expect(controller.canSave, isFalse);
    },
  );

  test(
    'late make and model results cannot restore obsolete draft choices',
    () async {
      await controller.startEditing();
      final oldModels = Completer<List<VehicleModel>>();
      api.modelsHandler = (id) => id == 1
          ? oldModels.future
          : Future.value([const VehicleModel(id: 99, name: 'K5')]);
      final first = controller.selectMake(controller.makes.first);
      await controller.selectMake(controller.makes.last);
      oldModels.complete([const VehicleModel(id: 10, name: 'Onix')]);
      await first;
      expect(controller.selectedMake!.id, 2);
      expect(controller.models.single.id, 99);

      api.modelsHandler = null;
      await controller.selectMake(controller.makes.first);
      final oldGenerations = Completer<List<VehicleGeneration>>();
      api.generationsHandler = (_) => oldGenerations.future;
      final pending = controller.selectModel(controller.models.first);
      await controller.selectMake(controller.makes.last);
      oldGenerations.complete([]);
      await pending;
      expect(controller.selectedModel, isNull);
      expect(controller.years, isEmpty);
      expect(controller.catalogLoading, isFalse);
    },
  );

  test(
    'failed read blocks save and remove until explicit successful retry',
    () async {
      store.value = SavedVehicle.fromVariant(engine, 2021);
      store.readFails = true;
      await _select(controller);
      expect(controller.storageError, isTrue);
      expect(controller.canSave, isFalse);
      expect(await controller.save(), isFalse);
      expect(await controller.remove(), isFalse);
      expect(store.writes, 0);
      store.readFails = false;
      await controller.load();
      expect(controller.saved!.year, 2021);
      await controller.startEditing();
      expect(controller.selectedYear, 2021);
      expect(controller.selectedEngine!.id, 30);
      expect(controller.canSave, isTrue);
    },
  );

  test(
    'failed writes preserve saved identity and concurrent removal is rejected',
    () async {
      store.value = SavedVehicle.fromVariant(engine, 2021);
      await _select(controller);
      store.writeFails = true;
      expect(await controller.save(), isFalse);
      expect(controller.saved!.year, 2021);
      expect(controller.storageError, isTrue);
      expect(await controller.remove(), isFalse);
      expect(controller.saved!.year, 2021);
      store.writeFails = false;
      store.writePending = Completer<void>();
      final saving = controller.save();
      expect(controller.saving, isTrue);
      final writes = store.writes;
      expect(await controller.remove(), isFalse);
      expect(await controller.save(), isFalse);
      expect(store.writes, writes);
      store.writePending!.complete();
      expect(await saving, isTrue);
      expect(controller.saved!.year, 2024);
      expect(await controller.remove(), isTrue);
      expect(controller.saved, isNull);
    },
  );

  test('matching parts are paginated and late responses discarded after changing vehicle', () async {
    store.value = SavedVehicle.fromVariant(engine, 2021);
    await controller.load();
    final pending = Completer<GaragePartsPage>();
    api.partsHandler = (_, _) => pending.future;
    final loading = controller.loadParts();
    expect(await controller.remove(), isTrue);
    pending.complete(
      const GaragePartsPage(
        items: [CompatiblePart(id: 5, name: 'Old result')],
        currentPage: 1,
        lastPage: 1,
      ),
    );
    await loading;
    expect(controller.parts, isEmpty);
    expect(controller.partsLoading, isFalse);

    await _select(controller);
    await controller.save();
    api.partsHandler = (_, page) async => GaragePartsPage(
      items: [CompatiblePart(id: page, name: 'Part $page')],
      currentPage: page,
      lastPage: 2,
    );
    await controller.loadParts();
    expect(controller.hasMoreParts, isTrue);
    await controller.loadParts(more: true);
    expect(controller.parts.map((p) => p.id), [1, 2]);
    expect(controller.hasMoreParts, isFalse);
    api.partsHandler = (_, _) => Future.error(StateError('offline'));
    await controller.loadParts();
    expect(controller.parts, isEmpty);
    expect(controller.partsError, isTrue);
  });

  test('preferences record survives controller recreation and rejects corrupt records', () async {
    final preferences = SharedPreferencesAsync();
    final persistence = PreferencesVehicleStore(
      scope: api.baseUri.toString(),
      preferences: preferences,
    );
    final value = SavedVehicle.fromVariant(engine, 2024);
    await persistence.write(value);
    final restored = await PreferencesVehicleStore(
      scope: api.baseUri.toString(),
      preferences: preferences,
    ).read();
    expect(restored!.id, 30);
    expect(restored.displayName, 'Chevrolet Onix');
    expect(restored.year, 2024);
    final raw =
        jsonDecode((await preferences.getString(persistence.key))!) as Map;
    expect(raw['version'], 1);
    await preferences.setString(persistence.key, '{broken');
    await expectLater(persistence.read(), throwsFormatException);
    await persistence.write(null);
    expect(await persistence.read(), isNull);
  });

  test(
    'confirmed corrupt-record reset is distinct from transient read errors',
    () async {
      store.readFails = true;
      await controller.load();
      expect(controller.storageCorrupted, isFalse);
      expect(await controller.resetCorruptStorage(), isFalse);
      expect(store.writes, 0);
      final preferences = SharedPreferencesAsync();
      final damagedStore = PreferencesVehicleStore(
        scope: api.baseUri.toString(),
        preferences: preferences,
      );
      await preferences.setString(damagedStore.key, '{broken');
      final damaged = MyVehicleController(api: api, store: damagedStore);
      addTearDown(damaged.dispose);
      await damaged.load();
      expect(damaged.storageCorrupted, isTrue);
      expect(await damaged.remove(), isFalse);
      expect(await damaged.resetCorruptStorage(), isTrue);
      expect(damaged.savedLoaded, isTrue);
      expect(damaged.storageError, isFalse);
      expect(damaged.saved, isNull);
    },
  );

  test(
    'default storage isolates catalog IDs by the complete API base URI',
    () async {
      final firstApi = _Api(baseUrl: 'https://market.example/api/v1');
      final secondApi = _Api(baseUrl: 'https://market.example/api/v2');
      addTearDown(firstApi.api.close);
      addTearDown(secondApi.api.close);
      final first = MyVehicleController(api: firstApi);
      final second = MyVehicleController(api: secondApi);
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      await _select(first, year: 2024);
      expect(await first.save(), isTrue);
      await second.load();
      expect(second.saved, isNull);
      await _select(second, year: 2023);
      expect(await second.save(), isTrue);
      final reopenedFirst = MyVehicleController(api: firstApi);
      addTearDown(reopenedFirst.dispose);
      await reopenedFirst.load();
      expect(reopenedFirst.saved!.year, 2024);
      expect(await second.remove(), isTrue);
      final stillFirst = MyVehicleController(api: firstApi);
      addTearDown(stillFirst.dispose);
      await stillFirst.load();
      expect(stillFirst.saved!.year, 2024);
    },
  );
}
