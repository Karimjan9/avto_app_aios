import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../cart/cart_controller.dart' show cartMoney;
import '../l10n/app_strings.dart';
import '../profile/profile_controller.dart';
import '../widgets/chat_photo.dart';

const _ink = Color(0xFF141A2A);
const _blue = Color(0xFF165DFF);

class ProfileEditPage extends StatefulWidget {
  const ProfileEditPage({super.key, required this.controller});
  final ProfileController controller;

  @override
  State<ProfileEditPage> createState() => _ProfileEditPageState();
}

class _ProfileEditPageState extends State<ProfileEditPage> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.controller.name);
  bool _saving = false;
  bool _failed = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    final saved = await widget.controller.saveProfile(_name.text);
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
    } else {
      setState(() {
        _saving = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) => _ProfilePage(
    title: context.tr(AppText.editProfile),
    child: Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 16),
          Center(
            child: CircleAvatar(
              radius: 44,
              backgroundColor: _blue.withValues(alpha: .12),
              child: const Icon(
                Icons.person_outline_rounded,
                size: 48,
                color: _blue,
              ),
            ),
          ),
          const SizedBox(height: 30),
          TextFormField(
            key: const ValueKey('profile-name-field'),
            controller: _name,
            enabled: !_saving,
            maxLength: 80,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.name],
            decoration: _field(context.tr(AppText.fullName)),
            validator: (value) => ProfileController.validName(value ?? '')
                ? null
                : context.tr(AppText.invalidName),
            onFieldSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 20),
          if (_failed) _ErrorText(context.tr(AppText.profileSaveError)),
          _PrimaryButton(
            key: const ValueKey('profile-save'),
            saving: _saving,
            onPressed: _save,
            label: context.tr(AppText.saveProfile),
          ),
        ],
      ),
    ),
  );
}

class CreateListingPage extends StatefulWidget {
  const CreateListingPage({super.key, required this.controller});
  final ProfileController controller;

  @override
  State<CreateListingPage> createState() => _CreateListingPageState();
}

class _CreateListingPageState extends State<CreateListingPage> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _price = TextEditingController();
  bool _saving = false;
  bool _failed = false;

  @override
  void dispose() {
    _title.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    final saved = await widget.controller.createDraft(
      title: _title.text,
      price: int.parse(_price.text),
    );
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
    } else {
      setState(() {
        _saving = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) => _ProfilePage(
    title: context.tr(AppText.createListing),
    child: Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _InfoCard(
            icon: Icons.edit_note_rounded,
            title: context.tr(AppText.draft),
            text: context.tr(AppText.draftHint),
          ),
          const SizedBox(height: 24),
          TextFormField(
            key: const ValueKey('listing-title-field'),
            controller: _title,
            enabled: !_saving,
            maxLength: 120,
            textCapitalization: TextCapitalization.sentences,
            decoration: _field(context.tr(AppText.listingTitle)),
            validator: (value) => ProfileController.validTitle(value ?? '')
                ? null
                : context.tr(AppText.invalidListingTitle),
          ),
          const SizedBox(height: 16),
          TextFormField(
            key: const ValueKey('listing-price-field'),
            controller: _price,
            enabled: !_saving,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(15),
            ],
            decoration: _field(context.tr(AppText.listingPrice)),
            validator: (value) => (int.tryParse(value ?? '') ?? 0) > 0
                ? null
                : context.tr(AppText.invalidListingPrice),
          ),
          const SizedBox(height: 24),
          if (_failed) _ErrorText(context.tr(AppText.profileSaveError)),
          _PrimaryButton(
            key: const ValueKey('listing-save-draft'),
            saving: _saving,
            onPressed: _save,
            label: context.tr(AppText.saveDraft),
          ),
        ],
      ),
    ),
  );
}

class ProfileActivityPage extends StatelessWidget {
  const ProfileActivityPage({
    super.key,
    required this.controller,
    required this.activity,
  });
  final ProfileController controller;
  final ProfileActivity activity;

  AppText get _title => switch (activity) {
    ProfileActivity.listings => AppText.myListings,
    ProfileActivity.purchases => AppText.myPurchases,
    ProfileActivity.favorites => AppText.favorites,
    ProfileActivity.savedSearches => AppText.savedSearches,
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => _ProfilePage(
      title: context.tr(_title),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (activity == ProfileActivity.listings &&
              controller.listings.any((item) => item.isDraft)) ...[
            const _ActivityHeading(AppText.localDrafts),
            for (final item in controller.listings.where(
              (item) => item.isDraft,
            )) ...[
              _ActivityCard(item: item, search: false),
              const SizedBox(height: 12),
            ],
          ],
          if (activity != ProfileActivity.savedSearches)
            const _ActivityHeading(AppText.sampleItems),
          for (final item
              in controller.items(activity).where((item) => !item.isDraft)) ...[
            _ActivityCard(
              item: item,
              search: activity == ProfileActivity.savedSearches,
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    ),
  );
}

class _ActivityHeading extends StatelessWidget {
  const _ActivityHeading(this.title);
  final AppText title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Text(
      context.tr(title),
      style: const TextStyle(color: Color(0xFF70798B), fontSize: 13),
    ),
  );
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({required this.item, required this.search});
  final ProfileItem item;
  final bool search;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: _cardDecoration,
    child: Row(
      children: [
        if (item.image != null)
          ChatPhoto(source: item.image!, width: 88, height: 72)
        else
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: _blue.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              search ? Icons.search_rounded : Icons.directions_car_outlined,
              color: _blue,
              size: 28,
            ),
          ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.label(context.appLanguage),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: _ink,
                ),
              ),
              if (item.price != null) ...[
                const SizedBox(height: 6),
                Text(
                  cartMoney(item.price!, context.appLanguage),
                  style: const TextStyle(
                    color: Color(0xFF687287),
                    fontSize: 14,
                  ),
                ),
              ],
              if (item.isDraft) ...[
                const SizedBox(height: 7),
                Text(
                  context.tr(AppText.draft),
                  style: const TextStyle(
                    color: _blue,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

class ProfileNotificationsPage extends StatelessWidget {
  const ProfileNotificationsPage({super.key, required this.controller});
  final ProfileController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => _ProfilePage(
      title: context.tr(AppText.notifications),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: _cardDecoration,
            child: Material(
              type: MaterialType.transparency,
              child: SwitchListTile(
                key: const ValueKey('profile-notifications-switch'),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 10,
                ),
                title: Text(
                  context.tr(AppText.notificationPreference),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(context.tr(AppText.notificationsHint)),
                ),
                value: controller.notificationsEnabled,
                activeThumbColor: _blue,
                onChanged: controller.saving || controller.loading
                    ? null
                    : (value) => controller.setNotifications(value),
              ),
            ),
          ),
          if (controller.failed)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: _ErrorText(context.tr(AppText.profileSaveError)),
            ),
        ],
      ),
    ),
  );
}

class ProfileSecurityPage extends StatelessWidget {
  const ProfileSecurityPage({super.key});

  @override
  Widget build(BuildContext context) => _ProfilePage(
    title: context.tr(AppText.security),
    child: Column(
      children: [
        _InfoCard(
          icon: Icons.phonelink_lock_rounded,
          title: context.tr(AppText.deviceSettings),
          text: context.tr(AppText.localProfileInfo),
        ),
        const SizedBox(height: 16),
        _InfoCard(
          icon: Icons.shield_outlined,
          title: context.tr(AppText.security),
          text: context.tr(AppText.securityAdvice),
        ),
      ],
    ),
  );
}

class ProfileHelpPage extends StatelessWidget {
  const ProfileHelpPage({super.key});

  @override
  Widget build(BuildContext context) => _ProfilePage(
    title: context.tr(AppText.help),
    child: Container(
      clipBehavior: Clip.antiAlias,
      decoration: _cardDecoration,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            for (final pair in const [
              (AppText.faqListingQuestion, AppText.faqListingAnswer),
              (AppText.faqLanguageQuestion, AppText.faqLanguageAnswer),
              (AppText.faqSellerQuestion, AppText.faqSellerAnswer),
            ])
              ExpansionTile(
                title: Text(
                  context.tr(pair.$1),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                expandedAlignment: Alignment.centerLeft,
                children: [
                  Text(
                    context.tr(pair.$2),
                    style: const TextStyle(
                      height: 1.5,
                      color: Color(0xFF687287),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    ),
  );
}

class _ProfilePage extends StatelessWidget {
  const _ProfilePage({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF2F4FC),
    appBar: AppBar(
      backgroundColor: const Color(0xFFF2F4FC),
      foregroundColor: _ink,
      surfaceTintColor: Colors.transparent,
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 21),
      ),
    ),
    body: SafeArea(
      top: false,
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: child,
          ),
        ),
      ),
    ),
  );
}

BoxDecoration get _cardDecoration => BoxDecoration(
  color: Colors.white.withValues(alpha: .9),
  borderRadius: BorderRadius.circular(22),
  border: Border.all(color: Colors.white),
  boxShadow: const [
    BoxShadow(color: Color(0x080F2447), blurRadius: 20, offset: Offset(0, 8)),
  ],
);

InputDecoration _field(String label) => InputDecoration(
  labelText: label,
  filled: true,
  fillColor: Colors.white,
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: const BorderSide(color: Color(0xFFD7DDEE)),
  ),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: const BorderSide(color: Color(0xFFD7DDEE)),
  ),
);

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Semantics(
      liveRegion: true,
      child: Text(
        text,
        style: const TextStyle(color: Color(0xFFB53C46), height: 1.4),
      ),
    ),
  );
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.title,
    required this.text,
  });
  final IconData icon;
  final String title, text;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(22),
    decoration: _cardDecoration,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: _blue, size: 32),
        const SizedBox(height: 14),
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: _ink,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          text,
          style: const TextStyle(color: Color(0xFF687287), height: 1.5),
        ),
      ],
    ),
  );
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    super.key,
    required this.saving,
    required this.onPressed,
    required this.label,
  });
  final bool saving;
  final VoidCallback onPressed;
  final String label;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: saving ? null : onPressed,
    style: FilledButton.styleFrom(
      backgroundColor: _blue,
      foregroundColor: Colors.white,
      minimumSize: const Size.fromHeight(54),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    child: saving
        ? SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white,
              semanticsLabel: context.tr(AppText.saving),
            ),
          )
        : Text(
            label,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
  );
}
