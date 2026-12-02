import 'package:flutter/foundation.dart';

import 'vehicle_api.dart';
import 'vehicle_models.dart';
import 'vehicle_store.dart';

class MyVehicleController extends ChangeNotifier {
  MyVehicleController({required this.api, VehicleStore? store})
    : _store = store ?? PreferencesVehicleStore(scope: api.baseUri.toString());
  final VehicleCatalogApi api;
  final VehicleStore _store;
  SavedVehicle? saved;
  bool loadingSaved = false,
      savedLoaded = false,
      storageError = false,
      saving = false;
  bool storageCorrupted = false;
  bool catalogLoading = false, catalogError = false;
  List<VehicleMake> makes = [];
  List<VehicleModel> models = [];
  List<int> years = [];
  List<VehicleVariant> engines = [];
  VehicleMake? selectedMake;
  VehicleModel? selectedModel;
  int? selectedYear;
  VehicleVariant? selectedEngine;
  List<CompatiblePart> parts = [];
  bool partsLoading = false, partsError = false, hasMoreParts = false;
  int _draftRevision = 0, _partsRevision = 0, _partsPage = 0;
  bool _disposed = false, _readFailed = false;
  List<VehicleVariant> _modelVariants = [];
  Future<void>? _loading;

  bool get canSave =>
      !_disposed &&
      savedLoaded &&
      !_readFailed &&
      !loadingSaved &&
      !saving &&
      !catalogLoading &&
      !catalogError &&
      selectedMake != null &&
      selectedModel != null &&
      selectedYear != null &&
      selectedEngine != null &&
      selectedEngine!.makeId == selectedMake!.id &&
      selectedEngine!.modelId == selectedModel!.id &&
      selectedEngine!.includesYear(selectedYear!);

  Future<void> load() {
    if (_disposed) return Future.value();
    if (savedLoaded && !_readFailed) return Future.value();
    return _loading ??= _load().whenComplete(() => _loading = null);
  }

  Future<void> _load() async {
    loadingSaved = true;
    storageError = false;
    _emit();
    try {
      final value = await _store.read();
      if (_disposed) return;
      saved = value;
      savedLoaded = true;
      _readFailed = false;
      storageCorrupted = false;
      _clearParts();
    } catch (error) {
      if (_disposed) return;
      storageError = true;
      _readFailed = true;
      storageCorrupted = error is FormatException;
    } finally {
      loadingSaved = false;
      _emit();
    }
  }

  Future<void> startEditing() async {
    if (_disposed || saving) return;
    final revision = ++_draftRevision;
    catalogLoading = true;
    catalogError = false;
    makes = [];
    selectedMake = null;
    _resetModel();
    _emit();
    await load();
    if (!_current(revision)) return;
    try {
      final values = await api.makes();
      if (!_current(revision)) return;
      makes = values;
      final previous = saved;
      if (previous != null) {
        selectedMake = _find(makes, (v) => v.id == previous.makeId);
        if (selectedMake != null) {
          final availableModels = await api.models(selectedMake!.id);
          if (!_current(revision)) return;
          models = availableModels;
          selectedModel = _find(models, (v) => v.id == previous.modelId);
          if (selectedModel != null) {
            final variants = await _variantsForModel(selectedModel!.id);
            if (!_current(revision)) return;
            _setVariants(variants);
            if (years.contains(previous.year)) {
              selectedYear = previous.year;
              engines = _modelVariants
                  .where((v) => v.includesYear(previous.year))
                  .toList();
              selectedEngine = _find(engines, (v) => v.id == previous.id);
            }
          }
        }
      }
    } catch (_) {
      if (_current(revision)) catalogError = true;
    } finally {
      if (_current(revision)) {
        catalogLoading = false;
        _emit();
      }
    }
  }

  Future<void> selectMake(VehicleMake value) async {
    if (saving || _disposed || !makes.any((v) => v.id == value.id)) return;
    final revision = ++_draftRevision;
    selectedMake = value;
    _resetModel();
    catalogLoading = true;
    catalogError = false;
    _emit();
    try {
      final result = await api.models(value.id);
      if (_current(revision)) models = result;
    } catch (_) {
      if (_current(revision)) catalogError = true;
    } finally {
      if (_current(revision)) {
        catalogLoading = false;
        _emit();
      }
    }
  }

  Future<void> selectModel(VehicleModel value) async {
    if (saving || _disposed || !models.any((v) => v.id == value.id)) return;
    final revision = ++_draftRevision;
    selectedModel = value;
    _resetYear();
    catalogLoading = true;
    catalogError = false;
    _emit();
    try {
      final result = await _variantsForModel(value.id);
      if (_current(revision)) _setVariants(result);
    } catch (_) {
      if (_current(revision)) catalogError = true;
    } finally {
      if (_current(revision)) {
        catalogLoading = false;
        _emit();
      }
    }
  }

  Future<List<VehicleVariant>> _variantsForModel(int modelId) async {
    final generations = await api.generations(modelId);
    final values = <VehicleVariant>[];
    for (var start = 0; start < generations.length; start += 4) {
      final end = (start + 4).clamp(0, generations.length);
      final lists = await Future.wait(
        generations.sublist(start, end).map((v) => api.variants(v.id)),
      );
      values.addAll(lists.expand((v) => v));
    }
    if (values.any((v) => v.modelId != modelId)) {
      throw const FormatException('Vehicle model mismatch');
    }
    return values;
  }

  void _setVariants(List<VehicleVariant> values) {
    _modelVariants = values;
    final available = <int>{};
    for (final variant in values) {
      for (
        var year = variant.yearFrom;
        year <= (variant.yearTo ?? DateTime.now().year + 1);
        year++
      ) {
        available.add(year);
      }
    }
    years = available.toList()..sort((a, b) => b.compareTo(a));
  }

  void selectYear(int value) {
    if (_disposed || saving || catalogLoading || !years.contains(value)) return;
    selectedYear = value;
    selectedEngine = null;
    engines = _modelVariants.where((v) => v.includesYear(value)).toList();
    _emit();
  }

  void selectEngine(VehicleVariant value) {
    if (_disposed ||
        saving ||
        catalogLoading ||
        !engines.any((v) => v.id == value.id)) {
      return;
    }
    selectedEngine = value;
    _emit();
  }

  Future<bool> save() async {
    if (!canSave) return false;
    return _persist(SavedVehicle.fromVariant(selectedEngine!, selectedYear!));
  }

  Future<bool> remove() async {
    if (!savedLoaded || _readFailed || loadingSaved || saving || _disposed) {
      return false;
    }
    return _persist(null);
  }

  void clearStorageWriteError() {
    if (_readFailed || _disposed || saving) return;
    storageError = false;
    _emit();
  }

  /// Only an explicitly confirmed reset may discard an unreadable local record.
  /// A temporary storage I/O failure never grants this recovery path.
  Future<bool> resetCorruptStorage() async {
    if (!storageCorrupted ||
        !_readFailed ||
        loadingSaved ||
        saving ||
        _disposed) {
      return false;
    }
    final success = await _persist(null);
    if (success && !_disposed) {
      _readFailed = false;
      storageCorrupted = false;
      savedLoaded = true;
      _emit();
    }
    return success;
  }

  Future<bool> _persist(SavedVehicle? value) async {
    saving = true;
    storageError = false;
    _emit();
    try {
      await _store.write(value);
      if (_disposed) return false;
      saved = value;
      _clearParts();
      return true;
    } catch (_) {
      if (!_disposed) storageError = true;
      return false;
    } finally {
      saving = false;
      _emit();
    }
  }

  Future<void> loadParts({bool more = false}) async {
    final vehicle = saved;
    if (vehicle == null ||
        _disposed ||
        (more && (partsLoading || !hasMoreParts))) {
      return;
    }
    final revision = ++_partsRevision;
    final page = more ? _partsPage + 1 : 1;
    if (!more) {
      parts = [];
      hasMoreParts = false;
      _partsPage = 0;
    }
    partsLoading = true;
    partsError = false;
    _emit();
    try {
      final result = await api.parts(vehicle, page: page);
      if (_disposed || revision != _partsRevision) return;
      final items = {for (final item in parts) item.id: item};
      for (final item in result.items) {
        items[item.id] = item;
      }
      parts = items.values.toList();
      _partsPage = result.currentPage;
      hasMoreParts = result.currentPage < result.lastPage;
    } catch (_) {
      if (!_disposed && revision == _partsRevision) partsError = true;
    } finally {
      if (!_disposed && revision == _partsRevision) {
        partsLoading = false;
        _emit();
      }
    }
  }

  void _clearParts() {
    _partsRevision++;
    parts = [];
    partsLoading = false;
    partsError = false;
    hasMoreParts = false;
    _partsPage = 0;
  }

  void _resetModel() {
    models = [];
    selectedModel = null;
    _resetYear();
  }

  void _resetYear() {
    years = [];
    selectedYear = null;
    engines = [];
    selectedEngine = null;
    _modelVariants = [];
  }

  bool _current(int revision) => !_disposed && revision == _draftRevision;
  T? _find<T>(List<T> values, bool Function(T) test) {
    for (final value in values) {
      if (test(value)) return value;
    }
    return null;
  }

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _draftRevision++;
    _partsRevision++;
    super.dispose();
  }
}
