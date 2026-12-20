/// YZ önerisi (Adım 10, §4, ADR-043, ADR-020): öğretmen bir öğrenci için
/// görev seçer, hub'ın ürettiği sonucu kaynak etiketiyle görür, paylaşılacak
/// metni düzenler ve onaylar.
///
/// - Üretim hub'dadır; ekran bu adım için hub'a bağlı olmalıdır.
/// - Onaylanan metin `ai_note` olayı olarak yazılır (çevrimdışı da çalışır) ve
///   eşitlemeyle yalnızca öğrencinin velisine, seçilirse öğrenciye de gider.
/// - Devamsızlık kontrol listesi yalnızca öğretmene gösterilir; paylaşılamaz.
library;

import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_ui/lumen_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_controller.dart';
import '../../auth/sign_in.dart';
import '../../i18n/i18n.dart';
import '../common.dart';
import '../home_screen.dart' show formatDateTime;

/// Öğretmen ekranında sunulan görevler (öğrenciye özgü olanlar).
const aiScreenTasks = [
  AiTask.examAnalysis,
  AiTask.absenceChecklist,
  AiTask.guardianDraft,
];

/// Sonuçtan paylaşılabilecek metin; paylaşılamayan görevde `null`.
String? shareableText(AiResult r) {
  if (teacherOnlyAiTasks.contains(r.task)) return null;
  return switch (r.task) {
    AiTask.examAnalysis => r.data['guardianSummary'] as String?,
    _ => r.data['text'] as String?,
  };
}

/// Görevin varsayılan hedef kitlesi.
String defaultAudience(AiTask task) => guardianOnlyAiTasks.contains(task)
    ? AiNoteAudience.guardian
    : AiNoteAudience.studentGuardian;

String audienceLabel(BuildContext context, String audience) => context.t(
  audience == AiNoteAudience.guardian
      ? I18nKeys.aiAudienceGuardian
      : I18nKeys.aiAudienceBoth,
);

class AiScreen extends StatefulWidget {
  const AiScreen({super.key, required this.classId, required this.studentId});

  final String classId;
  final String studentId;

  @override
  State<AiScreen> createState() => _AiScreenState();
}

class _AiScreenState extends State<AiScreen> {
  AiTask _task = AiTask.examAnalysis;
  String? _locale;
  AiResult? _result;
  String _audience = AiNoteAudience.studentGuardian;
  final _text = TextEditingController();
  bool _busy = false;
  SignInError? _error;

  String get classId => widget.classId;
  String get studentId => widget.studentId;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  /// Notun varsayılan dili: öğrencinin ilk velisinin roster'daki dili.
  String _defaultLocale(AppController app) {
    final members = app.roster(classId)?.members ?? const <RosterMember>[];
    for (final m in members) {
      if (m.role == MemberRole.guardian &&
          m.linkedStudentIds.contains(studentId)) {
        return localeFor(m.language).code;
      }
    }
    return app.languageCode;
  }

  Future<void> _generate() async {
    final app = AppScope.of(context);
    final locale = _locale ?? _defaultLocale(app);
    setState(() => _busy = true);
    try {
      final r = await app.generateAi(
        classId,
        _task,
        studentId: studentId,
        locale: locale,
      );
      if (!mounted) return;
      setState(() {
        _result = r;
        _error = null;
        _text.text = shareableText(r) ?? '';
        _audience = defaultAudience(r.task);
      });
    } on SignInError catch (e) {
      if (!mounted) return;
      if (e.problem == SignInProblem.unreachable ||
          e.problem == SignInProblem.tokenExpired) {
        setState(() => _error = e);
      } else {
        showMessage(context, signInMessage(context, e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share(AiResult r) async {
    final text = _text.text.trim();
    if (text.isEmpty) {
      showMessage(context, context.t(I18nKeys.aiEmpty));
      return;
    }
    final term = forbiddenTermIn(text);
    if (term != null) {
      showMessage(context, context.t(I18nKeys.aiForbidden, {'term': term}));
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(c.t(I18nKeys.aiConfirmTitle)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _NoteText(text, r.locale, key: const Key('ai-confirm-text')),
              const SizedBox(height: 12),
              Text(
                c.t(I18nKeys.aiConfirmNote, {
                  'audience': audienceLabel(c, _audience),
                }),
                style: Theme.of(c).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: Text(c.t(I18nKeys.commonCancel)),
          ),
          FilledButton(
            key: const Key('ai-confirm-share'),
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(c.t(I18nKeys.aiShare)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await AppScope.of(context).shareAiNote(
        classId,
        studentId: studentId,
        result: r,
        text: text,
        audience: _audience,
      );
      if (!mounted) return;
      setState(() {
        _result = null;
        _text.clear();
      });
      showMessage(context, context.t(I18nKeys.aiShared));
    } on SignInError catch (e) {
      if (mounted) showMessage(context, signInMessage(context, e));
    }
  }

  Future<void> _undo(AiNote note) async {
    final app = AppScope.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(c.t(I18nKeys.aiUndoConfirm)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: Text(c.t(I18nKeys.commonCancel)),
          ),
          FilledButton(
            key: const Key('confirm-undo'),
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(c.t(I18nKeys.aiUndo)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await app.record(classId, [
        (EventTypes.delete, {'targetId': note.id}),
      ]);
    } on SignInError catch (e) {
      if (mounted) showMessage(context, signInMessage(context, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final lang = app.languageCode;
    final student = app.roster(classId)?.member(studentId);
    final locale = _locale ?? _defaultLocale(app);
    final offline = _error != null || app.hubReachable == false;
    final notes = app.teacherAiNotes(classId, studentId);
    final result = _result;
    final text = Theme.of(context).textTheme;

    return LumenScaffold(
      title: context.t(I18nKeys.aiTitle, {
        'name': student?.displayName ?? studentId,
      }),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(context.t(I18nKeys.aiTaskLabel), style: text.titleSmall),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final t in aiScreenTasks)
                ChoiceChip(
                  key: Key('ai-task-${t.name}'),
                  label: Text(context.t(SmsAiKeys.aiTask(t.name))),
                  selected: _task == t,
                  onSelected: _busy
                      ? null
                      : (_) => setState(() {
                          _task = t;
                          _result = null;
                        }),
                ),
            ],
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: const Key('ai-locale'),
            initialValue: locale,
            decoration: InputDecoration(
              labelText: context.t(I18nKeys.aiLanguage),
            ),
            items: [
              for (final l in supportedLocales)
                DropdownMenuItem(value: l.code, child: Text(l.nativeName)),
            ],
            onChanged: _busy ? null : (v) => setState(() => _locale = v),
          ),
          const SizedBox(height: 12),
          if (offline)
            Card(
              key: const Key('ai-needs-hub'),
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.wifi_off),
                    title: Text(context.t(I18nKeys.aiNeedsHub)),
                    subtitle: _error == null
                        ? null
                        : Text(signInMessage(context, _error!)),
                  ),
                  TextButton.icon(
                    key: const Key('ai-retry'),
                    icon: const Icon(Icons.refresh),
                    label: Text(context.t(I18nKeys.smsReload)),
                    onPressed: _busy ? null : _generate,
                  ),
                ],
              ),
            ),
          FilledButton.icon(
            key: const Key('ai-generate'),
            icon: const Icon(Icons.auto_awesome_outlined),
            label: Text(context.t(I18nKeys.aiGenerate)),
            onPressed: offline || _busy ? null : _generate,
          ),
          if (_busy) const LinearProgressIndicator(),
          if (result != null) ...[
            const SizedBox(height: 16),
            _ResultCard(result: result, languageCode: lang),
            if (shareableText(result) == null)
              Card(
                key: const Key('ai-teacher-only'),
                color: Theme.of(context).colorScheme.secondaryContainer,
                child: ListTile(
                  leading: const Icon(Icons.lock_outline),
                  title: Text(context.t(I18nKeys.aiTeacherOnly)),
                ),
              )
            else ...[
              const SizedBox(height: 12),
              TextField(
                key: const Key('ai-edit'),
                controller: _text,
                minLines: 3,
                maxLines: 8,
                maxLength: aiNoteMaxLength,
                textDirection: localeFor(result.locale).isRtl
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                decoration: InputDecoration(
                  labelText: context.t(I18nKeys.aiEdit),
                  border: const OutlineInputBorder(),
                ),
              ),
              if (!guardianOnlyAiTasks.contains(result.task)) ...[
                Text(context.t(I18nKeys.aiAudience), style: text.titleSmall),
                const SizedBox(height: 4),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(
                      value: AiNoteAudience.studentGuardian,
                      label: Text(
                        context.t(I18nKeys.aiAudienceBoth),
                        key: const Key('ai-audience-both'),
                      ),
                    ),
                    ButtonSegment(
                      value: AiNoteAudience.guardian,
                      label: Text(
                        context.t(I18nKeys.aiAudienceGuardian),
                        key: const Key('ai-audience-guardian'),
                      ),
                    ),
                  ],
                  selected: {_audience},
                  onSelectionChanged: (s) =>
                      setState(() => _audience = s.single),
                ),
              ] else
                Text(
                  '${context.t(I18nKeys.aiAudience)} '
                  '${context.t(I18nKeys.aiAudienceGuardian)}',
                  style: text.bodySmall,
                ),
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const Key('ai-share'),
                icon: const Icon(Icons.verified_outlined),
                label: Text(context.t(I18nKeys.aiShare)),
                onPressed: () => _share(result),
              ),
            ],
          ],
          const SizedBox(height: 24),
          Text(context.t(I18nKeys.aiSharedNotes), style: text.titleMedium),
          if (notes.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(context.t(I18nKeys.aiNoNotes)),
            ),
          for (final n in notes)
            Card(
              key: Key('ai-note-${n.id}'),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _NoteText(n.text, n.locale),
                    const SizedBox(height: 6),
                    Text(
                      [
                        context.t(SmsAiKeys.aiTask(n.task.name)),
                        audienceLabel(context, n.audience),
                        formatDateTime(context, n.approvedAt.toLocal()),
                      ].join(' · '),
                      style: text.bodySmall,
                    ),
                    Row(
                      children: [
                        SourceLabel(source: n.source, languageCode: lang),
                        const Spacer(),
                        TextButton.icon(
                          key: Key('ai-undo-${n.id}'),
                          icon: const Icon(Icons.undo),
                          label: Text(context.t(I18nKeys.aiUndo)),
                          onPressed: () => _undo(n),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Notun kendi dilinin yönüyle gösterilen metni.
class _NoteText extends StatelessWidget {
  const _NoteText(this.text, this.locale, {super.key});

  final String text;
  final String locale;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: localeFor(locale).isRtl
        ? TextDirection.rtl
        : TextDirection.ltr,
    child: Text(text, style: Theme.of(context).textTheme.bodyLarge),
  );
}

/// Hub'ın döndürdüğü sonuç: öğretmene yönelik özet ve maddeler, kaynak
/// etiketi ve "öğretmen doğrulamalı" notu.
class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result, required this.languageCode});

  final AiResult result;
  final String languageCode;

  List<String> _list(String key) => [
    for (final v in (result.data[key] as List<Object?>?) ?? const [])
      if (v is String) v,
  ];

  @override
  Widget build(BuildContext context) {
    final d = result.data;
    final text = Theme.of(context).textTheme;
    final sections = <(String, List<String>)>[
      if (result.task == AiTask.examAnalysis) ...[
        (
          I18nKeys.aiTeacherSummary,
          [if (d['teacherSummary'] case final String s) s],
        ),
        (I18nKeys.aiSuggestions, _list('suggestionTexts')),
      ],
      if (result.task == AiTask.absenceChecklist) ...[
        (I18nKeys.aiTeacherSummary, [if (d['summary'] case final String s) s]),
        (I18nKeys.aiPatterns, _list('patternTexts')),
        (I18nKeys.aiReasons, _list('reasonTexts')),
      ],
    ];
    return Card(
      key: const Key('ai-result'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Directionality(
          textDirection: localeFor(result.locale).isRtl
              ? TextDirection.rtl
              : TextDirection.ltr,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (title, lines) in sections)
                if (lines.isNotEmpty) ...[
                  Text(context.t(title), style: text.titleSmall),
                  for (final l in lines) Text('• $l'),
                  const SizedBox(height: 8),
                ],
              if (d['note'] case final String note)
                Text(note, style: text.bodySmall),
              const SizedBox(height: 4),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: SourceLabel(
                  source: result.source,
                  languageCode: languageCode,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
