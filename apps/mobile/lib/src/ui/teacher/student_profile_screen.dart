/// Öğrenci profili (Adım 6): en üstte trafik ışıklı Öğrenci Risk Durumu
/// (ADR-018), altında son yoklamalar, sınav notları ve veli görüşmeleri.
library;

import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_ui/lumen_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/sign_in.dart';
import '../../i18n/i18n.dart';
import '../common.dart';
import 'ai_screen.dart';
import 'exams_screen.dart';
import 'meeting_screen.dart';
import 'teacher_common.dart';

class StudentProfileScreen extends StatelessWidget {
  const StudentProfileScreen({
    super.key,
    required this.classId,
    required this.studentId,
  });

  final String classId;
  final String studentId;

  Future<void> _deleteMeeting(BuildContext context, Event meeting) async {
    final app = AppScope.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(c.t(I18nKeys.meetingDeleteConfirm)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: Text(c.t(I18nKeys.commonCancel)),
          ),
          FilledButton(
            key: const Key('confirm-delete'),
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(c.t(I18nKeys.commonDelete)),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await app.record(classId, [
        (EventTypes.delete, {'targetId': meeting.id}),
      ]);
    } on SignInError catch (e) {
      if (context.mounted) showMessage(context, signInMessage(context, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final lang = app.languageCode;
    final roster = app.roster(classId);
    final student = roster?.member(studentId);
    final log = app.eventLog(classId);
    final asOf = app.today;
    final status = evaluateStudent(
      studentId,
      riskInputsFromLog(log, studentId, term: termFor(asOf), asOf: asOf),
    );
    final attendance = AttendanceView.fromLog(log)
        .recordsOf(studentId)
        .take(10);
    final exams = ExamView.fromLog(log).resultsFor(studentId);
    final meetings = meetingsOf(log, studentId);
    final guardians = [
      for (final m in roster?.members ?? const <RosterMember>[])
        if (m.role == MemberRole.guardian &&
            m.linkedStudentIds.contains(studentId))
          m,
    ];
    final text = Theme.of(context).textTheme;

    Widget section(String title) => Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 4),
      child: Text(title, style: text.titleMedium),
    );
    Widget empty() => Text(context.t(I18nKeys.commonEmpty));

    return LumenScaffold(
      title: student?.displayName ?? studentId,
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          StudentRiskView(status: status, languageCode: lang),
          section(context.t(I18nKeys.profileAttendance)),
          if (attendance.isEmpty) empty(),
          for (final (day, s) in attendance)
            ListTile(
              dense: true,
              leading: Icon(
                s == AttendanceStatus.absent ? Icons.close : Icons.check,
              ),
              title: Text(day),
              trailing: Text(
                context.t(
                  s == AttendanceStatus.absent
                      ? I18nKeys.attendanceAbsent
                      : I18nKeys.attendancePresent,
                ),
              ),
            ),
          section(context.t(I18nKeys.profileExams)),
          if (exams.isEmpty) empty(),
          for (final (x, percent) in exams)
            ListTile(
              dense: true,
              title: Text(examTitle(context, x)),
              subtitle: Text(x.date),
              trailing: Text(
                '${formatNumber(percent, lang)} / 100',
                style: text.titleSmall,
              ),
            ),
          section(context.t(I18nKeys.profileGuardians)),
          if (guardians.isEmpty) empty(),
          for (final g in guardians)
            ListTile(
              key: Key('guardian-${g.id}'),
              dense: true,
              leading: Icon(
                g.contactMode == ContactMode.sms
                    ? Icons.sms_outlined
                    : Icons.family_restroom,
              ),
              title: Text(g.displayName),
              trailing: Text(
                context.t(
                  hasGuardianConsent(log, studentId, g.id)
                      ? I18nKeys.consentGiven
                      : I18nKeys.consentNone,
                ),
              ),
            ),
          section(context.t(I18nKeys.profileMeetings)),
          if (meetings.isEmpty) empty(),
          for (final m in meetings)
            ListTile(
              key: Key('meeting-${m.id}'),
              dense: true,
              title: Text(m.data['date']! as String),
              subtitle: Text(
                [
                  if (m.data['guardianId'] case final String g)
                    roster?.member(g)?.displayName ?? g,
                  if (m.data['note'] case final String n when n.isNotEmpty) n,
                ].join(' · '),
              ),
              trailing: IconButton(
                key: Key('delete-meeting-${m.id}'),
                icon: const Icon(Icons.delete_outline),
                tooltip: context.t(I18nKeys.commonDelete),
                onPressed: () => _deleteMeeting(context, m),
              ),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('add-meeting'),
            icon: const Icon(Icons.add_comment_outlined),
            label: Text(context.t(I18nKeys.meetingAdd)),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    MeetingScreen(classId: classId, studentId: studentId),
              ),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('open-ai'),
            icon: const Icon(Icons.auto_awesome_outlined),
            label: Text(context.t(I18nKeys.teacherAi)),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    AiScreen(classId: classId, studentId: studentId),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
