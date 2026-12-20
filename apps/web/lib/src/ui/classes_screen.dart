/// Sınıflarım: geniş tablo (sınıf, öğrenci sayısı, ışık sayıları, bekleyen
/// kayıt) ve "Eşitle".
library;

import 'package:material_ui/material_ui.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_ui/lumen_ui.dart';

import '../auth/web_access.dart';
import '../class_overview.dart';
import '../hub/web_hub_client.dart';
import '../i18n.dart';
import '../storage/local_data.dart';
import 'class_screen.dart';
import 'common.dart';
import 'transfer_screen.dart';

class ClassesScreen extends StatefulWidget {
  const ClassesScreen({super.key});

  @override
  State<ClassesScreen> createState() => _ClassesScreenState();
}

class _ClassesScreenState extends State<ClassesScreen> {
  Future<void> _sync() async {
    final app = AppScope.of(context);
    try {
      final r = await withBusy(context, app.sync);
      if (!mounted) return;
      final removed = r.removedAccounts.contains(app.session?.account.id);
      if (removed || app.session == null) {
        showMessage(context, context.t(I18nKeys.authRemoved));
        app.signOut();
        return;
      }
      if (r.needsReauth.contains(app.session!.account.id)) {
        showMessage(context, context.t(I18nKeys.authTokenExpired));
      } else if (r.rejected.isNotEmpty) {
        showMessage(
          context,
          context.t(I18nKeys.syncRejected, {'count': r.rejected.length}),
        );
      } else {
        showMessage(
          context,
          context.t(WebKeys.syncSummary, {
            'sent': r.sent,
            'received': r.received,
          }),
        );
      }
    } on SignInError catch (e) {
      if (mounted) showMessage(context, signInMessage(context, e));
    } on HubApiError {
      if (mounted) showMessage(context, context.t(I18nKeys.syncFailed));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final session = app.session!;
    final account = app.data.account(session.account.id) ?? session.account;
    final tokenState = app.access.tokenState(account);
    return LumenScaffold(
      title:
          '${context.t(WebKeys.myClasses)} — ${isolated(account.displayName)}',
      actions: [
        TextButton.icon(
          key: const Key('sync'),
          onPressed: _sync,
          icon: const Icon(Icons.sync),
          label: Text(context.t(I18nKeys.sync)),
        ),
        TextButton.icon(
          key: const Key('transfer'),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const TransferScreen()),
          ),
          icon: const Icon(Icons.swap_horiz),
          label: Text(context.t(WebKeys.lumenButton)),
        ),
        TextButton.icon(
          key: const Key('sign-out'),
          onPressed: app.signOut,
          icon: const Icon(Icons.logout),
          label: Text(context.t(I18nKeys.authSignOut)),
        ),
      ],
      body: FutureBuilder(
        // Roster imzaları her çizimde yeniden doğrulanır (ADR-007).
        future: app.access.allowedClasses(account),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final classes = snap.data!;
          return CenteredPage(
            children: [
              if (tokenState is TokenExpiring)
                _banner(
                  context,
                  context.t(I18nKeys.authTokenExpiring, {
                    'days': tokenState.daysLeft,
                  }),
                ),
              if (tokenState is TokenExpired)
                _banner(context, context.t(I18nKeys.authTokenExpired)),
              if (classes.isEmpty)
                Text(context.t(WebKeys.noClasses))
              else
                _table(context, classes, app.access.today()),
              const SizedBox(height: 12),
              Text(
                context.t(I18nKeys.riskDisclaimer),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _banner(BuildContext context, String text) => Card(
    color: Theme.of(context).colorScheme.tertiaryContainer,
    child: Padding(padding: const EdgeInsets.all(12), child: Text(text)),
  );

  Widget _table(BuildContext context, List<ClassData> classes, DateTime now) {
    final rows = [
      for (final c in classes)
        if (c.roster != null) summarize(c, c.roster!.roster, asOf: now),
    ];
    final code = AppScope.of(context).languageCode;
    return WideTable(
      child: DataTable(
        key: const Key('classes-table'),
        dataRowMinHeight: 60,
        dataRowMaxHeight: 64,
        showCheckboxColumn: false,
        columns: [
          DataColumn(label: Text(context.t(WebKeys.colClass))),
          DataColumn(
            label: Text(context.t(WebKeys.colStudents)),
            numeric: true,
          ),
          for (final l in [Light.red, Light.yellow, Light.green])
            DataColumn(label: Text(lightWord(l, code)), numeric: true),
          DataColumn(label: Text(context.t(WebKeys.colPending)), numeric: true),
        ],
        rows: [
          for (final s in rows)
            DataRow(
              key: ValueKey('class-${s.data.classId}'),
              onSelectChanged: (_) => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ClassScreen(classId: s.data.classId),
                ),
              ),
              cells: [
                DataCell(Text(isolated(s.data.name))),
                DataCell(Text('${s.students}')),
                DataCell(_count(context, s.red, Light.red)),
                DataCell(_count(context, s.yellow, Light.yellow)),
                DataCell(_count(context, s.green, Light.green)),
                DataCell(Text('${s.data.pending.length}')),
              ],
            ),
        ],
      ),
    );
  }

  Widget _count(BuildContext context, int n, Light l) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      TrafficLight(
        light: l,
        languageCode: AppScope.of(context).languageCode,
        size: TrafficLightSize.small,
        showWord: false,
      ),
      const SizedBox(width: 8),
      Text('$n'),
    ],
  );
}
