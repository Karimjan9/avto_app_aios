import 'package:material_ui/material_ui.dart';

import '../commerce/commerce_api.dart';
import '../commerce/commerce_text.dart';
import '../favorites/favorites_text.dart';
import '../l10n/app_strings.dart';
import '../l10n/app_language.dart';
import '../settings/language_controller.dart';
import '../widgets/glass_surface.dart';

class CommerceLoginPage extends StatefulWidget {
  const CommerceLoginPage({super.key, required this.api});
  final CommerceApi api;
  @override
  State<CommerceLoginPage> createState() => _CommerceLoginPageState();
}

class _CommerceLoginPageState extends State<CommerceLoginPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _register = false, _busy = false, _obscure = true;
  CommerceText? _error;
  @override
  void dispose() {
    for (final field in [_name, _email, _password, _confirmation]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_register) {
        await widget.api.register(
          name: _name.text,
          email: _email.text,
          password: _password.text,
        );
      } else {
        await widget.api.login(email: _email.text, password: _password.text);
      }
      if (mounted) Navigator.pop(context, true);
    } on CommerceException catch (error) {
      if (mounted) {
        setState(
          () => _error = error.statusCode == 422
              ? (_register
                    ? CommerceText.registerError
                    : CommerceText.loginError)
              : CommerceText.networkError,
        );
      }
    } catch (_) {
      if (mounted) setState(() => _error = CommerceText.networkError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF0F2F7),
    appBar: AppBar(title: Text(CommerceText.authTitle.of(context))),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: AutofillGroup(
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.account_circle_outlined,
                    size: 58,
                    color: Color(0xFF4F5662),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    CommerceText.authHint.of(context),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      color: Color(0xFF5F6672),
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (_register) ...[
                    TextFormField(
                      key: const ValueKey('account-name'),
                      controller: _name,
                      enabled: !_busy,
                      autofillHints: const [AutofillHints.name],
                      maxLength: 120,
                      decoration: InputDecoration(
                        labelText: CommerceText.name.of(context),
                      ),
                      validator: (v) => (v?.trim().length ?? 0) < 2
                          ? CommerceText.requiredField.of(context)
                          : null,
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    key: const ValueKey('account-email'),
                    controller: _email,
                    enabled: !_busy,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    autocorrect: false,
                    decoration: InputDecoration(
                      labelText: CommerceText.email.of(context),
                    ),
                    validator: (v) =>
                        RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                            .hasMatch(v?.trim() ?? '')
                        ? null
                        : CommerceText.invalidEmail.of(context),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const ValueKey('account-password'),
                    controller: _password,
                    enabled: !_busy,
                    obscureText: _obscure,
                    maxLength: 72,
                    enableSuggestions: false,
                    autocorrect: false,
                    autofillHints: [
                      _register
                          ? AutofillHints.newPassword
                          : AutofillHints.password,
                    ],
                    decoration: InputDecoration(
                      labelText: CommerceText.password.of(context),
                      helperText: _register
                          ? CommerceText.passwordHint.of(context)
                          : null,
                      helperMaxLines: 2,
                      suffixIcon: IconButton(
                        onPressed: () => setState(() => _obscure = !_obscure),
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) {
                        return CommerceText.requiredField.of(context);
                      }
                      if (_register &&
                          (v.length < 8 ||
                              !RegExp(r'[A-Za-z]').hasMatch(v) ||
                              !RegExp(r'[0-9]').hasMatch(v))) {
                        return CommerceText.passwordHint.of(context);
                      }
                      return null;
                    },
                  ),
                  if (_register) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const ValueKey('account-confirm-password'),
                      controller: _confirmation,
                      enabled: !_busy,
                      obscureText: true,
                      enableSuggestions: false,
                      autocorrect: false,
                      decoration: InputDecoration(
                        labelText: CommerceText.confirmPassword.of(context),
                      ),
                      validator: (v) => v == _password.text
                          ? null
                          : CommerceText.passwordMismatch.of(context),
                    ),
                  ],
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text(
                        _error!.of(context),
                        style: const TextStyle(color: Color(0xFF9E363B)),
                      ),
                    ),
                  const SizedBox(height: 24),
                  FilledButton(
                    key: const ValueKey('account-submit'),
                    onPressed: _busy ? null : _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF343A44),
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: _busy
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            (_register
                                    ? CommerceText.signUp
                                    : CommerceText.signIn)
                                .of(context),
                          ),
                  ),
                  TextButton(
                    key: const ValueKey('account-toggle-mode'),
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                            _register = !_register;
                            _error = null;
                            _form.currentState?.reset();
                          }),
                    child: Text(
                      (_register ? CommerceText.signIn : CommerceText.signUp)
                          .of(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class CommerceAccountSection extends StatelessWidget {
  const CommerceAccountSection({
    super.key,
    required this.api,
    required this.ensureAuthenticated,
    required this.onOrders,
    required this.onChats,
    this.favoriteCount = 0,
    this.onFavorites,
    this.vehicleSection,
  });
  final CommerceApi api;
  final Future<bool> Function() ensureAuthenticated;
  final VoidCallback onOrders, onChats;
  final int favoriteCount;
  final VoidCallback? onFavorites;
  final Widget? vehicleSection;

  Future<void> _language(BuildContext context) async {
    final settings = LanguageScope.of(context);
    final selected = await showModalBottomSheet<AppLanguage>(
      context: context,
      backgroundColor: const Color(0xFFF0F2F7),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final value in AppLanguage.values)
              ListTile(
                title: Text(switch (value) {
                  AppLanguage.uzbek => 'O‘zbekcha',
                  AppLanguage.russian => 'Русский',
                  AppLanguage.english => 'English',
                }),
                trailing: settings.language == value
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.pop(context, value),
              ),
          ],
        ),
      ),
    );
    if (selected != null) await settings.select(selected);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: api,
    builder: (context, _) => ListView(
      padding: const EdgeInsets.symmetric(vertical: 20),
      children: [
        Text(
          context.tr(AppText.profile),
          style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 20),
        GlassSurface(
          radius: 24,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(
                  Icons.person_outline,
                  size: 48,
                  color: Color(0xFF4F5662),
                ),
                const SizedBox(height: 12),
                Text(
                  api.isAuthenticated
                      ? api.userName ?? ''
                      : CommerceText.authTitle.of(context),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  api.isAuthenticated
                      ? api.userEmail ?? ''
                      : CommerceText.authHint.of(context),
                  textAlign: TextAlign.center,
                ),
                if (!api.isAuthenticated) ...[
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => ensureAuthenticated(),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF343A44),
                    ),
                    child: Text(CommerceText.signIn.of(context)),
                  ),
                ],
                if (api.sessionPersistenceFailed)
                  Text(CommerceText.sessionOnly.of(context)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        if (vehicleSection != null) ...[
          vehicleSection!,
          const SizedBox(height: 18),
        ],
        GlassSurface(
          radius: 22,
          child: Column(
            children: [
              ListTile(
                key: const ValueKey('account-favorites'),
                leading: const Icon(Icons.favorite_border_rounded),
                title: Text(context.tr(AppText.favorites)),
                subtitle: Text(FavoritesText.device.of(context)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$favoriteCount',
                      key: const ValueKey('account-favorites-count'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(width: 6),
                    const Icon(Icons.chevron_right),
                  ],
                ),
                onTap: onFavorites,
              ),
              ListTile(
                key: const ValueKey('account-orders'),
                leading: const Icon(Icons.inventory_2_outlined),
                title: Text(CommerceText.myOrders.of(context)),
                trailing: const Icon(Icons.chevron_right),
                onTap: onOrders,
              ),
              ListTile(
                leading: const Icon(Icons.chat_bubble_outline),
                title: Text(context.tr(AppText.chats)),
                trailing: const Icon(Icons.chevron_right),
                onTap: onChats,
              ),
              ListTile(
                leading: const Icon(Icons.language),
                title: Text(context.tr(AppText.language)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _language(context),
              ),
              if (api.isAuthenticated)
                ListTile(
                  key: const ValueKey('account-logout'),
                  leading: const Icon(Icons.logout),
                  title: Text(CommerceText.signOut.of(context)),
                  onTap: api.logout,
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
