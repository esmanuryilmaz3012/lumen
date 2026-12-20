/// Öğretmenin sınıfları ve sınıf ekranı (Adım 6): her öğrencinin genel risk
/// ışığı, en riskli öğrenci üstte.
library;

import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_ui/lumen_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../common.dart';
import 'attendance_screen.dart';
import 'content_screen.dart';
import 'sms_screen.dart';
import 'exams_screen.dart';
import 'members_screen.dart';
import 'student_profile_screen.dart';

/// Öğretmen ana ekranındaki "Sınıflarım" listesi.
class TeacherClassList extends StatelessWidget {
  const TeacherClassList({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final classIds = app.session?.account.classIds ?? const <String>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.t(I18nKeys.teacherClasses),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        for (final c in classIds) _ClassCard(classId: c),
      ],
    );
  }
}

class _ClassCard extends StatelessWidget {
  const _ClassCard({required this.classId});

  final String classId;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final risk = app.classRisk(classId);
    int count(Light l) => risk.where((s) => s.overall == l).length;
    final pending = app.pendingCount(classId);
    return Card(
      child: ListTile(
        key: Key('class-$classId'),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        // Sınıfın en riskli öğrencisinin ışığı.
        leading: TrafficLight(
          light: risk.isEmpty ? null : risk.first.overall,
          languageCode: app.languageCode,
          size: TrafficLightSize.small,
          showWord: false,
        ),
        title: Text(
          app.className(classId),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        subtitle: Text(
          [
            context.t(I18nKeys.teacherStudentCount, {'count': risk.length}),
            context.t(I18nKeys.teacherClassRisk, {
              'red': count(Light.red),
              'yellow': count(Light.yellow),
            }),
            if (pending > 0)
              context.t(I18nKeys.teacherPending, {'count': pending}),
          ].join('\n'),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ClassScreen(classId: classId),
          ),
        ),
      ),
    );
  }
}

class ClassScreen extends StatelessWidget {
  const ClassScreen({super.key, required this.classId});

  final String classId;

  void _push(BuildContext context, Widget screen) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final lang = app.languageCode;
    final risk = app.classRisk(classId);
    final names = {for (final s in app.students(classId)) s.id: s.displayName};
    final pending = app.pendingCount(classId);
    return LumenScaffold(
      title: app.className(classId),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  key: const Key('open-attendance'),
                  icon: const Icon(Icons.fact_check_outlined),
                  label: Text(context.t(I18nKeys.teacherAttendance)),
                  onPressed: () =>
                      _push(context, AttendanceScreen(classId: classId)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonalIcon(
                  key: const Key('open-exams'),
                  icon: const Icon(Icons.assignment_outlined),
                  label: Text(context.t(I18nKeys.teacherExams)),
                  onPressed: () =>
                      _push(context, ExamsScreen(classId: classId)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('open-students'),
                  icon: const Icon(Icons.groups_outlined),
                  label: Text(context.t(I18nKeys.teacherStudents)),
                  onPressed: () =>
                      _push(context, MembersScreen(classId: classId)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('open-content'),
                  icon: const Icon(Icons.menu_book_outlined),
                  label: Text(context.t(I18nKeys.teacherContent)),
                  onPressed: () =>
                      _push(context, ContentScreen(classId: classId)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('open-sms'),
            icon: const Icon(Icons.sms_outlined),
            label: Text(context.t(I18nKeys.teacherSms)),
            onPressed: () => _push(context, SmsScreen(classId: classId)),
          ),
          if (pending > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                context.t(I18nKeys.teacherPending, {'count': pending}),
                key: const Key('pending'),
              ),
            ),
          const SizedBox(height: 12),
          if (risk.isEmpty) Text(context.t(I18nKeys.teacherNoStudents)),
          for (final s in risk)
            Card(
              child: ListTile(
                key: Key('student-${s.studentId}'),
                leading: TrafficLight(
                  light: s.overall,
                  languageCode: lang,
                  size: TrafficLightSize.small,
                  showWord: false,
                ),
                title: Text(names[s.studentId] ?? s.studentId),
                subtitle: Text(
                  '${lightWord(s.overall, lang)} · '
                  '${context.t(s.primaryReasonKey)}',
                ),
                trailing: Text(
                  s.scoreText(lang),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                onTap: () => _push(
                  context,
                  StudentProfileScreen(
                    classId: classId,
                    studentId: s.studentId,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
