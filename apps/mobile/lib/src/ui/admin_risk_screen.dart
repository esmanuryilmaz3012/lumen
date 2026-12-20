/// Müdürün sınıf risk ekranı (ADR-022): hub risk girdilerini gönderir, ışık
/// bu telefonda hesaplanır. Yalnızca çevrimiçi; hiçbir şey kaydedilmez.
library;

import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_ui/lumen_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../auth/admin_session.dart';
import '../i18n/i18n.dart';
import 'admin_screen.dart' show adminMessage;
import 'common.dart';
import 'home_screen.dart' show latinDigits;

String _day(BuildContext context, DateTime d) =>
    latinDigits(MaterialLocalizations.of(context).formatShortDate(d));

/// Bir sınıfın öğrencileri, en riskli önce. Açıldığında ve "Yeniden dene" ile
/// hub'dan çekilir.
class AdminClassRiskScreen extends StatefulWidget {
  const AdminClassRiskScreen({
    required this.session,
    required this.classId,
    required this.className,
    super.key,
  });

  final AdminSession session;
  final String classId;
  final String className;

  @override
  State<AdminClassRiskScreen> createState() => _AdminClassRiskScreenState();
}

class _AdminClassRiskScreenState extends State<AdminClassRiskScreen> {
  ClassRiskReport? _report;
  AdminError? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await widget.session.classRisk(widget.classId);
      if (mounted) setState(() => _report = r);
    } on AdminError catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = AppScope.of(context).languageCode;
    final theme = Theme.of(context);
    final r = _report;
    return LumenScaffold(
      title: widget.className,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_loading) const LinearProgressIndicator(),
            if (_error != null) ...[
              Text(
                adminMessage(context, _error!),
                key: const Key('error'),
                style: TextStyle(color: theme.colorScheme.error),
              ),
              if (_error!.problem != AdminProblem.sessionEnded)
                TextButton.icon(
                  key: const Key('risk-retry'),
                  icon: const Icon(Icons.refresh),
                  label: Text(context.t(I18nKeys.adminRiskRetry)),
                  onPressed: _loading ? null : _load,
                ),
            ],
            if (r != null) ...[
              Text(
                context.t(I18nKeys.adminRiskPeriod, {
                  'start': _day(context, r.term.start),
                  'end': _day(context, r.term.end),
                  'asOf': _day(context, r.asOf),
                }),
                key: const Key('risk-period'),
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              Text(context.t(I18nKeys.adminRiskNote)),
              const SizedBox(height: 12),
              if (r.students.isEmpty) Text(context.t(I18nKeys.adminRiskEmpty)),
              for (final row in r.students)
                Card(
                  child: ListTile(
                    key: Key('risk-student-${row.status.studentId}'),
                    leading: TrafficLight(
                      light: row.status.overall,
                      languageCode: lang,
                      size: TrafficLightSize.small,
                      showWord: false,
                    ),
                    title: Text(row.displayName),
                    subtitle: Text(
                      '${lightWord(row.status.overall, lang)} · '
                      '${context.t(row.status.primaryReasonKey)}',
                    ),
                    trailing: Text(
                      row.status.scoreText(lang),
                      style: theme.textTheme.titleMedium,
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => _AdminStudentRiskScreen(row: row),
                      ),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Öğretmen ve velinin gördüğü aynı Öğrenci Risk Durumu (ADR-018). Ham
/// kayıtlar müdüre gelmediği için yalnızca bu bileşen gösterilir.
class _AdminStudentRiskScreen extends StatelessWidget {
  const _AdminStudentRiskScreen({required this.row});

  final StudentRiskRow row;

  @override
  Widget build(BuildContext context) => LumenScaffold(
    title: row.displayName,
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        StudentRiskView(
          key: const Key('admin-student-risk'),
          status: row.status,
          languageCode: AppScope.of(context).languageCode,
        ),
      ],
    ),
  );
}
