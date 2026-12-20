/// Yapay zekâ çıktılarının gösterimi (A-2b, ADR-034).
///
/// Her çıktı kartında kaynak etiketi (`ai.source.*`: şablon, hub modeli…) ve
/// "Bu bir öneridir; öğretmen doğrulamalıdır." notu bulunur. Çıktı saklanmaz,
/// öğrenciye veya veliye kendiliğinden gitmez; veli metinleri yalnızca
/// kopyalanabilir (SMS metni yalnızca şablondan üretilir, ADR-040).
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lumen_core/lumen_core.dart';

import '../ai/ai_assistant.dart';
import '../auth/web_access.dart';
import '../i18n.dart';
import 'common.dart';

/// Hata metni: oturum ve bağlantı sorunları ortak, gerisi hub kodu.
String aiErrorText(BuildContext context, Object e) => switch (e) {
  SignInError() => signInMessage(context, e),
  AiRejected(:final code) => context.t(WebKeys.aiRejected, {'code': code}),
  _ => context.t(WebKeys.aiRejected, {'code': 'error'}),
};

/// Kaynak etiketi: her çıktıda görünür.
class AiSourceLabel extends StatelessWidget {
  const AiSourceLabel(this.source, {super.key});

  final AiSource source;

  @override
  Widget build(BuildContext context) {
    final model = source != AiSource.template;
    return Chip(
      key: const Key('ai-source'),
      visualDensity: VisualDensity.compact,
      avatar: Icon(model ? Icons.memory : Icons.article_outlined, size: 18),
      label: Text(
        context.t(WebKeys.aiSource, {'source': context.t(source.labelKey)}),
      ),
    );
  }
}

/// Bir görevin çıktısı. Metinler çıktının dilinin yönüyle gösterilir.
class AiResultCard extends StatelessWidget {
  const AiResultCard(this.result, {super.key});

  final AiResult result;

  @override
  Widget build(BuildContext context) {
    final d = result.data;
    final dir = localeFor(result.locale).isRtl
        ? TextDirection.rtl
        : TextDirection.ltr;
    final theme = Theme.of(context);

    Widget text(String? s, {TextStyle? style, Key? key}) => SizedBox(
      width: double.infinity,
      child: Text(s ?? '', key: key, textDirection: dir, style: style),
    );
    Widget heading(String key) => Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 2),
      child: Text(context.t(key), style: theme.textTheme.titleSmall),
    );
    Widget bullets(Object? list) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final s in (list as List<Object?>? ?? const [])) text('• $s'),
      ],
    );

    final (List<Widget> body, String? copyText) = switch (result.task) {
      AiTask.examAnalysis => (
        [
          text(d['teacherSummary'] as String?, key: const Key('ai-text')),
          if ((d['suggestionTexts'] as List?)?.isNotEmpty ?? false) ...[
            heading(WebKeys.aiSuggestions),
            bullets(d['suggestionTexts']),
          ],
          heading(WebKeys.aiForGuardian),
          text(d['guardianSummary'] as String?),
        ],
        d['guardianSummary'] as String?,
      ),
      AiTask.absenceChecklist => (
        [
          text(d['summary'] as String?, key: const Key('ai-text')),
          if ((d['patternTexts'] as List?)?.isNotEmpty ?? false) ...[
            heading(WebKeys.aiPatterns),
            bullets(d['patternTexts']),
          ],
          if ((d['reasonTexts'] as List?)?.isNotEmpty ?? false) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: text(
                translate(SmsAiKeys.aiAbsenceIntro, result.locale),
                style: theme.textTheme.titleSmall,
              ),
            ),
            bullets(d['reasonTexts']),
          ],
          if (d['explanation'] case final String e when e.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 8), child: text(e)),
        ],
        null,
      ),
      AiTask.guardianDraft => (
        [text(d['text'] as String?, key: const Key('ai-text'))],
        d['text'] as String?,
      ),
      AiTask.lessonExplain => (
        [
          if (d['title'] case final String t when t.isNotEmpty)
            text(t, style: theme.textTheme.titleSmall),
          text(d['text'] as String?, key: const Key('ai-text')),
        ],
        d['text'] as String?,
      ),
      AiTask.translate => (
        [text(d['text'] as String?, key: const Key('ai-text'))],
        d['text'] as String?,
      ),
    };
    // Çeviride not yerine "Çevrildi / Çevrilmedi" etiketi gelir.
    final note = (d['note'] ?? d['label']) as String?;

    return Card(
      key: Key('ai-result-${result.task.name}'),
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  context.t(SmsAiKeys.aiTask(result.task.name)),
                  style: theme.textTheme.titleMedium,
                ),
                AiSourceLabel(result.source),
              ],
            ),
            const SizedBox(height: 8),
            ...body,
            if (note != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 18,
                    color: theme.colorScheme.secondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      note,
                      key: const Key('ai-note'),
                      textDirection: dir,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
            if (copyText != null && copyText.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                context.t(WebKeys.aiNotShared),
                style: theme.textTheme.bodySmall,
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  key: const Key('ai-copy'),
                  icon: const Icon(Icons.copy),
                  label: Text(context.t(WebKeys.aiCopy)),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: copyText));
                    if (context.mounted) {
                      showMessage(context, context.t(WebKeys.aiCopied));
                    }
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Öğrenci penceresindeki üç görev: sınav analizi, devamsızlık kontrol
/// listesi, veli bilgilendirme taslağı (velinin dilinde).
class StudentAiPanel extends StatefulWidget {
  const StudentAiPanel({
    super.key,
    required this.roster,
    required this.classId,
    required this.studentId,
  });

  final Roster roster;
  final String classId;
  final String studentId;

  static const tasks = [
    AiTask.examAnalysis,
    AiTask.absenceChecklist,
    AiTask.guardianDraft,
  ];

  @override
  State<StudentAiPanel> createState() => _StudentAiPanelState();
}

class _StudentAiPanelState extends State<StudentAiPanel> {
  final Map<AiTask, AiResult> _results = {};
  AiTask? _running;
  String? _error;

  Future<void> _run(AiTask task) async {
    final app = AppScope.of(context);
    setState(() {
      _running = task;
      _error = null;
    });
    try {
      final r = await AiAssistant(app.access).generate(
        app.session!.account,
        widget.classId,
        task,
        locale: aiLocaleFor(
          task,
          widget.roster,
          widget.studentId,
          app.languageCode,
        ),
        studentId: widget.studentId,
      );
      if (!mounted) return;
      setState(() => _results[task] = r);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _error = aiErrorText(context, e));
    } finally {
      if (mounted) setState(() => _running = null);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Divider(height: 24),
      Text(
        context.t(WebKeys.aiTitle),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      Text(
        context.t(WebKeys.aiHint),
        style: Theme.of(context).textTheme.bodySmall,
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final t in StudentAiPanel.tasks)
            OutlinedButton.icon(
              key: Key('ai-run-${t.name}'),
              icon: _running == t
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome_outlined),
              label: Text(context.t(SmsAiKeys.aiTask(t.name))),
              onPressed: _running == null ? () => _run(t) : null,
            ),
        ],
      ),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            _error!,
            key: const Key('ai-error'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      for (final t in StudentAiPanel.tasks)
        if (_results[t] case final r?) AiResultCard(r),
    ],
  );
}

/// Sınıf ekranındaki "Yapay zekâ" sekmesi: hub modeli durumu, ders notunun
/// veli için sade açıklaması ve çeviri.
class AiTab extends StatefulWidget {
  const AiTab({super.key, required this.classId});

  final String classId;

  @override
  State<AiTab> createState() => _AiTabState();
}

class _AiTabState extends State<AiTab> {
  AiStatus? _status;
  String? _statusError;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    unawaited(_loadStatus());
  }

  Future<void> _loadStatus() async {
    final app = AppScope.of(context);
    try {
      final s = await AiAssistant(app.access).status(app.session!.account);
      if (mounted) setState(() => _status = s);
    } on Object catch (e) {
      if (mounted) setState(() => _statusError = aiErrorText(context, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _status;
    final statusText =
        _statusError ??
        (s == null
            ? context.t(WebKeys.working)
            : !s.enabled
            ? context.t(WebKeys.aiStatusOff)
            : s.available
            ? context.t(WebKeys.aiStatusOn, {'model': s.model ?? ''})
            : context.t(WebKeys.aiStatusNotReady));
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              context.t(WebKeys.aiTitle),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(context.t(WebKeys.aiHint)),
            const SizedBox(height: 4),
            Text(statusText, key: const Key('ai-status')),
            _TextTask(classId: widget.classId, task: AiTask.lessonExplain),
            _TextTask(classId: widget.classId, task: AiTask.translate),
          ],
        ),
      ),
    );
  }
}

/// Metin alan görev formu: `lessonExplain` (dil = açıklamanın dili) ya da
/// `translate` (dil = hedef dil).
class _TextTask extends StatefulWidget {
  const _TextTask({required this.classId, required this.task});

  final String classId;
  final AiTask task;

  @override
  State<_TextTask> createState() => _TextTaskState();
}

class _TextTaskState extends State<_TextTask> {
  final _title = TextEditingController();
  final _text = TextEditingController();
  String? _language;
  AiResult? _result;
  String? _error;
  bool _running = false;

  bool get _lesson => widget.task == AiTask.lessonExplain;

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final app = AppScope.of(context);
    final text = _text.text.trim();
    final language = _language ?? app.languageCode;
    if (text.isEmpty) {
      setState(() => _error = context.t(WebKeys.aiTextRequired));
      return;
    }
    if (text.length > aiMaxTextInput) {
      setState(
        () =>
            _error = context.t(WebKeys.aiTextTooLong, {'max': aiMaxTextInput}),
      );
      return;
    }
    setState(() {
      _running = true;
      _error = null;
    });
    try {
      final r = await AiAssistant(app.access).generate(
        app.session!.account,
        widget.classId,
        widget.task,
        locale: _lesson ? language : app.languageCode,
        title: _lesson ? _title.text.trim() : null,
        text: text,
        targetLocale: _lesson ? null : language,
      );
      if (mounted) setState(() => _result = r);
    } on Object catch (e) {
      if (mounted) setState(() => _error = aiErrorText(context, e));
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final id = widget.task.name;
    return Card(
      margin: const EdgeInsets.only(top: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.t(SmsAiKeys.aiTask(id)),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (_lesson)
              TextField(
                key: const Key('ai-lesson-title'),
                controller: _title,
                maxLength: 200,
                decoration: InputDecoration(
                  labelText: context.t(WebKeys.aiLessonTitle),
                ),
              ),
            TextField(
              key: Key('ai-$id-text'),
              controller: _text,
              minLines: 3,
              maxLines: 8,
              maxLength: aiMaxTextInput,
              decoration: InputDecoration(labelText: context.t(WebKeys.aiText)),
            ),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  context.t(
                    _lesson ? WebKeys.aiLanguage : WebKeys.aiTargetLanguage,
                  ),
                ),
                DropdownButton<String>(
                  key: Key('ai-$id-language'),
                  value: _language ?? app.languageCode,
                  items: [
                    for (final l in supportedLocales)
                      DropdownMenuItem(
                        value: l.code,
                        child: Text(l.nativeName),
                      ),
                  ],
                  onChanged: (v) => setState(() => _language = v),
                ),
                FilledButton.icon(
                  key: Key('ai-$id-run'),
                  icon: _running
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.auto_awesome_outlined),
                  label: Text(context.t(WebKeys.aiRun)),
                  onPressed: _running ? null : _run,
                ),
              ],
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  key: Key('ai-$id-error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (_result case final r?) AiResultCard(r),
          ],
        ),
      ),
    );
  }
}
