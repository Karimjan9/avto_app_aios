import 'package:material_ui/material_ui.dart';

import '../garage/my_vehicle_controller.dart';
import '../garage/vehicle_models.dart';
import '../garage/vehicle_text.dart';
import '../l10n/app_strings.dart';
import '../marketplace_api.dart';
import '../widgets/glass_surface.dart';
import '../widgets/profile_icon.dart';

const _ink = Color(0xFF202731);
const _muted = Color(0xFF6C7481);

class MyVehicleCard extends StatelessWidget {
  const MyVehicleCard({
    super.key,
    required this.controller,
    required this.onTap,
  });
  final MyVehicleController controller;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => GlassSurface(
      radius: 24,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const ValueKey('profile-my-vehicle'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const _CarEmblem(size: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        VehicleText.title.of(context),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          color: _ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        controller.saved?.displayName ??
                            VehicleText.choose.of(context),
                        style: const TextStyle(color: _muted, fontSize: 13),
                      ),
                      if (controller.saved != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          '${controller.saved!.year} · ${controller.saved!.engineLabel}',
                          style: const TextStyle(color: _muted, fontSize: 12),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const ProfileIcon(ProfileIconType.chevron, size: 19),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class MyVehiclePage extends StatefulWidget {
  const MyVehiclePage({
    super.key,
    required this.controller,
    this.onOpenListing,
  });
  final MyVehicleController controller;
  final ValueChanged<Listing>? onOpenListing;

  @override
  State<MyVehiclePage> createState() => _MyVehiclePageState();
}

class _MyVehiclePageState extends State<MyVehiclePage> {
  MyVehicleController get _controller => widget.controller;
  bool _editing = false;
  bool _booting = true;
  Future<void> Function()? _retryWrite;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initialize());
  }

  Future<void> _initialize() async {
    await _controller.load();
    if (!mounted) return;
    setState(() {
      _editing = _controller.saved == null;
      _booting = false;
    });
    if (_editing) {
      await _controller.startEditing();
    } else {
      await _controller.loadParts();
    }
  }

  Future<void> _edit() async {
    _retryWrite = null;
    _controller.clearStorageWriteError();
    setState(() => _editing = true);
    await _controller.startEditing();
  }

  Future<void> _save() async {
    _retryWrite = _save;
    if (await _controller.save() && mounted) {
      _retryWrite = null;
      setState(() => _editing = false);
      await _controller.loadParts();
    }
  }

  Future<void> _remove() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(VehicleText.removeTitle.of(context)),
        content: Text(VehicleText.removeHint.of(context)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(VehicleText.cancel.of(context)),
          ),
          TextButton(
            key: const ValueKey('my-vehicle-confirm-remove'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(VehicleText.remove.of(context)),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) await _removeConfirmed();
  }

  Future<void> _removeConfirmed() async {
    _retryWrite = _removeConfirmed;
    if (await _controller.remove() && mounted) {
      _retryWrite = null;
      await _edit();
    }
  }

  Future<void> _resetCorruptStorage() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(VehicleText.resetTitle.of(context)),
        content: Text(VehicleText.resetHint.of(context)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(VehicleText.cancel.of(context)),
          ),
          TextButton(
            key: const ValueKey('my-vehicle-confirm-reset'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(VehicleText.reset.of(context)),
          ),
        ],
      ),
    );
    if (confirmed == true &&
        mounted &&
        await _controller.resetCorruptStorage() &&
        mounted) {
      await _edit();
    }
  }

  void _cancelEditing() {
    _retryWrite = null;
    _controller.clearStorageWriteError();
    setState(() => _editing = false);
  }

  Future<void> _pick<T>({
    required String title,
    required List<T> options,
    required String Function(T) label,
    required void Function(T) onSelected,
  }) async {
    final result = await showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF1F3F7),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) =>
          _ChoiceSheet<T>(title: title, options: options, label: label),
    );
    if (result != null && mounted) onSelected(result);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) => Scaffold(
      backgroundColor: const Color(0xFFEDEFF5),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF1F3F7),
        surfaceTintColor: Colors.transparent,
        title: Text(VehicleText.title.of(context)),
      ),
      body: SafeArea(
        top: false,
        child: _booting || _controller.loadingSaved
            ? const Center(child: CircularProgressIndicator(color: _muted))
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                children: [
                  if (_controller.storageError) ...[
                    _Notice(
                      text: VehicleText.storageError.of(context),
                      onRetry: _retryWrite ?? _initialize,
                    ),
                    if (_controller.storageCorrupted)
                      TextButton(
                        key: const ValueKey('my-vehicle-reset'),
                        onPressed: _controller.saving
                            ? null
                            : _resetCorruptStorage,
                        child: Text(VehicleText.reset.of(context)),
                      ),
                    const SizedBox(height: 14),
                  ],
                  if (_editing) ..._editor(context) else ..._overview(context),
                  const SizedBox(height: 20),
                  Text(
                    VehicleText.local.of(context),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, color: _muted),
                  ),
                ],
              ),
      ),
    ),
  );

  List<Widget> _editor(BuildContext context) {
    final c = _controller;
    final ready = !c.catalogLoading && !c.saving;
    return [
      GlassSurface(
        radius: 28,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _CarEmblem(size: 64),
              const SizedBox(height: 14),
              Text(
                VehicleText.choose.of(context),
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: _ink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                VehicleText.intro.of(context),
                style: const TextStyle(color: _muted, height: 1.5),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 18),
      if (c.catalogLoading)
        const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: LinearProgressIndicator(color: _muted),
        ),
      if (c.catalogError) ...[
        _Notice(
          text: VehicleText.catalogError.of(context),
          onRetry: c.startEditing,
        ),
        const SizedBox(height: 12),
      ],
      GlassSurface(
        radius: 24,
        child: Column(
          children: [
            _VehicleField(
              fieldKey: 'make',
              number: '01',
              title: VehicleText.make.of(context),
              value: c.selectedMake?.name ?? VehicleText.select.of(context),
              onTap: ready
                  ? () => _pick<VehicleMake>(
                      title: VehicleText.make.of(context),
                      options: c.makes,
                      label: (value) => value.name,
                      onSelected: c.selectMake,
                    )
                  : null,
            ),
            const Divider(height: 1, indent: 18, endIndent: 18),
            _VehicleField(
              fieldKey: 'model',
              number: '02',
              title: VehicleText.model.of(context),
              value:
                  c.selectedModel?.name ??
                  (c.selectedMake == null
                      ? VehicleText.firstMake.of(context)
                      : VehicleText.select.of(context)),
              onTap: ready && c.selectedMake != null
                  ? () => _pick<VehicleModel>(
                      title: VehicleText.model.of(context),
                      options: c.models,
                      label: (value) => value.name,
                      onSelected: c.selectModel,
                    )
                  : null,
            ),
            const Divider(height: 1, indent: 18, endIndent: 18),
            _VehicleField(
              fieldKey: 'year',
              number: '03',
              title: VehicleText.year.of(context),
              value:
                  c.selectedYear?.toString() ??
                  (c.selectedModel == null
                      ? VehicleText.firstModel.of(context)
                      : VehicleText.select.of(context)),
              onTap: ready && c.selectedModel != null
                  ? () => _pick<int>(
                      title: VehicleText.year.of(context),
                      options: c.years,
                      label: (value) => '$value',
                      onSelected: c.selectYear,
                    )
                  : null,
            ),
            const Divider(height: 1, indent: 18, endIndent: 18),
            _VehicleField(
              fieldKey: 'engine',
              number: '04',
              title: VehicleText.engine.of(context),
              value: c.selectedEngine == null
                  ? (c.selectedYear == null
                        ? VehicleText.firstYear.of(context)
                        : VehicleText.select.of(context))
                  : _engineLabel(c.selectedEngine!),
              onTap: ready && c.selectedYear != null
                  ? () => _pick<VehicleVariant>(
                      title: VehicleText.engine.of(context),
                      options: c.engines,
                      label: _engineLabel,
                      onSelected: c.selectEngine,
                    )
                  : null,
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      FilledButton(
        key: const ValueKey('my-vehicle-save'),
        onPressed: c.canSave && !c.saving ? _save : null,
        style: FilledButton.styleFrom(
          backgroundColor: _ink,
          minimumSize: const Size(0, 52),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(
            (c.saving ? VehicleText.saving : VehicleText.save).of(context),
          ),
        ),
      ),
      if (c.saved != null)
        TextButton(
          key: const ValueKey('my-vehicle-cancel'),
          onPressed: c.saving ? null : _cancelEditing,
          child: Text(VehicleText.cancel.of(context)),
        ),
    ];
  }

  String _engineLabel(VehicleVariant value) =>
      '${value.engineLabel} · ${value.generationName}';

  List<Widget> _overview(BuildContext context) {
    final c = _controller;
    final vehicle = c.saved;
    if (vehicle == null) return [];
    return [
      GlassSurface(
        radius: 28,
        highlighted: true,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _CarEmblem(size: 72),
              const SizedBox(height: 16),
              Text(
                vehicle.displayName,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                '${vehicle.year} · ${vehicle.engineLabel}',
                style: const TextStyle(fontSize: 16, color: _muted),
              ),
              const SizedBox(height: 5),
              Text(
                vehicle.generationName,
                style: const TextStyle(fontSize: 13, color: _muted),
              ),
              if (vehicle.isDemo)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    VehicleText.demo.of(context),
                    style: const TextStyle(color: _muted),
                  ),
                ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton.icon(
                    key: const ValueKey('my-vehicle-edit'),
                    onPressed: c.saving ? null : _edit,
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    label: Text(VehicleText.edit.of(context)),
                  ),
                  TextButton(
                    key: const ValueKey('my-vehicle-remove'),
                    onPressed: c.saving ? null : _remove,
                    child: Text(
                      VehicleText.remove.of(context),
                      style: const TextStyle(color: _muted),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 26),
      Text(
        VehicleText.parts.of(context),
        style: const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: _ink,
        ),
      ),
      const SizedBox(height: 8),
      Text(
        VehicleText.fitHint.of(context),
        style: const TextStyle(fontSize: 13, color: _muted, height: 1.4),
      ),
      const SizedBox(height: 16),
      for (final part in c.parts)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _PartCard(
            part: part,
            onTap: () => Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (_) => _PartOffersPage(
                  controller: c,
                  part: part,
                  onOpenListing: widget.onOpenListing,
                ),
              ),
            ),
          ),
        ),
      if (c.partsLoading)
        const Padding(
          padding: EdgeInsets.all(18),
          child: Center(child: CircularProgressIndicator(color: _muted)),
        ),
      if (c.partsError)
        _Notice(
          text: VehicleText.partsError.of(context),
          onRetry: () => c.loadParts(more: c.parts.isNotEmpty),
        ),
      if (!c.partsLoading && !c.partsError && c.parts.isEmpty)
        _EmptyState(
          icon: Icons.settings_outlined,
          text: VehicleText.noParts.of(context),
        ),
      if (!c.partsLoading && !c.partsError && c.hasMoreParts)
        OutlinedButton(
          key: const ValueKey('my-vehicle-more-parts'),
          onPressed: () => c.loadParts(more: true),
          child: Text(VehicleText.more.of(context)),
        ),
    ];
  }
}

class _CarEmblem extends StatelessWidget {
  const _CarEmblem({required this.size});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .7),
      borderRadius: BorderRadius.circular(size * .31),
      border: Border.all(color: Colors.white),
    ),
    alignment: Alignment.center,
    child: ProfileIcon(ProfileIconType.car, size: size * .62, color: _ink),
  );
}

class _VehicleField extends StatelessWidget {
  const _VehicleField({
    required this.fieldKey,
    required this.number,
    required this.title,
    required this.value,
    this.onTap,
  });
  final String fieldKey, number, title, value;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      key: ValueKey('my-vehicle-$fieldKey'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
        child: Row(
          children: [
            ExcludeSemantics(
              child: Text(
                number,
                style: const TextStyle(color: _muted, fontSize: 12),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontSize: 12, color: _muted),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    value,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                      color: onTap == null ? _muted : _ink,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.expand_more_rounded,
              size: 20,
              color: onTap == null ? const Color(0xFFABB0B9) : _muted,
            ),
          ],
        ),
      ),
    ),
  );
}

class _ChoiceSheet<T> extends StatefulWidget {
  const _ChoiceSheet({
    required this.title,
    required this.options,
    required this.label,
  });
  final String title;
  final List<T> options;
  final String Function(T) label;
  @override
  State<_ChoiceSheet<T>> createState() => _ChoiceSheetState<T>();
}

class _ChoiceSheetState<T> extends State<_ChoiceSheet<T>> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final options = widget.options
        .where(
          (value) => widget
              .label(value)
              .toLowerCase()
              .contains(_query.toLowerCase().trim()),
        )
        .toList();
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .67,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 8, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: MaterialLocalizations.of(context)
                          .closeButtonTooltip,
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: TextField(
                  key: const ValueKey('my-vehicle-choice-search'),
                  onChanged: (value) => setState(() => _query = value),
                  decoration: InputDecoration(
                    hintText: VehicleText.search.of(context),
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: .65),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: options.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            (widget.options.isEmpty
                                    ? VehicleText.noOptions
                                    : VehicleText.noSearch)
                                .of(context),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : ListView.builder(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        itemCount: options.length,
                        itemBuilder: (context, index) => ListTile(
                          title: Text(widget.label(options[index])),
                          onTap: () => Navigator.pop(context, options[index]),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, required this.onRetry});
  final String text;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => GlassSurface(
    radius: 20,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, color: _muted, size: 20),
          const SizedBox(height: 7),
          Text(text, style: const TextStyle(color: _muted, height: 1.4)),
          TextButton(
            onPressed: onRetry,
            child: Text(VehicleText.retry.of(context)),
          ),
        ],
      ),
    ),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => GlassSurface(
    radius: 24,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
      child: Column(
        children: [
          Icon(icon, color: _muted, size: 32),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted, height: 1.5),
          ),
        ],
      ),
    ),
  );
}

class _PartCard extends StatelessWidget {
  const _PartCard({required this.part, required this.onTap});
  final CompatiblePart part;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GlassSurface(
    radius: 24,
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey('my-vehicle-part-${part.id}'),
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ProductImage(url: part.imageUrl),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          part.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                            color: _ink,
                          ),
                        ),
                        if (part.brand != null && part.brand!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              part.brand!,
                              style: const TextStyle(
                                color: _muted,
                                fontSize: 13,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 13),
              const _FitBadge(),
              const SizedBox(height: 10),
              Text(
                VehicleText.viewOffers.of(context),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: _ink,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _ProductImage extends StatelessWidget {
  const _ProductImage({this.url});
  final String? url;
  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(
      color: const Color(0xFFE2E6ED),
      child: Center(
        child: Icon(
          Icons.settings_outlined,
          size: 29,
          color: _muted,
          semanticLabel: VehicleText.photo.of(context),
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: 68,
        height: 68,
        child: url == null
            ? fallback
            : Image.network(
                url!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}

class _FitBadge extends StatelessWidget {
  const _FitBadge();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: const Color(0xFFE5EEE8),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.check_circle_outline_rounded,
          size: 15,
          color: Color(0xFF45644F),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            VehicleText.fits.of(context),
            style: const TextStyle(
              fontSize: 11,
              color: Color(0xFF45644F),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

class _PartOffersPage extends StatefulWidget {
  const _PartOffersPage({
    required this.controller,
    required this.part,
    this.onOpenListing,
  });
  final MyVehicleController controller;
  final CompatiblePart part;
  final ValueChanged<Listing>? onOpenListing;
  @override
  State<_PartOffersPage> createState() => _PartOffersPageState();
}

class _PartOffersPageState extends State<_PartOffersPage> {
  List<Listing> _offers = [];
  bool _loading = false, _error = false, _more = false;
  int _page = 0;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final result = await widget.controller.api.offers(
        widget.part.id,
        page: more ? _page + 1 : 1,
      );
      final entries = (result.data['data'] as List)
          .map(
            (value) => Listing.fromJson(
              Map<String, dynamic>.from(value as Map),
              widget.controller.api.baseUri,
            ),
          )
          .toList();
      final meta = result.data['meta'] as Map? ?? {};
      final page =
          (meta['current_page'] as num?)?.toInt() ?? (more ? _page + 1 : 1);
      final last = (meta['last_page'] as num?)?.toInt() ?? page;
      if (!mounted) return;
      setState(() {
        _offers = {
          for (final listing in [...(more ? _offers : <Listing>[]), ...entries])
            listing.id: listing,
        }.values.toList();
        _page = page;
        _more = page < last;
      });
    } catch (_) {
      if (mounted) setState(() => _error = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFEDEFF5),
    appBar: AppBar(
      title: Text(VehicleText.offers.of(context)),
      backgroundColor: const Color(0xFFF1F3F7),
      surfaceTintColor: Colors.transparent,
    ),
    body: SafeArea(
      top: false,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            widget.part.name,
            style: const TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w800,
              color: _ink,
            ),
          ),
          const SizedBox(height: 14),
          const Align(alignment: Alignment.centerLeft, child: _FitBadge()),
          const SizedBox(height: 20),
          for (final listing in _offers)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: GlassSurface(
                radius: 22,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: ValueKey('my-vehicle-offer-${listing.id}'),
                    onTap: widget.onOpenListing == null
                        ? null
                        : () => widget.onOpenListing!(listing),
                    borderRadius: BorderRadius.circular(22),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _ProductImage(url: listing.imageUrl),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  listing.title,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: _ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _price(context, listing),
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: _ink,
                            ),
                          ),
                          if ((listing.businessName ?? listing.sellerName ?? '')
                              .isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 5),
                              child: Text(
                                listing.businessName ?? listing.sellerName!,
                                style: const TextStyle(color: _muted),
                              ),
                            ),
                          if (listing.city.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                listing.city,
                                style: const TextStyle(color: _muted),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator(color: _muted)),
            ),
          if (_error)
            _Notice(
              text: VehicleText.offersError.of(context),
              onRetry: () => _load(more: _offers.isNotEmpty),
            ),
          if (!_loading && !_error && _offers.isEmpty)
            _EmptyState(
              icon: Icons.storefront_outlined,
              text: VehicleText.noOffers.of(context),
            ),
          if (!_loading && !_error && _more)
            OutlinedButton(
              key: const ValueKey('my-vehicle-more-offers'),
              onPressed: () => _load(more: true),
              child: Text(VehicleText.more.of(context)),
            ),
        ],
      ),
    ),
  );

  String _price(BuildContext context, Listing listing) {
    final amount = listing.formattedPrice;
    return listing.currency == 'UZS'
        ? '${amount.substring(0, amount.lastIndexOf(' '))} ${context.tr(AppText.sumCurrency)}'
        : amount;
  }
}
