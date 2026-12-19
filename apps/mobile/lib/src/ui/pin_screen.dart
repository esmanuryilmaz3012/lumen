/// Çevrimdışı PIN girişi. Önce roster denetimi, sonra PIN.
library;

import 'package:material_ui/material_ui.dart';
import 'package:lumen_core/lumen_core.dart';

import '../auth/local_auth.dart';
import '../auth/sign_in.dart';
import '../i18n/i18n.dart';
import 'common.dart';
import 'role_home_screen.dart';

class PinScreen extends StatefulWidget {
  const PinScreen({super.key, required this.accountId});

  final String accountId;

  @override
  State<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends State<PinScreen> {
  final _pin = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final app = AppScope.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final (result, session) = await app.access.signInWithPin(
        widget.accountId,
        _pin.text,
      );
      if (!mounted) return;
      switch (result) {
        case PinOk():
          app.open(session!);
          await Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute<void>(builder: (_) => const RoleHomeScreen()),
            (r) => r.isFirst,
          );
        case PinWrong(:final attemptsLeft):
          _pin.clear();
          setState(
            () => _error = context.t(I18nKeys.authWrongPin, {
              'left': attemptsLeft,
            }),
          );
        case PinLocked(:final until):
          _pin.clear();
          final minutes =
              until.difference(DateTime.now().toUtc()).inSeconds / 60;
          setState(
            () => _error = context.t(I18nKeys.authLocked, {
              'minutes': minutes.ceil().clamp(1, 99),
            }),
          );
      }
    } on SignInError catch (e) {
      if (mounted) setState(() => _error = signInMessage(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = AppScope.of(context).store.account(widget.accountId);
    return LumenScaffold(
      title: account?.displayName ?? context.t(I18nKeys.authPin),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          PinField(
            key: const Key('pin'),
            controller: _pin,
            label: context.t(I18nKeys.authPin),
            autofocus: true,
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
            child: Text(context.t(I18nKeys.authSignIn)),
          ),
        ],
      ),
    );
  }
}
