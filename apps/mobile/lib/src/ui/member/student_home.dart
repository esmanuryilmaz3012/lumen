/// Öğrenci ana ekranı (Adım 10, §5.3, ADR-019): sade, büyük yazılı ve
/// ikonlu. Tek büyük trafik ışığı ve kısa açıklama, devamsızlık ve kalan
/// hak, ödevler, ders notları. Skor ve parametre ışıkları yoktur.
///
/// Veri cihazdaki kesitten gelir; internet ve hub gerekmez.
library;

import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_ui/lumen_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../content_cards.dart';
import 'member_common.dart';

class StudentHome extends StatelessWidget {
  const StudentHome({super.key, this.openLink = openExternally});

  final LinkOpener openLink;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final lang = app.languageCode;
    final slice = app.memberSlice();
    final me = app.session!.account.id;
    final view = app.memberView(me);
    final log = EventLog(slice?.events ?? const []);
    final assignments = assignmentsOf(log);
    final notes = lessonNotesOf(log);
    final t = Theme.of(context).textTheme;
    final a = view.attendance;

    return Column(
      key: const Key('student-home'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DataAsOf(slice: slice),
        const SizedBox(height: 8),
        SimpleRiskView(status: view.status, languageCode: lang),
        TeacherNotes(notes: app.memberAiNotes(me), large: true),
        SectionTitle(
          icon: Icons.event_busy_outlined,
          text: context.t(I18nKeys.studentAbsenceTitle),
          large: true,
        ),
        Card(
          key: const Key('student-absence'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  context.t(I18nKeys.studentAbsenceDays, {
                    'days': a.absenceDays,
                  }),
                  style: t.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  context.t(I18nKeys.studentAllowanceLeft, {
                    'days': a.remainingAllowance,
                  }),
                  key: const Key('student-allowance'),
                  style: t.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: LumenLightColors.text(view.status.absenceLight),
                  ),
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: a.allowanceDays == 0
                      ? 0
                      : a.remainingAllowance / a.allowanceDays,
                  minHeight: 10,
                  color: LumenLightColors.lamp(view.status.absenceLight),
                ),
              ],
            ),
          ),
        ),
        SectionTitle(
          icon: Icons.assignment_outlined,
          text: context.t(I18nKeys.contentAssignments),
          large: true,
        ),
        if (assignments.isEmpty)
          EmptyNote(context.t(I18nKeys.memberNoAssignments)),
        for (final e in assignments) AssignmentTile(event: e, large: true),
        SectionTitle(
          icon: Icons.menu_book_outlined,
          text: context.t(I18nKeys.contentNotes),
          large: true,
        ),
        if (notes.isEmpty) EmptyNote(context.t(I18nKeys.memberNoNotes)),
        for (final e in notes)
          LessonNoteCard(event: e, openLink: openLink, large: true),
      ],
    );
  }
}
