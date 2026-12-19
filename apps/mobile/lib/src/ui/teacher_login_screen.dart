/// Öğretmenin bu cihazdaki ilk girişi: hub'a kullanıcı adı + şifre + PIN.
/// Sonraki girişler çevrimdışı, yalnızca PIN ile.
library;

import 'package:material_ui/material_ui.dart';
import 'package:lumen_core/lumen_core.dart';

import '../auth/sign_in.dart';
import '../i18n/i18n.dart';
import 'common.dart';
import 'role_home_screen.dart';

class TeacherLoginScreen extends StatefulWidget {
  const TeacherLoginScreen({super.key});

  @override
  State<TeacherLoginScreen> createState() => _TeacherLoginScreenState();
}

class _TeacherLoginScreenState extends State<TeacherLoginScreen> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _pin = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final app = AppScope.of(context);
    if (app.pairing == null) {
      setState(() => _error = context.t(I18nKeys.authNeedsHub));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = await app.access.teacherLogin(
        _username.text,
        _password.text,
        _pin.text,
      );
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
    title: context.t(I18nKeys.roleTeacher),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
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
        PinField(
          key: const Key('pin'),
          controller: _pin,
          label: context.t(I18nKeys.authPin),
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
