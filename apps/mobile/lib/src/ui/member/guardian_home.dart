/// Veli ana ekranı (Adım 10, §5.4, ADR-018, ADR-019): bağlı öğrencinin risk
/// görünümü (öğretmenle aynı), devamsızlık analizi, sınav sonuçları, ödevler
/// ve ders notları. Açıklamalar Katman 1 şablondur ve kaynak etiketi taşır.
///
/// Veli yalnızca bağlı olduğu öğrencileri görür (ADR-010). Veri cihazdaki
/// kesitten gelir; internet ve hub gerekmez.
library;

import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_ui/lumen_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../content_cards.dart';
import 'member_common.dart';

/// En çok gösterilecek devamsız gün sayısı.
const _maxDates = 10;

class GuardianHome extends StatefulWidget {
  const GuardianHome({super.key, this.openLink = openExternally});

  final LinkOpener openLink;

  @override
  State<GuardianHome> createState() => _GuardianHomeState();
}

class _GuardianHomeState extends State<GuardianHome> {
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final lang = app.languageCode;
    final slice = app.memberSlice();
    final children = app.memberStudents();
    final log = EventLog(slice?.events ?? const []);

    if (children.isEmpty) {
      return Column(
        key: const Key('guardian-home'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DataAsOf(slice: slice),
          EmptyNote(context.t(I18nKeys.memberNoStudents)),
        ],
      );
    }
    final child =
        children.where((c) => c.id == _selected).firstOrNull ?? children.first;
    final view = app.memberView(child.id);
    final a = view.attendance;
    final assignments = assignmentsOf(log);
    final notes = lessonNotesOf(log);

    return Column(
      key: const Key('guardian-home'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DataAsOf(slice: slice),
        if (children.length > 1) ...[
          const SizedBox(height: 8),
          Text(context.t(I18nKeys.guardianChild)),
          Wrap(
            spacing: 8,
            children: [
              for (final c in children)
                ChoiceChip(
                  key: Key('child-${c.id}'),
                  label: Text(c.displayName),
                  selected: c.id == child.id,
                  onSelected: (_) => setState(() => _selected = c.id),
                ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        Text(
          child.displayName,
          key: const Key('child-name'),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        StudentRiskView(status: view.status, languageCode: lang),
        TeacherNotes(notes: app.memberAiNotes(child.id)),

        SectionTitle(
          icon: Icons.event_busy_outlined,
          text: context.t(I18nKeys.guardianAbsenceAnalysis),
        ),
        Card(
          key: const Key('absence-analysis'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  context.t(I18nKeys.guardianTermAbsence, {
                    'days': a.absenceDays,
                    'left': a.remainingAllowance,
                  }),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  context.t(I18nKeys.guardianTwoWeeks, {
                    'last': a.last2Weeks,
                    'prev': a.prev2Weeks,
                  }),
                ),
                if (view.absenceDates.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    context.t(I18nKeys.guardianAbsenceDates, {
                      'dates': [
                        ...view.absenceDates.take(_maxDates),
                        if (view.absenceDates.length > _maxDates) '…',
                      ].join(', '),
                    }),
                  ),
                ],
                const Divider(height: 24),
                ExplainedText(
                  key: const Key('absence-explanation'),
                  text: absenceExplanation(a, lang),
                  source: AiSource.template,
                  languageCode: lang,
                ),
              ],
            ),
          ),
        ),

        SectionTitle(
          icon: Icons.fact_check_outlined,
          text: context.t(I18nKeys.guardianExams),
        ),
        Card(
          key: const Key('exam-results'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (view.exams.isEmpty)
                  EmptyNote(context.t(I18nKeys.guardianNoExams)),
                for (final x in view.exams)
                  ListTile(
                    key: Key('exam-${x.examId}'),
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.description_outlined),
                    title: Text(x.title ?? x.date),
                    subtitle: x.title == null ? null : Text(x.date),
                    trailing: Text(
                      context.t(I18nKeys.guardianExamScore, {
                        'score': formatPoints(x.score, lang),
                        'max': formatPoints(x.maxScore, lang),
                        'percent': x.percent.round(),
                      }),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                const Divider(height: 24),
                ExplainedText(
                  key: const Key('exam-explanation'),
                  text: examExplanation(view.termScores, lang),
                  source: AiSource.template,
                  languageCode: lang,
                ),
              ],
            ),
          ),
        ),

        SectionTitle(
          icon: Icons.assignment_outlined,
          text: context.t(I18nKeys.contentAssignments),
        ),
        if (assignments.isEmpty)
          EmptyNote(context.t(I18nKeys.memberNoAssignments)),
        for (final e in assignments) AssignmentTile(event: e),
        SectionTitle(
          icon: Icons.menu_book_outlined,
          text: context.t(I18nKeys.contentNotes),
        ),
        if (notes.isEmpty) EmptyNote(context.t(I18nKeys.memberNoNotes)),
        for (final e in notes)
          LessonNoteCard(event: e, openLink: widget.openLink),
      ],
    );
  }
}
