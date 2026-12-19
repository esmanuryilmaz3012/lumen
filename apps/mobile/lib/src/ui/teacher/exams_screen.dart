/// Sınavlar (Adım 6): sınav listesi, yeni sınav, öğrenci başına not girişi
/// ve düzeltme. Sınav kimliği cihazda üretilir, adı olayın `title` alanındadır
/// (ADR-018).
library;

import 'dart:math';

import 'package:lumen_core/lumen_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/sign_in.dart';
import '../../i18n/i18n.dart';
import '../common.dart';
import 'teacher_common.dart';

class ExamsScreen extends StatelessWidget {
  const ExamsScreen({super.key, required this.classId});

  final String classId;

  void _open(BuildContext context, ExamSummary? exam) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ExamEntryScreen(classId: classId, exam: exam),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final lang = app.languageCode;
    final exams = ExamView.fromLog(app.eventLog(classId)).exams();
    return LumenScaffold(
      title: '${context.t(I18nKeys.teacherExams)} · ${app.className(classId)}',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FilledButton.icon(
            key: const Key('new-exam'),
            icon: const Icon(Icons.add),
            label: Text(context.t(I18nKeys.examNew)),
            onPressed: () => _open(context, null),
          ),
          const SizedBox(height: 12),
          if (exams.isEmpty) Text(context.t(I18nKeys.examNone)),
          for (final x in exams)
            Card(
              child: ListTile(
                key: Key('exam-${x.examId}'),
                title: Text(examTitle(context, x)),
                subtitle: Text(
                  '${x.date} · ${context.t(I18nKeys.examEntries, {'count': x.resultCount, 'max': formatNumber(x.maxScore, lang)})}',
                ),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => _open(context, x),
              ),
            ),
        ],
      ),
    );
  }
}

String examTitle(BuildContext context, ExamSummary x) =>
    x.title ?? context.t(I18nKeys.examUntitled, {'date': x.date});

/// Yeni sınav ([exam] `null`) ya da var olan sınavın notları.
class ExamEntryScreen extends StatefulWidget {
  const ExamEntryScreen({super.key, required this.classId, this.exam});

  final String classId;
  final ExamSummary? exam;

  @override
  State<ExamEntryScreen> createState() => _ExamEntryScreenState();
}

class _ExamEntryScreenState extends State<ExamEntryScreen> {
  final _title = TextEditingController();
  final _max = TextEditingController(text: '100');
  final _scores = <String, TextEditingController>{};
  Map<String, double> _saved = const {};
  DateTime? _day;
  bool _saving = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_day != null) return;
    final app = AppScope.of(context);
    final x = widget.exam;
    _day = x == null ? app.today : parseDay(x.date);
    if (x != null) {
      _title.text = x.title ?? '';
      _max.text = formatNumber(x.maxScore, app.languageCode);
      _saved = ExamView.fromLog(app.eventLog(widget.classId))
          .scoresOf(x.examId);
    }
    for (final s in app.students(widget.classId)) {
      final v = _saved[s.id];
      _scores[s.id] = TextEditingController(
        text: v == null ? '' : formatNumber(v, app.languageCode),
      );
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _max.dispose();
    for (final c in _scores.values) {
      c.dispose();
    }
    super.dispose();
  }

  static String _newExamId() {
    final r = Random.secure();
    return 'exam-${List.generate(8, (_) => r.nextInt(16).toRadixString(16)).join()}';
  }

  Future<void> _save() async {
    final app = AppScope.of(context);
    final x = widget.exam;
    final title = _title.text.trim();
    final max = parseNumber(_max.text);
    String? problem;
    if (x == null && title.isEmpty) {
      problem = context.t(I18nKeys.examTitleRequired);
    } else if (max == null || max <= 0) {
      problem = context.t(I18nKeys.examMaxInvalid);
    }
    final items = <(String, Map<String, Object?>)>[];
    final examId = x?.examId ?? _newExamId();
    if (problem == null) {
      for (final e in _scores.entries) {
        if (e.value.text.trim().isEmpty) continue;
        final score = parseNumber(e.value.text);
        if (score == null || score < 0 || score > max!) {
          problem = context.t(I18nKeys.examScoreInvalid, {
            'max': formatNumber(max!, app.languageCode),
          });
          break;
        }
        if (_saved[e.key] == score) continue;
        items.add((
          EventTypes.examResult,
          {
            'studentId': e.key,
            'examId': examId,
            'date': formatDay(_day!),
            'score': score,
            'maxScore': max,
            if (title.isNotEmpty) 'title': title,
          },
        ));
      }
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    if (items.isEmpty) {
      showMessage(context, context.t(I18nKeys.attendanceNothingToSave));
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await app.record(widget.classId, items);
      if (!mounted) return;
      showMessage(context, context.t(I18nKeys.commonSaved));
      Navigator.of(context).pop();
    } on SignInError catch (e) {
      if (mounted) setState(() => _error = signInMessage(context, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final x = widget.exam;
    final isNew = x == null;
    return LumenScaffold(
      title: isNew ? context.t(I18nKeys.examNew) : examTitle(context, x),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Var olan sınavın adı, tarihi ve en yüksek puanı sabittir; yalnızca
          // notlar düzeltilir.
          TextField(
            key: const Key('exam-title'),
            controller: _title,
            enabled: isNew,
            decoration: InputDecoration(
              labelText: context.t(I18nKeys.examTitle),
            ),
          ),
          IgnorePointer(
            ignoring: !isNew,
            child: DayTile(
              key: const Key('exam-date'),
              day: _day!,
              onChanged: (d) => setState(() => _day = d),
            ),
          ),
          TextField(
            key: const Key('exam-max'),
            controller: _max,
            enabled: isNew,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: context.t(I18nKeys.examMaxScore),
            ),
          ),
          const SizedBox(height: 16),
          for (final s in app.students(widget.classId))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(child: Text(s.displayName)),
                  SizedBox(
                    width: 110,
                    child: TextField(
                      key: Key('score-${s.id}'),
                      controller: _scores[s.id],
                      textAlign: TextAlign.center,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (_error != null) ErrorText(_error!),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const Key('save-exam'),
            icon: const Icon(Icons.save_outlined),
            label: Text(context.t(I18nKeys.commonSave)),
            onPressed: _saving ? null : _save,
          ),
        ],
      ),
    );
  }
}
