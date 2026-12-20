/// Sınıf ekranı: öğrenci risk tablosu (üç ayrı ışık, genel ışık, skor) ve
/// toplu yoklama. Dil "öneri" üslubundadır; son karar öğretmenindir (§10).
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_ui/lumen_ui.dart';

import '../attendance_sheet.dart';
import '../auth/web_access.dart';
import '../class_overview.dart';
import '../i18n.dart';
import '../report/class_report.dart';
import 'ai_view.dart';
import 'common.dart';
import 'exams_tab.dart';
import 'members_tab.dart';
import 'sms_tab.dart';

class ClassScreen extends StatelessWidget {
  const ClassScreen({super.key, required this.classId});

  final String classId;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cd = app.data.classData(classId);
    return DefaultTabController(
      length: 6,
      child: LumenScaffold(
        title: isolated(cd?.name ?? classId),
        bottom: TabBar(
          // Altı sekme dar pencerede kesilmesin diye kaydırılabilir.
          isScrollable: true,
          tabAlignment: TabAlignment.center,
          tabs: [
            Tab(key: const Key('tab-risk'), text: context.t(WebKeys.tabRisk)),
            Tab(
              key: const Key('tab-attendance'),
              text: context.t(WebKeys.tabAttendance),
            ),
            Tab(key: const Key('tab-exams'), text: context.t(WebKeys.tabExams)),
            Tab(key: const Key('tab-sms'), text: context.t(WebKeys.tabSms)),
            Tab(key: const Key('tab-ai'), text: context.t(WebKeys.tabAi)),
            Tab(
              key: const Key('tab-members'),
              text: context.t(WebKeys.tabMembers),
            ),
          ],
        ),
        body: FutureBuilder(
          future: app.access.verifiedRoster(classId),
          builder: (context, snap) {
            // Yeniden çizimde (dil, hub durumu) önceki sonuç gösterilmeye
            // devam eder; böylece kaydedilmemiş yoklama seçimleri kaybolmaz.
            if (snap.connectionState != ConnectionState.done && !snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final roster = snap.data;
            if (cd == null || roster == null) {
              return Center(child: Text(context.t(WebKeys.rosterInvalid)));
            }
            return TabBarView(
              children: [
                _RiskTab(roster: roster.roster, classId: classId),
                _AttendanceTab(roster: roster.roster, classId: classId),
                ExamsTab(roster: roster.roster, classId: classId),
                SmsTab(roster: roster.roster, classId: classId),
                AiTab(classId: classId),
                MembersTab(roster: roster.roster, classId: classId),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _RiskTab extends StatelessWidget {
  const _RiskTab({required this.roster, required this.classId});

  final Roster roster;
  final String classId;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final code = app.languageCode;
    final cd = app.data.classData(classId)!;
    final now = app.access.today();
    final term = termFor(now);
    final rows = classRiskRows(roster, cd.log, asOf: now);
    String average(double v) =>
        v.toStringAsFixed(1).replaceAll('.', localeFor(code).decimalSeparator);
    return CenteredPage(
      children: [
        Text(
          context.t(WebKeys.termInfo, {
            'start': dayText(formatDay(term.start)),
            'end': dayText(formatDay(term.end)),
          }),
        ),
        Text(context.t(WebKeys.pendingCount, {'count': cd.pending.length})),
        const SizedBox(height: 8),
        if (rows.isEmpty)
          const _NoStudents()
        else ...[
          OutlinedButton.icon(
            key: const Key('report'),
            onPressed: () => _printReport(context, rows),
            icon: const Icon(Icons.print),
            label: Text(context.t(WebKeys.reportButton)),
          ),
          const SizedBox(height: 12),
          WideTable(
            child: DataTable(
              key: const Key('risk-table'),
              dataRowMinHeight: 64,
              dataRowMaxHeight: double.infinity,
              columns: [
                DataColumn(label: Text(context.t(WebKeys.colStudent))),
                DataColumn(label: Text(context.t(I18nKeys.riskParamAbsence))),
                DataColumn(label: Text(context.t(I18nKeys.riskParamExam))),
                DataColumn(label: Text(context.t(I18nKeys.riskParamMeeting))),
                DataColumn(label: Text(context.t(WebKeys.colOverall))),
                DataColumn(label: Text(context.t(WebKeys.colScore))),
                DataColumn(label: Text(context.t(WebKeys.colReason))),
              ],
              rows: [
                for (final r in rows)
                  DataRow(
                    key: ValueKey('risk-${r.member.id}'),
                    cells: [
                      DataCell(
                        Text(
                          isolated(r.member.displayName),
                          key: Key('student-${r.member.id}'),
                          style: const TextStyle(
                            decoration: TextDecoration.underline,
                          ),
                        ),
                        onTap: () => _showStudent(context, r, code),
                      ),
                      DataCell(
                        RiskCell(
                          light: r.status.absenceLight,
                          value: context.t(WebKeys.absenceDays, {
                            'days': r.status.inputs.absenceDays,
                          }),
                        ),
                      ),
                      DataCell(
                        RiskCell(
                          light: r.status.examLight,
                          value: r.examAverage == null
                              ? null
                              : context.t(WebKeys.examAverage, {
                                  'average': average(r.examAverage!),
                                }),
                        ),
                      ),
                      DataCell(
                        RiskCell(
                          light: r.status.meetingLight,
                          value: context.t(WebKeys.meetingCount, {
                            'count': r.status.inputs.meetingCount,
                          }),
                        ),
                      ),
                      DataCell(RiskCell(light: r.status.overall)),
                      DataCell(Text(r.status.scoreText(code))),
                      // Açıklama alt alta yazılır; tablo ekrana sığar ve ortada
                      // durur.
                      DataCell(
                        Container(
                          width: 300,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            [for (final k in r.status.reasonKeys) context.t(k)]
                                .join('\n'),
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        Text(
          context.t(I18nKeys.riskDisclaimer),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  /// Sınıf raporu: yazdırma penceresi açılır, öğretmen "PDF olarak kaydet"i
  /// seçebilir. Önce kişisel veri uyarısı gösterilir.
  Future<void> _printReport(BuildContext context, List<StudentRow> rows) async {
    final app = AppScope.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.t(WebKeys.reportButton)),
        content: SizedBox(
          width: 440,
          child: Text(context.t(WebKeys.reportWarning)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            key: const Key('report-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(context.t(WebKeys.reportPrint)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final now = app.access.today();
    await app.files.printHtml(
      classReportHtml(
        ClassReport(
          schoolName: app.data.hub?.schoolName ?? '',
          className: app.data.classData(classId)?.name ?? classId,
          teacherName: app.session!.account.displayName,
          term: termFor(now),
          today: now,
          rows: rows,
          languageCode: app.languageCode,
          // Flutter yazı tiplerini `assets/<varlık yolu>` altına koyar.
          fontBaseUrl: Uri.base.resolve('assets/assets/fonts/').toString(),
        ),
      ),
    );
  }

  /// Öğrenci risk görünümü: öğretmen, veli ve müdür aynı bileşeni görür
  /// (ADR-018).
  void _showStudent(BuildContext context, StudentRow r, String code) =>
      unawaited(
        showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(isolated(r.member.displayName)),
            content: SizedBox(
              width: 520,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    StudentRiskView(status: r.status, languageCode: code),
                    StudentAiPanel(
                      roster: roster,
                      classId: classId,
                      studentId: r.member.id,
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                key: const Key('student-close'),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(MaterialLocalizations.of(context).closeButtonLabel),
              ),
            ],
          ),
        ),
      );
}

class _AttendanceTab extends StatefulWidget {
  const _AttendanceTab({required this.roster, required this.classId});

  final Roster roster;
  final String classId;

  @override
  State<_AttendanceTab> createState() => _AttendanceTabState();
}

class _AttendanceTabState extends State<_AttendanceTab> {
  late String _day;
  Map<String, AttendanceStatus?> _saved = {};
  Map<String, AttendanceStatus?> _edited = {};
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    _day = formatDay(AppScope.of(context).access.today());
    _load();
  }

  void _load() {
    final cd = AppScope.of(context).data.classData(widget.classId)!;
    _saved = attendanceOn(cd.log, [
      for (final m in studentsOf(widget.roster)) m.id,
    ], _day);
    _edited = {..._saved};
  }

  Future<void> _pickDay() async {
    final current = parseDay(_day);
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(current.year - 1),
      lastDate: DateTime(current.year + 1, 12, 31),
    );
    if (picked == null) return;
    setState(() {
      _day = formatDay(DateTime.utc(picked.year, picked.month, picked.day));
      _load();
    });
  }

  Future<void> _save() async {
    final app = AppScope.of(context);
    final items = attendanceChanges(_saved, _edited, _day);
    if (items.isEmpty) {
      showMessage(context, context.t(WebKeys.attNothing));
      return;
    }
    try {
      await app.access.recordEvents(
        app.session!.account,
        widget.classId,
        items,
      );
      if (!mounted) return;
      setState(_load);
      app.dataChanged();
      showMessage(
        context,
        context.t(WebKeys.attSaved, {'count': items.length}),
      );
    } on SignInError catch (e) {
      if (mounted) showMessage(context, signInMessage(context, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cd = AppScope.of(context).data.classData(widget.classId)!;
    final students = studentsOf(widget.roster);
    return CenteredPage(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              key: const Key('att-date'),
              onPressed: _pickDay,
              icon: const Icon(Icons.calendar_month),
              label: Text(context.t(WebKeys.attDate, {'date': dayText(_day)})),
            ),
            OutlinedButton(
              key: const Key('att-all-present'),
              onPressed: () =>
                  setState(() => _edited = allPresent(_edited.keys)),
              child: Text(context.t(WebKeys.attAllPresent)),
            ),
            OutlinedButton(
              key: const Key('att-copy-last-week'),
              onPressed: () => setState(
                () => _edited = copyFromLastWeek(cd.log, _edited, _day),
              ),
              child: Text(context.t(WebKeys.attCopyLastWeek)),
            ),
            FilledButton.icon(
              key: const Key('att-save'),
              onPressed: _save,
              icon: const Icon(Icons.save),
              label: Text(context.t(WebKeys.attSave)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (students.isEmpty)
          const _NoStudents()
        else
          WideTable(
            child: DataTable(
              key: const Key('attendance-table'),
              columns: [
                DataColumn(label: Text(context.t(WebKeys.colStudent))),
                DataColumn(label: Text(context.t(WebKeys.tabAttendance))),
              ],
              rows: [
                for (final m in students)
                  DataRow(
                    cells: [
                      DataCell(Text(isolated(m.displayName))),
                      DataCell(
                        SegmentedButton<AttendanceStatus>(
                          key: Key('att-${m.id}'),
                          emptySelectionAllowed: true,
                          showSelectedIcon: false,
                          selected: {?_edited[m.id]},
                          onSelectionChanged: (s) => setState(
                            () => _edited[m.id] = s.isEmpty ? null : s.first,
                          ),
                          segments: [
                            ButtonSegment(
                              value: AttendanceStatus.present,
                              label: Text(context.t(WebKeys.attPresent)),
                            ),
                            ButtonSegment(
                              value: AttendanceStatus.absent,
                              label: Text(context.t(WebKeys.attAbsent)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Öğrencisi olmayan sınıf: boş tablo yerine nereden ekleneceğini söyler.
class _NoStudents extends StatelessWidget {
  const _NoStudents();

  @override
  Widget build(BuildContext context) => Padding(
    key: const Key('class-no-students'),
    padding: const EdgeInsets.all(16),
    child: Text(
      context.t(WebKeys.classNoStudents),
      textAlign: TextAlign.center,
    ),
  );
}
