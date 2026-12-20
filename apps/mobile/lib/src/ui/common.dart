/// Ortak parçalar: dil butonlu üst çubuk ve hata metinleri.
library;

import 'package:material_ui/material_ui.dart';
import 'package:lumen_core/lumen_core.dart';

import '../auth/sign_in.dart';
import '../hub/pairing.dart';
import '../i18n/i18n.dart';

/// Her ekranın üst çubuğundaki genel dil butonu (ADR-012). Diller kendi
/// adlarıyla listelenir; böylece kişi dili bilmese de kendi dilini bulur.
class LangButton extends StatelessWidget {
  const LangButton({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return PopupMenuButton<String>(
      key: const Key('lang-button'),
      icon: const Icon(Icons.language),
      tooltip: context.t(I18nKeys.chooseLanguage),
      initialValue: app.languageCode,
      onSelected: app.setLanguage,
      itemBuilder: (_) => [
        for (final l in supportedLocales)
          PopupMenuItem(
            key: Key('lang-${l.code}'),
            value: l.code,
            child: Text(l.nativeName),
          ),
      ],
    );
  }
}

/// Dil butonlu standart ekran iskeleti.
class LumenScaffold extends StatelessWidget {
  const LumenScaffold({super.key, required this.title, required this.body});

  final String title;
  final Widget body;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title), actions: const [LangButton()]),
    body: SafeArea(child: body),
  );
}

String signInMessage(BuildContext context, SignInError e) =>
    switch (e.problem) {
      SignInProblem.notInRoster => context.t(I18nKeys.authNotInRoster),
      SignInProblem.smsOnly => context.t(I18nKeys.authSmsOnly),
      SignInProblem.notPaired => context.t(I18nKeys.hubNotPaired),
      SignInProblem.unreachable => context.t(I18nKeys.hubUnreachable),
      SignInProblem.invalidCredentials => context.t(
        I18nKeys.authInvalidCredentials,
      ),
      SignInProblem.hubLocked => context.t(I18nKeys.authTooManyAttempts),
      SignInProblem.inviteInvalid => context.t(I18nKeys.authInviteInvalid),
      SignInProblem.tooManyAttempts => context.t(I18nKeys.authTooManyAttempts),
      SignInProblem.invalidPin => context.t(I18nKeys.authPinRule),
      SignInProblem.rosterInvalid => context.t(I18nKeys.hubFingerprintMismatch),
      SignInProblem.invalidEvent => context.t(I18nKeys.eventInvalid),
      SignInProblem.wrongRole => context.t(I18nKeys.authWrongRole),
      SignInProblem.tokenExpired => context.t(I18nKeys.authTokenExpired),
      SignInProblem.rosterChangeRejected => context.t(I18nKeys.rosterRejected),
      SignInProblem.requestRejected => context.t(switch (e.hubCode) {
        'invalid_phone' => SmsAiKeys.phoneInvalid,
        'no_consent' => SmsAiKeys.skipNoConsent,
        _ => I18nKeys.rosterRejected,
      }),
    };

String pairingMessage(BuildContext context, PairingError e) =>
    switch (e.problem) {
      PairingProblem.invalidCode => context.t(I18nKeys.hubInvalidQr),
      PairingProblem.unreachable => context.t(I18nKeys.hubUnreachable),
      PairingProblem.fingerprintMismatch => context.t(
        I18nKeys.hubFingerprintMismatch,
      ),
    };

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

String roleName(BuildContext context, MemberRole role) =>
    context.t(switch (role) {
      MemberRole.teacher => I18nKeys.roleTeacher,
      MemberRole.student => I18nKeys.roleStudent,
      MemberRole.guardian => I18nKeys.roleGuardian,
    });

/// PIN alanı: yalnızca rakam, gizli, en fazla 6 hane.
class PinField extends StatelessWidget {
  const PinField({
    super.key,
    required this.controller,
    required this.label,
    this.onSubmitted,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String label;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    autofocus: autofocus,
    obscureText: true,
    keyboardType: TextInputType.number,
    maxLength: 6,
    decoration: InputDecoration(labelText: label),
    onSubmitted: onSubmitted,
  );
}

/// Hata metni: tema hata rengiyle, `error` anahtarıyla.
class ErrorText extends StatelessWidget {
  const ErrorText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(
      text,
      key: const Key('error'),
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );
}
