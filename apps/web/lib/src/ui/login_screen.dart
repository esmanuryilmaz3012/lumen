/// Giriş ekranı: kayıtlı hesaplar için çevrimdışı PIN girişi ve hub ile ilk
/// giriş (kullanıcı adı + şifre + PIN). Roster'da olmayan öğretmen giremez.
library;

import 'package:material_ui/material_ui.dart';
import 'package:lumen_core/lumen_core.dart';

import '../auth/pin.dart';
import '../auth/web_access.dart';
import '../i18n.dart';
import 'common.dart';
import 'setup_wizard.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _firstPin = TextEditingController();
  final _pin = TextEditingController();
  String? _selectedAccount;
  String? _error;
  bool _wipeNoticeShown = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = AppScope.of(context);
    if (app.data.wipedOnOpen && !_wipeNoticeShown) {
      _wipeNoticeShown = true;
      _error = context.t(WebKeys.storageWiped);
    }
    final accounts = app.data.accounts;
    if (_selectedAccount == null && accounts.isNotEmpty) {
      _selectedAccount = accounts.first.id;
    }
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _firstPin.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _pinSignIn() async {
    final app = AppScope.of(context);
    final id = _selectedAccount;
    if (id == null) return;
    setState(() => _error = null);
    try {
      final (result, session) = await withBusy(
        context,
        () => app.access.signInWithPin(id, _pin.text.trim()),
      );
      if (!mounted) return;
      _pin.clear();
      switch (result) {
        case PinOk():
          app.openSession(session!);
        case PinWrong(:final attemptsLeft):
          setState(
            () => _error = context.t(I18nKeys.authWrongPin, {
              'left': attemptsLeft,
            }),
          );
        case PinLocked(:final until):
          final minutes = until
              .difference(app.access.now())
              .inMinutes
              .clamp(1, 60);
          setState(
            () => _error = context.t(I18nKeys.authLocked, {'minutes': minutes}),
          );
      }
    } on SignInError catch (e) {
      if (mounted) setState(() => _error = signInMessage(context, e));
    }
  }

  Future<void> _firstSignIn() async {
    final app = AppScope.of(context);
    setState(() => _error = null);
    try {
      final session = await withBusy(
        context,
        () => app.access.teacherLogin(
          _username.text,
          _password.text,
          _firstPin.text.trim(),
        ),
      );
      _password.clear();
      _firstPin.clear();
      app
        ..hubReachable = true
        ..openSession(session);
    } on SignInError catch (e) {
      if (e.problem == SignInProblem.unreachable) app.hubReachable = false;
      if (mounted) setState(() => _error = signInMessage(context, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final accounts = app.data.accounts;
    final school = app.data.hub?.schoolName;
    return LumenScaffold(
      title: context.t(WebKeys.title),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  context.t(I18nKeys.appTitle),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  context.t(I18nKeys.appDescription),
                  textAlign: TextAlign.center,
                ),
                if (school != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    isolated(school),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Card(
                    color: Theme.of(context).colorScheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(_error!, key: const Key('login-error')),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    if (accounts.isNotEmpty)
                      _card(
                        context,
                        title: context.t(WebKeys.pinLogin),
                        children: [
                          Text(context.t(WebKeys.savedAccounts)),
                          RadioGroup<String>(
                            groupValue: _selectedAccount,
                            onChanged: (v) =>
                                setState(() => _selectedAccount = v),
                            child: Column(
                              children: [
                                for (final a in accounts)
                                  RadioListTile<String>(
                                    key: Key('account-${a.id}'),
                                    value: a.id,
                                    title: Text(isolated(a.displayName)),
                                    subtitle: Text(a.username),
                                  ),
                              ],
                            ),
                          ),
                          TextField(
                            key: const Key('pin'),
                            controller: _pin,
                            obscureText: true,
                            keyboardType: TextInputType.number,
                            maxLength: 6,
                            decoration: InputDecoration(
                              labelText: context.t(I18nKeys.authPin),
                            ),
                            onSubmitted: (_) => _pinSignIn(),
                          ),
                          FilledButton(
                            key: const Key('pin-sign-in'),
                            onPressed: _pinSignIn,
                            child: Text(context.t(I18nKeys.authSignIn)),
                          ),
                        ],
                      ),
                    _card(
                      context,
                      title: context.t(WebKeys.firstLogin),
                      children: [
                        Text(context.t(WebKeys.firstLoginHint)),
                        TextField(
                          key: const Key('username'),
                          controller: _username,
                          autocorrect: false,
                          decoration: InputDecoration(
                            labelText: context.t(I18nKeys.authUsername),
                          ),
                        ),
                        TextField(
                          key: const Key('password'),
                          controller: _password,
                          obscureText: true,
                          decoration: InputDecoration(
                            labelText: context.t(I18nKeys.authPassword),
                          ),
                        ),
                        TextField(
                          key: const Key('first-pin'),
                          controller: _firstPin,
                          obscureText: true,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          decoration: InputDecoration(
                            labelText: context.t(I18nKeys.authPin),
                          ),
                          onSubmitted: (_) => _firstSignIn(),
                        ),
                        FilledButton.tonal(
                          key: const Key('first-sign-in'),
                          onPressed: _firstSignIn,
                          child: Text(context.t(I18nKeys.authSignIn)),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Müdür: okul kurulum sihirbazı (ADR-035).
                Center(
                  child: TextButton.icon(
                    key: const Key('setup-link'),
                    icon: const Icon(Icons.school_outlined),
                    label: Text(context.t(WebKeys.setupLink)),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AdminLoginScreen(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(
    BuildContext context, {
    required String title,
    required List<Widget> children,
  }) => SizedBox(
    width: 440,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            for (final c in children) ...[c, const SizedBox(height: 8)],
          ],
        ),
      ),
    ),
  );
}
