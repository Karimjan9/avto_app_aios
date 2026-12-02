import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../filters/market_filters.dart';
import '../l10n/app_strings.dart';
import '../widgets/category_switch.dart';
import '../widgets/filter_icon.dart';
import '../widgets/glass_surface.dart';
import '../widgets/line_icon.dart';

class MarketplaceFilterPage extends StatefulWidget {
  const MarketplaceFilterPage({super.key, required this.initial});

  final MarketFilters initial;

  @override
  State<MarketplaceFilterPage> createState() => _MarketplaceFilterPageState();
}

class _MarketplaceFilterPageState extends State<MarketplaceFilterPage> {
  late MarketFilters _draft = widget.initial;
  late final _partQuery = TextEditingController(text: _draft.parts.query);
  late final _partMin = TextEditingController(
    text: _draft.parts.minPrice?.toString(),
  );
  late final _partMax = TextEditingController(
    text: _draft.parts.maxPrice?.toString(),
  );
  late final _carMin = TextEditingController(
    text: _draft.cars.minPrice?.toString(),
  );
  late final _carMax = TextEditingController(
    text: _draft.cars.maxPrice?.toString(),
  );
  final _formScroll = ScrollController();
  AppText? _error;

  bool get _parts => _draft.category == MarketCategory.parts;

  @override
  void dispose() {
    for (final controller in [
      _partQuery,
      _partMin,
      _partMax,
      _carMin,
      _carMax,
    ]) {
      controller.dispose();
    }
    _formScroll.dispose();
    super.dispose();
  }

  void _update(MarketFilters value) => setState(() {
    _draft = value;
    _error = null;
  });

  void _reset() {
    FocusScope.of(context).unfocus();
    if (_parts) {
      _partQuery.clear();
      _partMin.clear();
      _partMax.clear();
      _update(_draft.copyWith(parts: const PartsFilters()));
    } else {
      _carMin.clear();
      _carMax.clear();
      _update(_draft.copyWith(cars: const CarsFilters()));
    }
  }

  void _apply() {
    FocusScope.of(context).unfocus();
    for (final category in [
      _draft.category,
      ...MarketCategory.values.where((value) => value != _draft.category),
    ]) {
      final parts = category == MarketCategory.parts;
      final minPrice = int.tryParse((parts ? _partMin : _carMin).text);
      final maxPrice = int.tryParse((parts ? _partMax : _carMax).text);
      if (minPrice != null && maxPrice != null && minPrice > maxPrice) {
        setState(() {
          _draft = _draft.copyWith(category: category);
          _error = AppText.invalidPriceRange;
        });
        return;
      }
    }
    final car = _draft.cars;
    if (car.minYear != null &&
        car.maxYear != null &&
        car.minYear! > car.maxYear!) {
      setState(() {
        _draft = _draft.copyWith(category: MarketCategory.cars);
        _error = AppText.invalidYearRange;
      });
      return;
    }
    Navigator.pop(
      context,
      _draft.copyWith(
        parts: _draft.parts.copyWith(
          query: _partQuery.text.trim(),
          minPrice: int.tryParse(_partMin.text),
          maxPrice: int.tryParse(_partMax.text),
        ),
        cars: car.copyWith(
          minPrice: int.tryParse(_carMin.text),
          maxPrice: int.tryParse(_carMax.text),
        ),
      ),
    );
  }

  Future<void> _chooseBrand() async {
    final value = await _choose<String>(
      title: context.tr(AppText.brand),
      options: MarketFilterOptions.brandsFor(
        _parts ? VehicleType.all : _draft.cars.vehicleType,
      ).map((brand) => (brand, brand)).toList(),
      selected: _parts ? _draft.parts.brand : _draft.cars.brand,
    );
    if (!mounted || value == null) return;
    final previous = _parts ? _draft.parts.brand : _draft.cars.brand;
    if (value.value == previous) return;
    _update(
      _parts
          ? _draft.copyWith(
              parts: _draft.parts.copyWith(brand: value.value, model: null),
            )
          : _draft.copyWith(
              cars: _draft.cars.copyWith(brand: value.value, model: null),
            ),
    );
  }

  Future<void> _chooseModel() async {
    final brand = _parts ? _draft.parts.brand : _draft.cars.brand;
    if (brand == null) return;
    final value = await _choose<String>(
      title: context.tr(AppText.model),
      options: MarketFilterOptions.modelsFor(brand)
          .map((model) => (model, model))
          .toList(),
      selected: _parts ? _draft.parts.model : _draft.cars.model,
    );
    if (!mounted || value == null) return;
    _update(
      _parts
          ? _draft.copyWith(parts: _draft.parts.copyWith(model: value.value))
          : _draft.copyWith(cars: _draft.cars.copyWith(model: value.value)),
    );
  }

  Future<void> _chooseRegion() async {
    final value = await _choose<String>(
      title: context.tr(AppText.region),
      allLabel: context.tr(AppText.allRegions),
      options: MarketFilterOptions.regions.entries
          .map((entry) => (entry.key, context.tr(entry.value)))
          .toList(),
      selected: _parts ? _draft.parts.region : _draft.cars.region,
    );
    if (!mounted || value == null) return;
    _update(
      _parts
          ? _draft.copyWith(parts: _draft.parts.copyWith(region: value.value))
          : _draft.copyWith(cars: _draft.cars.copyWith(region: value.value)),
    );
  }

  Future<void> _chooseYear(bool minimum) async {
    final now = DateTime.now().year;
    final value = await _choose<int>(
      title: context.tr(minimum ? AppText.fromYear : AppText.toYear),
      options: List.generate(
        now - 1950 + 1,
        (index) => (now - index, '${now - index}'),
      ),
      selected: minimum ? _draft.cars.minYear : _draft.cars.maxYear,
    );
    if (!mounted || value == null) return;
    _update(
      _draft.copyWith(
        cars: minimum
            ? _draft.cars.copyWith(minYear: value.value)
            : _draft.cars.copyWith(maxYear: value.value),
      ),
    );
  }

  Future<_Selection<T>?> _choose<T>({
    required String title,
    required List<(T, String)> options,
    T? selected,
    String? allLabel,
  }) {
    FocusScope.of(context).unfocus();
    return showModalBottomSheet<_Selection<T>>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: GlassSurface(
            radius: 26,
            highlighted: true,
            child: SizedBox(
              height: (MediaQuery.sizeOf(sheetContext).height * .7).clamp(
                220.0,
                540.0,
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 32,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFC7CAD3),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: context.tr(AppText.closeSearch),
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: const Icon(Icons.close_rounded, size: 22),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.only(bottom: 12),
                      children: [
                        for (final option in <(T?, String)>[
                          (null, allLabel ?? context.tr(AppText.all)),
                          ...options,
                        ])
                          ListTile(
                            key: ValueKey(
                              'filter-choice-${option.$1 ?? 'all'}',
                            ),
                            title: Text(
                              option.$2,
                              style: const TextStyle(fontSize: 15),
                            ),
                            selected: selected == option.$1,
                            selectedColor: const Color(0xFF202631),
                            selectedTileColor: Colors.white.withValues(
                              alpha: .5,
                            ),
                            trailing: selected == option.$1
                                ? const FilterIcon(
                                    FilterIconType.check,
                                    size: 20,
                                  )
                                : null,
                            onTap: () => Navigator.pop(
                              sheetContext,
                              _Selection<T>(option.$1),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF0F1F7),
    body: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF5F6FB), Color(0xFFECEEF6), Color(0xFFF3F4F9)],
          stops: [0, .55, 1],
        ),
      ),
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      IconButton(
                        key: const ValueKey('filter-back'),
                        tooltip: context.tr(AppText.back),
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 21,
                        ),
                        style: IconButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(36, 44),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          context.tr(AppText.filters),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -.5,
                            color: Color(0xFF252932),
                          ),
                        ),
                      ),
                      TextButton(
                        key: const ValueKey('filter-reset'),
                        onPressed: _reset,
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFF242831),
                          padding: const EdgeInsets.symmetric(horizontal: 7),
                        ),
                        child: Text(
                          context.tr(AppText.reset),
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _Segments<MarketCategory>(
                    prefix: 'filter-category',
                    value: _draft.category,
                    options: {
                      for (final value in MarketCategory.values)
                        value: context.tr(value.text),
                    },
                    onChanged: (value) {
                      FocusScope.of(context).unfocus();
                      if (_formScroll.hasClients) _formScroll.jumpTo(0);
                      _update(_draft.copyWith(category: value));
                    },
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: SingleChildScrollView(
                      key: const ValueKey('filter-form-scroll'),
                      controller: _formScroll,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.only(bottom: 16),
                      child: _parts ? _partsForm(context) : _carsForm(context),
                    ),
                  ),
                  if (_error != null)
                    Padding(
                      key: const ValueKey('filter-validation-error'),
                      padding: const EdgeInsets.only(top: 8, bottom: 8),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          context.tr(_error!),
                          style: const TextStyle(
                            fontSize: 12,
                            height: 1.3,
                            color: Color(0xFFB43E3B),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 6),
                  FilledButton(
                    key: const ValueKey('filter-apply'),
                    onPressed: _apply,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF3C3E45),
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(50),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                      elevation: 2,
                      shadowColor: const Color(0x26313442),
                    ),
                    child: Text(
                      context.tr(AppText.showResults),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _partsForm(BuildContext context) {
    final parts = _draft.parts;
    final categories = {
      PartCategory.engine: (AppText.engine, FilterIconType.engine),
      PartCategory.body: (AppText.body, FilterIconType.body),
      PartCategory.tyres: (AppText.tyres, FilterIconType.tyres),
      PartCategory.suspension: (AppText.suspension, FilterIconType.suspension),
      PartCategory.electrics: (AppText.electrics, FilterIconType.electrics),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label(AppText.category),
        _VisualChoice(
          key: const ValueKey('part-category-all'),
          label: context.tr(AppText.allParts),
          icon: FilterIconType.allParts,
          selected: parts.partCategory == PartCategory.all,
          onPressed: () => _update(
            _draft.copyWith(
              parts: parts.copyWith(partCategory: PartCategory.all),
            ),
          ),
          height: 48,
        ),
        const SizedBox(height: 10),
        for (var row = 0; row < (categories.length + 1) ~/ 2; row++) ...[
          if (row != 0) const SizedBox(height: 10),
          Row(
            children: [
              for (var column = 0; column < 2; column++) ...[
                if (column != 0) const SizedBox(width: 10),
                Expanded(
                  child: Builder(
                    builder: (context) {
                      if (row * 2 + column >= categories.length) {
                        return const SizedBox.shrink();
                      }
                      final category = categories.keys.elementAt(
                        row * 2 + column,
                      );
                      final option = categories[category]!;
                      return _VisualChoice(
                        key: ValueKey('part-category-${category.name}'),
                        label: context.tr(option.$1),
                        icon: option.$2,
                        selected: parts.partCategory == category,
                        onPressed: () => _update(
                          _draft.copyWith(
                            parts: parts.copyWith(partCategory: category),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ],
        _section(AppText.condition, _condition(parts.condition, true)),
        _section(
          AppText.forCar,
          Column(
            children: [
              _brandModel(parts.brand, parts.model),
              const SizedBox(height: 8),
              _input(
                controller: _partQuery,
                fieldKey: 'filter-part-query',
                hint: context.tr(AppText.nameOrArticle),
                search: true,
              ),
            ],
          ),
        ),
        _section(AppText.priceSum, _prices(_partMin, _partMax)),
        _section(AppText.region, _region(parts.region)),
        _section(AppText.seller, _seller(parts.seller, true)),
      ],
    );
  }

  Widget _carsForm(BuildContext context) {
    final cars = _draft.cars;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label(AppText.vehicleType),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _VisualChoice(
              key: const ValueKey('vehicle-type-all'),
              label: context.tr(AppText.all),
              selected: cars.vehicleType == VehicleType.all,
              height: 44,
              onPressed: () => _vehicleType(VehicleType.all),
            ),
            const SizedBox(width: 10),
            for (final type in [VehicleType.passenger, VehicleType.truck]) ...[
              if (type == VehicleType.truck) const SizedBox(width: 10),
              Expanded(
                child: _VisualChoice(
                  key: ValueKey('vehicle-type-${type.name}'),
                  label: context.tr(
                    type == VehicleType.passenger
                        ? AppText.passengerCars
                        : AppText.trucks,
                  ),
                  icon: type == VehicleType.passenger
                      ? FilterIconType.passenger
                      : FilterIconType.truck,
                  selected: cars.vehicleType == type,
                  vertical: true,
                  height: 104,
                  onPressed: () => _vehicleType(type),
                ),
              ),
            ],
          ],
        ),
        _section(AppText.condition, _condition(cars.condition, false)),
        _section(
          AppText.saleFormat,
          _Segments<SaleFormat>(
            prefix: 'filter-sale',
            value: cars.saleFormat,
            options: {
              SaleFormat.all: context.tr(AppText.all),
              SaleFormat.listing: context.tr(AppText.listings),
              SaleFormat.auction: context.tr(AppText.auction),
            },
            onChanged: (value) => _update(
              _draft.copyWith(cars: cars.copyWith(saleFormat: value)),
            ),
          ),
        ),
        _section(AppText.seller, _seller(cars.seller, false)),
        const SizedBox(height: 12),
        _brandModel(cars.brand, cars.model),
        _section(AppText.priceSum, _prices(_carMin, _carMax)),
        _section(
          AppText.yearOfManufacture,
          Row(
            children: [
              Expanded(
                child: _SelectField(
                  key: const ValueKey('filter-min-year'),
                  label:
                      cars.minYear?.toString() ?? context.tr(AppText.fromYear),
                  onPressed: () => _chooseYear(true),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _SelectField(
                  key: const ValueKey('filter-max-year'),
                  label: cars.maxYear?.toString() ?? context.tr(AppText.toYear),
                  onPressed: () => _chooseYear(false),
                ),
              ),
            ],
          ),
        ),
        _section(AppText.region, _region(cars.region)),
      ],
    );
  }

  void _vehicleType(VehicleType value) {
    var cars = _draft.cars.copyWith(vehicleType: value);
    if (!MarketFilterOptions.brandsFor(value).contains(cars.brand)) {
      cars = cars.copyWith(brand: null, model: null);
    }
    _update(_draft.copyWith(cars: cars));
  }

  Widget _label(AppText text) => Padding(
    padding: const EdgeInsets.only(bottom: 5),
    child: Text(
      context.tr(text),
      style: const TextStyle(
        fontSize: 16,
        height: 1.2,
        fontWeight: FontWeight.w700,
        letterSpacing: -.2,
        color: Color(0xFF171B22),
      ),
    ),
  );
  Widget _section(AppText text, Widget child) => Padding(
    padding: const EdgeInsets.only(top: 9),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [_label(text), child],
    ),
  );

  Widget _condition(ItemCondition value, bool parts) =>
      _Segments<ItemCondition>(
        prefix: 'filter-condition',
        value: value,
        options: {
          ItemCondition.all: context.tr(AppText.all),
          ItemCondition.newItems: context.tr(AppText.newItems),
          ItemCondition.used: context.tr(
            parts ? AppText.usedParts : AppText.usedCars,
          ),
        },
        onChanged: (value) => _update(
          parts
              ? _draft.copyWith(parts: _draft.parts.copyWith(condition: value))
              : _draft.copyWith(cars: _draft.cars.copyWith(condition: value)),
        ),
      );

  Widget _seller(SellerType value, bool parts) => _Segments<SellerType>(
    prefix: 'filter-seller',
    value: value,
    options: {
      SellerType.all: context.tr(AppText.all),
      SellerType.private: context.tr(AppText.privateSellers),
      SellerType.business: context.tr(
        parts ? AppText.stores : AppText.carDealers,
      ),
    },
    onChanged: (value) => _update(
      parts
          ? _draft.copyWith(parts: _draft.parts.copyWith(seller: value))
          : _draft.copyWith(cars: _draft.cars.copyWith(seller: value)),
    ),
  );

  Widget _brandModel(String? brand, String? model) => Row(
    children: [
      Expanded(
        child: _SelectField(
          key: const ValueKey('filter-brand'),
          label: brand ?? context.tr(AppText.brand),
          onPressed: _chooseBrand,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: _SelectField(
          key: const ValueKey('filter-model'),
          label: model ?? context.tr(AppText.model),
          hint: brand == null ? context.tr(AppText.chooseBrandFirst) : null,
          onPressed: brand == null ? null : _chooseModel,
        ),
      ),
    ],
  );

  Widget _prices(
    TextEditingController minimum,
    TextEditingController maximum,
  ) => Row(
    children: [
      Expanded(
        child: _input(
          controller: minimum,
          fieldKey: 'filter-min-price',
          hint: context.tr(AppText.fromPrice),
          numeric: true,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: _input(
          controller: maximum,
          fieldKey: 'filter-max-price',
          hint: context.tr(AppText.toPrice),
          numeric: true,
        ),
      ),
    ],
  );

  Widget _region(String? code) => _SelectField(
    key: const ValueKey('filter-region'),
    label: code == null
        ? context.tr(AppText.allRegions)
        : context.tr(MarketFilterOptions.regions[code] ?? AppText.allRegions),
    leading: FilterIconType.location,
    trailing: FilterIconType.chevronRight,
    onPressed: _chooseRegion,
  );

  Widget _input({
    required TextEditingController controller,
    required String fieldKey,
    required String hint,
    bool numeric = false,
    bool search = false,
  }) => _FieldSurface(
    child: TextField(
      key: ValueKey(fieldKey),
      controller: controller,
      keyboardType: numeric ? TextInputType.number : TextInputType.text,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => FocusScope.of(context).unfocus(),
      inputFormatters: numeric
          ? [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(15),
            ]
          : null,
      onChanged: (_) {
        if (_error != null) setState(() => _error = null);
      },
      style: const TextStyle(
        fontSize: 14,
        height: 1.15,
        color: Color(0xFF30343D),
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFF797D89), fontSize: 14),
        border: InputBorder.none,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 13,
          vertical: 10,
        ),
        prefixIcon: search
            ? const Padding(
                padding: EdgeInsets.only(left: 13, right: 10),
                child: LineIcon(
                  LineIconType.search,
                  size: 19,
                  color: Color(0xFF626977),
                ),
              )
            : null,
        prefixIconConstraints: const BoxConstraints(minWidth: 39),
      ),
    ),
  );
}

class _Selection<T> {
  const _Selection(this.value);
  final T? value;
}

class _FieldSurface extends StatelessWidget {
  const _FieldSurface({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 42),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xB3FFFFFF), Color(0x40FFFFFF)],
      ),
      borderRadius: BorderRadius.circular(11),
      border: Border.all(color: const Color(0xFFD8DCE7)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x08626D8A),
          blurRadius: 5,
          offset: Offset(0, 2),
        ),
      ],
    ),
    child: child,
  );
}

class _SelectField extends StatelessWidget {
  const _SelectField({
    super.key,
    required this.label,
    required this.onPressed,
    this.leading,
    this.trailing = FilterIconType.chevronDown,
    this.hint,
  });
  final String label;
  final VoidCallback? onPressed;
  final FilterIconType? leading;
  final FilterIconType trailing;
  final String? hint;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: hint ?? label,
    child: _FieldSurface(
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          minimumSize: const Size.fromHeight(42),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          foregroundColor: const Color(0xFF363B46),
          disabledForegroundColor: const Color(0xFF8C919D),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
          ),
        ),
        child: Row(
          children: [
            if (leading != null) ...[
              FilterIcon(leading!, size: 21),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
            const SizedBox(width: 6),
            FilterIcon(
              trailing,
              size: 17,
              color: onPressed == null
                  ? const Color(0xFF989DAA)
                  : const Color(0xFF535A68),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Segments<T extends Enum> extends StatelessWidget {
  const _Segments({
    required this.prefix,
    required this.value,
    required this.options,
    required this.onChanged,
  });
  final String prefix;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    height: 40,
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: const Color(0xFFE3E5ED),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Colors.white.withValues(alpha: .9)),
    ),
    child: LayoutBuilder(
      builder: (context, bounds) {
        final width = bounds.maxWidth / options.length;
        final duration = MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 240);
        return Stack(
          children: [
            AnimatedPositioned(
              duration: duration,
              curve: Curves.easeOutCubic,
              left: options.keys.toList().indexOf(value) * width,
              top: 0,
              bottom: 0,
              width: width,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFFFDFDFF),
                  borderRadius: BorderRadius.circular(9),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x20606C85),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
            Row(
              children: [
                for (final option in options.entries)
                  Expanded(
                    child: Semantics(
                      key: ValueKey('$prefix-${option.key.name}'),
                      selected: value == option.key,
                      inMutuallyExclusiveGroup: true,
                      child: TextButton(
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          onChanged(option.key);
                        },
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          minimumSize: const Size.fromHeight(34),
                          foregroundColor: const Color(0xFF242831),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                        child: Text(
                          option.value,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.05,
                            fontWeight: value == option.key
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    ),
  );
}

class _VisualChoice extends StatelessWidget {
  const _VisualChoice({
    super.key,
    required this.label,
    required this.selected,
    required this.onPressed,
    this.icon,
    this.vertical = false,
    this.height = 54,
  });
  final String label;
  final bool selected;
  final VoidCallback onPressed;
  final FilterIconType? icon;
  final bool vertical;
  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    inMutuallyExclusiveGroup: true,
    child: AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 160),
      constraints: BoxConstraints(minHeight: height),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xCFFFFFFF), Color(0x50FFFFFF)],
        ),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: selected ? const Color(0xFF30343D) : Colors.white,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Color(selected ? 0x0C343F57 : 0x08646E88),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: TextButton(
        onPressed: () {
          HapticFeedback.selectionClick();
          onPressed();
        },
        style: TextButton.styleFrom(
          padding: EdgeInsets.symmetric(
            horizontal: icon == null ? 13 : 12,
            vertical: vertical ? 12 : 10,
          ),
          minimumSize: Size(48, height - 3),
          foregroundColor: const Color(0xFF20242D),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: vertical
            ? Stack(
                alignment: Alignment.topRight,
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (icon != null) FilterIcon(icon!, size: 52),
                        const SizedBox(height: 8),
                        Text(
                          label,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (selected) _check(),
                ],
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    FilterIcon(icon!, size: 30),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ] else
                    Text(label, style: const TextStyle(fontSize: 14)),
                  if (selected && icon != null) ...[
                    const SizedBox(width: 6),
                    _check(),
                  ],
                ],
              ),
      ),
    ),
  );

  Widget _check() => Container(
    width: 18,
    height: 18,
    alignment: Alignment.center,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      color: Color(0xFF2C3039),
    ),
    child: const FilterIcon(
      FilterIconType.check,
      size: 13,
      color: Colors.white,
    ),
  );
}
