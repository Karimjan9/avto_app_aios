import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';
import '../widgets/language_flag.dart';
import '../widgets/line_icon.dart';

class LanguageSelectionPage extends StatelessWidget {
  const LanguageSelectionPage({super.key, required this.onSave});

  final Future<bool> Function(AppLanguage) onSave;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF7F9FF),
    body: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEAF1FF), Color(0xFFF8FAFF), Color(0xFFFFF6EE)],
          stops: [0, .58, 1],
        ),
      ),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, bounds) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: bounds.maxHeight),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 30,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF3575F6),
                                    Color(0xFF2246C8),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(15),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x30366AF0),
                                    blurRadius: 18,
                                    offset: Offset(0, 7),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.directions_car_rounded,
                                color: Colors.white,
                                size: 27,
                              ),
                            ),
                            const SizedBox(width: 11),
                            const Text(
                              'Avto',
                              style: TextStyle(
                                fontSize: 29,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1.1,
                                color: Color(0xFF152744),
                              ),
                            ),
                            Container(
                              width: 7,
                              height: 7,
                              margin: const EdgeInsets.only(left: 3, top: 15),
                              decoration: const BoxDecoration(
                                color: Color(0xFFFF8C42),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 28),
                        const _LanguageHero(),
                        const SizedBox(height: 30),
                        LanguagePicker(firstLaunch: true, onSave: onSave),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _LanguageHero extends StatelessWidget {
  const _LanguageHero();

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 150,
    child: Center(
      child: SizedBox(
        width: 230,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 144,
              height: 144,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFFE1EBFF),
              ),
            ),
            Transform.rotate(
              angle: -.12,
              child: Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF4489FF), Color(0xFF3153D6)],
                  ),
                  borderRadius: BorderRadius.circular(34),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x403D6EE9),
                      blurRadius: 28,
                      offset: Offset(0, 15),
                    ),
                  ],
                ),
                child: const Center(
                  child: LineIcon(
                    LineIconType.language,
                    size: 67,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            Positioned(
              right: 10,
              top: 7,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF9655),
                  borderRadius: BorderRadius.circular(17),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x30FF9655),
                      blurRadius: 16,
                      offset: Offset(0, 7),
                    ),
                  ],
                ),
                child: const Text(
                  'Hi!',
                  style: TextStyle(
                    fontSize: 23,
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              bottom: 7,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1026428A),
                      blurRadius: 18,
                      offset: Offset(0, 5),
                    ),
                  ],
                ),
                child: const Text(
                  'Salom!',
                  style: TextStyle(
                    color: Color(0xFF315BD8),
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class LanguagePicker extends StatefulWidget {
  const LanguagePicker({
    super.key,
    this.initialLanguage,
    this.firstLaunch = false,
    required this.onSave,
  });

  final AppLanguage? initialLanguage;
  final bool firstLaunch;
  final Future<bool> Function(AppLanguage) onSave;

  @override
  State<LanguagePicker> createState() => _LanguagePickerState();
}

class _LanguagePickerState extends State<LanguagePicker> {
  late AppLanguage? _selected = widget.initialLanguage;
  AppLanguage? _pending;
  AppLanguage? _lastAttempt;
  bool _saving = false;
  bool _failed = false;

  Future<void> _save(AppLanguage language) async {
    if (_saving) return;
    setState(() {
      _pending = language;
      _lastAttempt = language;
      _saving = true;
      _failed = false;
    });
    var success = false;
    try {
      success = await widget.onSave(language);
    } catch (_) {
      success = false;
    }
    if (!mounted) return;
    setState(() {
      if (success) _selected = language;
      _pending = null;
      _saving = false;
      _failed = !success;
    });
  }

  @override
  Widget build(BuildContext context) {
    final language = _lastAttempt ?? _selected ?? AppLanguage.uzbek;
    String tr(AppText text) => text.inLanguage(language);
    return Padding(
      padding: widget.firstLaunch ? EdgeInsets.zero : const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr(widget.firstLaunch ? AppText.chooseLanguage : AppText.language),
            style: const TextStyle(
              fontSize: 30,
              height: 1.15,
              letterSpacing: -.9,
              fontWeight: FontWeight.w800,
              color: Color(0xFF142746),
            ),
          ),
          if (widget.firstLaunch) ...[
            const SizedBox(height: 10),
            const Text(
              'Выберите язык · Choose your language',
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: Color(0xFF7A879D),
              ),
            ),
          ],
          const SizedBox(height: 26),
          for (final option in AppLanguage.values) ...[
            if (option != AppLanguage.values.first) const SizedBox(height: 13),
            _LanguageCard(
              language: option,
              selected: _selected == option,
              saving: _pending == option,
              enabled: !_saving,
              onPressed: () => _save(option),
            ),
          ],
          const SizedBox(height: 23),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: LineIcon(
                  LineIconType.profile,
                  size: 16,
                  color: Color(0xFF6A88C1),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  tr(AppText.languageHint),
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.6,
                    color: Color(0xFF7A879D),
                  ),
                ),
              ),
            ],
          ),
          if (_failed) ...[
            const SizedBox(height: 16),
            Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEDE8),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  tr(AppText.saveError),
                  style: const TextStyle(
                    color: Color(0xFFA74738),
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LanguageCard extends StatefulWidget {
  const _LanguageCard({
    required this.language,
    required this.selected,
    required this.saving,
    required this.enabled,
    required this.onPressed,
  });

  final AppLanguage language;
  final bool selected;
  final bool saving;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  State<_LanguageCard> createState() => _LanguageCardState();
}

class _LanguageCardState extends State<_LanguageCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final accent = switch (widget.language) {
      AppLanguage.uzbek => const Color(0xFF159A84),
      AppLanguage.russian => const Color(0xFF3B6FE8),
      AppLanguage.english => const Color(0xFFED8951),
    };
    final highlighted = widget.selected || widget.saving || _pressed;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 150);
    return Semantics(
      selected: widget.selected,
      inMutuallyExclusiveGroup: true,
      child: AnimatedScale(
        scale: _pressed ? .98 : 1,
        duration: duration,
        child: AnimatedContainer(
          duration: duration,
          decoration: BoxDecoration(
            color: highlighted
                ? Color.alphaBlend(accent.withValues(alpha: .045), Colors.white)
                : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: highlighted
                  ? accent.withValues(alpha: .65)
                  : const Color(0xFFE8EDF6),
              width: 1.3,
            ),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: highlighted ? .12 : .045),
                blurRadius: highlighted ? 22 : 16,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: Listener(
            onPointerDown: widget.enabled
                ? (_) => setState(() => _pressed = true)
                : null,
            onPointerUp: (_) => setState(() => _pressed = false),
            onPointerCancel: (_) => setState(() => _pressed = false),
            child: TextButton(
              onPressed: widget.enabled ? widget.onPressed : null,
              style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(82),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 18,
                ),
                foregroundColor: const Color(0xFF1C2E4A),
                overlayColor: accent.withValues(alpha: .06),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                ),
              ),
              child: Row(
                children: [
                  LanguageFlag(widget.language),
                  const SizedBox(width: 17),
                  Expanded(
                    child: Text(
                      widget.language.nativeName,
                      style: const TextStyle(
                        color: Color(0xFF1C2E4A),
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -.3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: .09),
                      shape: BoxShape.circle,
                    ),
                    child: widget.saving
                        ? SizedBox.square(
                            dimension: 17,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: accent,
                              semanticsLabel: AppText.saving.inLanguage(
                                widget.language,
                              ),
                            ),
                          )
                        : Icon(
                            widget.selected
                                ? Icons.check_rounded
                                : Icons.arrow_forward_rounded,
                            color: accent,
                            size: 18,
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
}
