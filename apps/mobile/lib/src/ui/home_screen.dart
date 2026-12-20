/// Ana ekran (§3.1): logo, açıklama, üç giriş kartı, okul yöneticisi kartı,
/// "Okul kurulumu (Hub)", "Eşitle" ve ağ durumu.
library;

import 'package:material_ui/material_ui.dart';
import 'package:lumen_core/lumen_core.dart';

import '../auth/sign_in.dart';
import '../i18n/i18n.dart';
import '../storage/local_store.dart';
import 'account_list_screen.dart';
import 'admin_screen.dart';
import 'common.dart';
import 'hub_setup_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final theme = Theme.of(context);
    return LumenScaffold(
      title: context.t(I18nKeys.appTitle),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Icon(
            Icons.wb_sunny_outlined,
            size: 64,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 8),
          Text(
            context.t(I18nKeys.appTitle),
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineMedium,
          ),
          Text(
            context.t(I18nKeys.appTagline),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(context.t(I18nKeys.appDescription), textAlign: TextAlign.center),
          const SizedBox(height: 24),
          for (final (role, icon) in const [
            (MemberRole.teacher, Icons.school_outlined),
            (MemberRole.student, Icons.backpack_outlined),
            (MemberRole.guardian, Icons.family_restroom_outlined),
          ])
            Card(
              child: ListTile(
                key: Key('role-${role.name}'),
                leading: Icon(icon, size: 32),
                title: Text(roleName(context, role)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AccountListScreen(role: role),
                  ),
                ),
              ),
            ),
          Card(
            child: ListTile(
              key: const Key('role-admin'),
              leading: const Icon(
                Icons.admin_panel_settings_outlined,
                size: 32,
              ),
              title: Text(context.t(I18nKeys.roleAdmin)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AdminLoginScreen(),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            key: const Key('hub-setup'),
            icon: const Icon(Icons.router_outlined),
            label: Text(context.t(I18nKeys.hubSetup)),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const HubSetupScreen()),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const Key('sync'),
            icon: app.syncing
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync),
            label: Text(context.t(I18nKeys.sync)),
            onPressed: app.syncing ? null : () => syncNow(context),
          ),
          const SizedBox(height: 16),
          const NetworkStatus(),
        ],
      ),
    );
  }
}

/// "Eşitle": hub yoksa yönlendirir; sonucu kısa mesajla bildirir.
Future<void> syncNow(BuildContext context) async {
  final app = AppScope.of(context);
  if (app.pairing == null) {
    showMessage(context, context.t(I18nKeys.syncNeedsHub));
    return;
  }
  final removed = context.t(I18nKeys.authRemoved);
  final expired = context.t(I18nKeys.authTokenExpired);
  final done = context.t(I18nKeys.syncDone);
  final failed = context.t(I18nKeys.syncFailed);
  String rejected(int n) =>
      context.t(I18nKeys.syncRejected, {'count': latinDigits('$n')});
  try {
    final report = await app.sync();
    if (!context.mounted) return;
    if (report.recoveryRejected.isNotEmpty ||
        report.recoveryMissingClasses.isNotEmpty) {
      await showDialog<void>(
        context: context,
        builder: (_) => RecoveryReportDialog(report: report),
      );
      if (!context.mounted) return;
    }
    showMessage(
      context,
      report.removedAccounts.isNotEmpty
          ? removed
          : report.needsReauth.isNotEmpty
          ? expired
          : report.recovered
          ? context.t(I18nKeys.syncRecovered, {
              'count': latinDigits('${report.recoveryAdded}'),
            })
          : report.rejected.isNotEmpty
          ? rejected(report.rejected.length)
          : done,
    );
  } on SignInError {
    if (context.mounted) showMessage(context, failed);
  }
}

/// Ağ durumu: hub bağlı mı, hangi okul, son eşitleme.
class NetworkStatus extends StatelessWidget {
  const NetworkStatus({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final pairing = app.pairing;
    final connected = pairing != null && app.hubReachable == true;
    final last = app.lastSync;
    return Card(
      key: const Key('network-status'),
      child: ListTile(
        leading: Icon(
          connected ? Icons.wifi : Icons.wifi_off,
          color: connected ? Colors.green : Colors.grey,
        ),
        title: Text(
          connected
              ? '${context.t(I18nKeys.hubConnected)} · ${pairing.schoolName}'
              : context.t(I18nKeys.hubDisconnected),
        ),
        subtitle: Text(
          last == null
              ? context.t(I18nKeys.syncNever)
              : context.t(I18nKeys.syncLast, {
                  'date': formatDateTime(context, last.toLocal()),
                  'path': context.t(switch (app.lastSyncPath) {
                    SyncPath.qr => I18nKeys.syncPathQr,
                    SyncPath.file => I18nKeys.syncPathFile,
                    SyncPath.lan || null => I18nKeys.syncPathLan,
                  }),
                }),
        ),
      ),
    );
  }
}

String formatDateTime(BuildContext context, DateTime t) {
  final l = MaterialLocalizations.of(context);
  return latinDigits(
    '${l.formatShortDate(t)} ${l.formatTimeOfDay(TimeOfDay.fromDateTime(t))}',
  );
}

/// Arap-Hint rakamlarını (٠–٩) Latin rakamlarına çevirir.
///
/// Flutter'ın Arapça tarihi Arap-Hint, saati Latin rakamla yazar; ekranda
/// "١٩ ديسمبر ٢٠٢٦ 7:35" gibi karışık görünür. Uygulamadaki öteki sayılar
/// (puan, sınıf adı) Latin rakamlı olduğundan hepsi aynı rakamlara çekilir.
String latinDigits(String s) => s.replaceAllMapped(
  RegExp('[\u0660-\u0669]'),
  (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0x0660 + 0x30),
);

/// Yedek hub kurtarmasının sonucu (ADR-044, ADR-021): hub'ın kabul etmediği
/// kayıtlar ve yedekte olmayan sınıflar. Kayıtlar telefonda kalır.
class RecoveryReportDialog extends StatelessWidget {
  const RecoveryReportDialog({super.key, required this.report});

  final SyncReport report;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    String line(RecoveryRejection r) {
      final e = app.eventLog(r.classId)[r.eventId];
      final student = e?.studentId == null
          ? null
          : app.roster(r.classId)?.member(e!.studentId!)?.displayName ??
                e!.studentId;
      final date = e?.data['date'] ?? e?.data['dueDate'];
      return [
        app.className(r.classId),
        if (date is String) date,
        ?student,
        r.reason,
      ].join(' · ');
    }

    return AlertDialog(
      key: const Key('recovery-report'),
      title: Text(context.t(I18nKeys.syncRecoveryTitle)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (report.recoveryMissingClasses.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  context.t(I18nKeys.syncRecoveryMissing, {
                    'classes': report.recoveryMissingClasses
                        .map(app.className)
                        .join(', '),
                  }),
                  key: const Key('recovery-missing'),
                ),
              ),
            for (final r in report.recoveryRejected)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(line(r), key: Key('recovery-${r.eventId}')),
              ),
            if (report.recoveryRejected.isNotEmpty)
              Text(
                context.t(I18nKeys.syncRecoveryNote),
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.t(I18nKeys.commonClose)),
        ),
      ],
    );
  }
}
