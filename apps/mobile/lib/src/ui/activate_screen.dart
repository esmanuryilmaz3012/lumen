/// Öğrenci/veli aktivasyonu: KVKK aydınlatma metni, davet kodu, yeni PIN.
library;

import 'package:material_ui/material_ui.dart';
import 'package:lumen_core/lumen_core.dart';

import '../auth/local_auth.dart';
import '../auth/sign_in.dart';
import '../i18n/i18n.dart';
import 'common.dart';
import 'role_home_screen.dart';

class ActivateScreen extends StatefulWidget {
  const ActivateScreen({super.key});

  @override
  State<ActivateScreen> createState() => _ActivateScreenState();
}

class _ActivateScreenState extends State<ActivateScreen> {
  final _code = TextEditingController();
  final _pin = TextEditingController();
  final _pin2 = TextEditingController();
  bool _accepted = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    _pin.dispose();
    _pin2.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final app = AppScope.of(context);
    String? problem;
    if (app.pairing == null) {
      problem = context.t(I18nKeys.authNeedsHub);
    } else if (!_accepted) {
      problem = context.t(I18nKeys.kvkkMustAccept);
    } else if (!isValidPin(_pin.text)) {
      problem = context.t(I18nKeys.authPinRule);
    } else if (_pin.text != _pin2.text) {
      problem = context.t(I18nKeys.authPinMismatch);
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = await app.access.activate(_code.text, _pin.text);
      app.open(session);
      if (!mounted) return;
      await Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const RoleHomeScreen()),
        (r) => r.isFirst,
      );
    } on SignInError catch (e) {
      if (mounted) setState(() => _error = signInMessage(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => LumenScaffold(
    title: context.t(I18nKeys.authActivate),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.t(I18nKeys.kvkkTitle),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(context.t(I18nKeys.kvkkNotice), key: const Key('kvkk')),
                CheckboxListTile(
                  key: const Key('kvkk-accept'),
                  contentPadding: EdgeInsets.zero,
                  value: _accepted,
                  onChanged: (v) => setState(() => _accepted = v ?? false),
                  title: Text(context.t(I18nKeys.kvkkAccept)),
                ),
              ],
            ),
          ),
        ),
        TextField(
          key: const Key('invite-code'),
          controller: _code,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration: InputDecoration(
            labelText: context.t(I18nKeys.authInviteCode),
          ),
        ),
        PinField(
          key: const Key('new-pin'),
          controller: _pin,
          label: context.t(I18nKeys.authNewPin),
        ),
        PinField(
          key: const Key('repeat-pin'),
          controller: _pin2,
          label: context.t(I18nKeys.authRepeatPin),
          onSubmitted: (_) => _submit(),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              _error!,
              key: const Key('error'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        const SizedBox(height: 16),
        FilledButton(
          key: const Key('submit'),
          onPressed: _busy ? null : _submit,
          child: Text(context.t(I18nKeys.authActivate)),
        ),
      ],
    ),
  );
}
