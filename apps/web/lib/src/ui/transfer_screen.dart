/// Hub olmadan aktarım ekranı: `.lumen` dosyasına aktar ve dosyadan al
/// (ADR-016, ADR-032). QR yok; web yalnızca dosya yolunu kullanır.
library;

import 'package:material_ui/material_ui.dart';
import 'package:lumen_core/lumen_core.dart';

import '../i18n.dart';
import '../platform/platform.dart';
import '../transfer/lumen_transfer.dart';
import 'common.dart';

/// Hata → kullanıcı mesajı (mobil ile aynı metinler).
String transferMessage(BuildContext context, Object e) => switch (e) {
  TransferError(:final problem) => context.t(switch (problem) {
    TransferProblem.invalid => I18nKeys.transferInvalid,
    TransferProblem.untrustedSender => I18nKeys.transferUntrusted,
    TransferProblem.expired => I18nKeys.transferExpired,
    TransferProblem.badSignature => I18nKeys.transferUntrusted,
    TransferProblem.senderNotTeacher => I18nKeys.transferNotTeacher,
    TransferProblem.noCommonClass => WebKeys.lumenNoCommonClass,
  }),
  NeedsHubSync() => context.t(WebKeys.lumenNeedsHubSync),
  LumenCodecError(reason: 'not_lumen') => context.t(I18nKeys.transferNotLumen),
  LumenCodecError(reason: 'seal') => context.t(I18nKeys.transferWrongPassword),
  LumenCodecError() => context.t(WebKeys.lumenWorkerFailed),
  _ => context.t(I18nKeys.transferInvalid),
};

class TransferScreen extends StatelessWidget {
  const TransferScreen({super.key});

  LumenTransfer _service(BuildContext context) {
    final app = AppScope.of(context);
    return LumenTransfer(app.access, app.files);
  }

  Future<void> _export(BuildContext context) async {
    final app = AppScope.of(context);
    final a = app.session!.account;
    final service = _service(context);
    if (!service.canSend(a)) {
      showMessage(context, context.t(WebKeys.lumenNeedsHubSync));
      return;
    }
    final password = await showDialog<String>(
      context: context,
      builder: (_) => const _PasswordDialog(confirm: true),
    );
    if (password == null || !context.mounted) return;
    try {
      final file = await withBusy(context, () => service.export(a, password));
      final day = formatDay(app.access.today());
      app.files.save('lumen-$day.lumen', file, 'application/octet-stream');
      if (context.mounted) {
        showMessage(context, context.t(WebKeys.lumenExported));
      }
    } on Object catch (e) {
      if (context.mounted) showMessage(context, transferMessage(context, e));
    }
  }

  Future<void> _import(BuildContext context) async {
    final app = AppScope.of(context);
    final a = app.session!.account;
    final service = _service(context);
    final picked = await app.files.pick('.lumen');
    if (picked == null || !context.mounted) return;
    if (!isLumenFile(picked.bytes)) {
      showMessage(context, context.t(I18nKeys.transferNotLumen));
      return;
    }
    final password = await showDialog<String>(
      context: context,
      builder: (_) => const _PasswordDialog(confirm: false),
    );
    if (password == null || !context.mounted) return;
    final TransferImport imp;
    try {
      imp = await withBusy(
        context,
        () => service.open(a, picked.bytes, password),
      );
    } on Object catch (e) {
      if (context.mounted) showMessage(context, transferMessage(context, e));
      return;
    }
    if (!context.mounted) return;
    final rejected = imp.classes.fold(0, (n, c) => n + c.rejected.length);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.t(I18nKeys.transferFileImport)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.t(I18nKeys.transferSender, {
                'name': isolated(imp.sender.displayName),
              }),
            ),
            Text(
              context.t(I18nKeys.transferNewRecords, {'count': imp.newEvents}),
              key: const Key('lumen-new-records'),
            ),
            if (rejected > 0)
              Text(context.t(I18nKeys.transferRejected, {'count': rejected})),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            key: const Key('lumen-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(context.t(I18nKeys.transferConfirm)),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final applied = await service.apply(a, imp);
    app.dataChanged();
    if (context.mounted) {
      showMessage(
        context,
        context.t(I18nKeys.transferImported, {'count': applied.added}),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final canSend = _service(context).canSend(app.session!.account);
    return LumenScaffold(
      title: context.t(I18nKeys.transferTitle),
      body: CenteredPage(
        children: [
          Text(context.t(WebKeys.lumenHint)),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 16,
            runSpacing: 16,
            children: [
              _Action(
                key: const Key('lumen-export'),
                icon: Icons.file_upload,
                title: context.t(I18nKeys.transferFileExport),
                hint: canSend
                    ? context.t(I18nKeys.transferFileExportHint)
                    : context.t(WebKeys.lumenNeedsHubSync),
                onPressed: canSend ? () => _export(context) : null,
              ),
              _Action(
                key: const Key('lumen-import'),
                icon: Icons.file_download,
                title: context.t(I18nKeys.transferFileImport),
                hint: context.t(I18nKeys.transferFileImportHint),
                onPressed: () => _import(context),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    super.key,
    required this.icon,
    required this.title,
    required this.hint,
    required this.onPressed,
  });

  final IconData icon;
  final String title;
  final String hint;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 300,
    child: Card(
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Icon(
                icon,
                size: 40,
                color: onPressed == null
                    ? Theme.of(context).disabledColor
                    : null,
              ),
              const SizedBox(height: 8),
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(hint, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Parola girişi. Aktarırken iki kez sorulur ve kural denetlenir.
class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({required this.confirm});
  final bool confirm;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _p1 = TextEditingController();
  final _p2 = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _p1.dispose();
    _p2.dispose();
    super.dispose();
  }

  void _submit() {
    final p = _p1.text;
    if (widget.confirm) {
      if (lumenPasswordProblem(p) != null) {
        setState(() => _error = context.t(I18nKeys.transferPasswordRule));
        return;
      }
      if (p != _p2.text) {
        setState(() => _error = context.t(I18nKeys.transferPasswordMismatch));
        return;
      }
    } else if (p.isEmpty) {
      return;
    }
    Navigator.of(context).pop(p);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.t(I18nKeys.transferPassword)),
    content: SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('lumen-password'),
            controller: _p1,
            obscureText: true,
            autofocus: true,
            decoration: InputDecoration(
              labelText: context.t(I18nKeys.transferPassword),
            ),
            onSubmitted: (_) => widget.confirm ? null : _submit(),
          ),
          if (widget.confirm) ...[
            TextField(
              key: const Key('lumen-password2'),
              controller: _p2,
              obscureText: true,
              decoration: InputDecoration(
                labelText: context.t(I18nKeys.transferPasswordRepeat),
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 8),
            Text(context.t(I18nKeys.transferPasswordWarning)),
          ],
          if (_error != null)
            Text(
              _error!,
              key: const Key('lumen-password-error'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
      ),
      FilledButton(
        key: const Key('lumen-password-ok'),
        onPressed: _submit,
        child: Text(
          context.t(
            widget.confirm ? WebKeys.lumenCreate : I18nKeys.transferOpen,
          ),
        ),
      ),
    ],
  );
}
