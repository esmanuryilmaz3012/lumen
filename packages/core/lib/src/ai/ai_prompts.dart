/// Katman 2a/2b istemleri, görev şemaları ve model çıktısının kabulü (§4,
/// ADR-005, ADR-043).
///
/// Akış: Katman 1 şablonu her zaman önce üretilir. Model istenirse istem
/// yalnızca kimliksizleştirilmiş olgulardan kurulur; dönen JSON şemaya ve
/// yasak içerik denetimine uyarsa kodlar yerel olarak gerçek adlara çevrilir
/// ve şablon verisiyle birleştirilir. Her adımda başarısızlık `null` döner;
/// çağıran şablonu kullanır. Sayılar (ortalama, gün) her zaman şablondan
/// gelir: model yalnızca metin ve sabit listeden kod seçer.
library;

import 'dart:convert';

import '../i18n/keys_sms_ai.dart';
import '../i18n/locales.dart';
import 'ai_deidentify.dart';
import 'ai_models.dart';
import 'ai_schema.dart';
import 'ai_templates.dart';

/// Modele gidecek istek. [user] kimliksizleştirilmiştir.
class AiPrompt {
  const AiPrompt({
    required this.task,
    required this.system,
    required this.user,
    required this.schema,
    this.allowedSource = '',
  });

  final AiTask task;
  final String system;
  final String user;

  /// Ollama `format` alanına verilen JSON şeması.
  final Map<String, Object?> schema;

  /// Öğretmenin kendi metni (ders notu, çeviri kaynağı). Burada geçen bir
  /// terim yasak içerik sayılmaz; model yalnızca yeni bir terim ekleyemez.
  final String allowedSource;
}

/// Model metinlerinin en fazla uzunluğu (karakter).
const aiMaxTextInput = 4000;

const _rules = '''
Rules:
- You assist a school teacher. Your output is only a suggestion; the teacher reviews it before anyone else sees it.
- Never mention, guess or imply anything about health, illness, disability, psychology, family situation, divorce, violence or death.
- Do not make definite judgements about the student. Use gentle, supportive, plain language.
- People appear only as codes such as [STUDENT-1]. Keep those codes exactly as written; never invent names or new codes.
- Use only the facts given. Do not invent numbers.
- Reply with JSON matching the given schema only.''';

String _languageName(String locale) => switch (localeFor(locale).code) {
      'ar' => 'Arabic',
      'en' => 'English',
      _ => 'Turkish',
    };

Map<String, Object?> _object(Map<String, Object?> props) => {
      'type': 'object',
      'properties': props,
      'required': props.keys.toList(),
      'additionalProperties': false,
    };

Map<String, Object?> _text(int max) =>
    {'type': 'string', 'minLength': 1, 'maxLength': max};

Map<String, Object?> _codes(List<String> codes, int maxItems) => {
      'type': 'array',
      'items': {'type': 'string', 'enum': codes},
      'maxItems': maxItems,
    };

/// Görev başına model çıktısı şeması.
Map<String, Object?> aiSchemaFor(AiTask task) => switch (task) {
      AiTask.examAnalysis => _object({
          'suggestions': _codes(examSuggestionCodes, 3),
          'teacherSummary': _text(600),
          'guardianSummary': _text(600),
        }),
      AiTask.absenceChecklist => _object({
          'possibleReasons': _codes(absenceReasonCodes, 4),
          'explanation': _text(400),
        }),
      AiTask.guardianDraft => _object({'text': _text(800)}),
      AiTask.lessonExplain => _object({'text': _text(2000)}),
      AiTask.translate => _object({'text': _text(aiMaxTextInput * 2)}),
    };

String _json(Object? v) => const JsonEncoder.withIndent(' ').convert(v);

AiPrompt examAnalysisPrompt(
  ExamFacts f, {
  required String studentCode,
  required String locale,
  required Pseudonymizer pseudonymizer,
}) =>
    AiPrompt(
      task: AiTask.examAnalysis,
      system: 'Analyse a student\'s exam results for the teacher.\n$_rules',
      user: '''
Write in ${_languageName(locale)}.
"teacherSummary": 2-3 sentences for the teacher about strengths and weaknesses.
"guardianSummary": 1-2 plain, encouraging sentences for the parent.
"suggestions": up to 3 codes from the allowed list.
Facts:
${_json({
            'student': studentCode,
            'exams': [
              for (final r in f.results)
                {
                  'title': pseudonymizer.apply(r.title),
                  'date': r.date,
                  'percent': r.percent.round(),
                },
            ],
            'average': f.average?.round(),
            'trend': f.trend.name,
          })}''',
      schema: aiSchemaFor(AiTask.examAnalysis),
    );

AiPrompt absenceChecklistPrompt(
  AbsenceFacts f, {
  required String studentCode,
  required String locale,
}) =>
    AiPrompt(
      task: AiTask.absenceChecklist,
      system:
          'Suggest possible reasons for a student\'s absences so the teacher '
          'can check them. Only choose from the allowed reason codes.\n$_rules',
      user: '''
Write in ${_languageName(locale)}.
"possibleReasons": up to 4 codes from the allowed list, most likely first.
"explanation": 1-2 sentences linking the observed pattern to the suggestions, as possibilities only.
Facts:
${_json({
            'student': studentCode,
            'absenceDaysThisTerm': f.absenceDays,
            'last2Weeks': f.last2Weeks,
            'previous2Weeks': f.prev2Weeks,
            'absencesByWeekday': f.weekdayCounts,
            'patterns': f.patterns,
          })}''',
      schema: aiSchemaFor(AiTask.absenceChecklist),
    );

AiPrompt guardianDraftPrompt(
  GuardianFacts f, {
  required String studentCode,
  required String locale,
}) =>
    AiPrompt(
      task: AiTask.guardianDraft,
      system: 'Draft a short, respectful message from the teacher to a parent.'
          '\n$_rules',
      user: '''
Write in ${_languageName(locale)}. Refer to the student as $studentCode.
"text": at most 5 sentences: the facts, the overall status, and an invitation to talk.
Facts:
${_json({
            'student': studentCode,
            'absenceDaysThisTerm': f.absenceDays,
            'examAverage': f.examAverage?.round(),
            'parentMeetingsThisTerm': f.meetingCount,
            'overallStatus': '${lightWord(f.overall, 'en')} '
                '(${levelWord(f.overall, 'en')})',
          })}''',
      schema: aiSchemaFor(AiTask.guardianDraft),
    );

AiPrompt lessonExplainPrompt({
  required String title,
  required String text,
  required String locale,
  required Pseudonymizer pseudonymizer,
}) {
  final source = pseudonymizer.apply('$title\n$text');
  return AiPrompt(
    task: AiTask.lessonExplain,
    system: 'Explain a teacher\'s lesson note to parents in plain language.'
        '\n$_rules',
    user: '''
Write in ${_languageName(locale)}.
"text": a short plain-language explanation for parents of what was taught and how they can help at home.
Lesson note:
$source''',
    schema: aiSchemaFor(AiTask.lessonExplain),
    allowedSource: source,
  );
}

AiPrompt translatePrompt({
  required String text,
  required String targetLocale,
  required Pseudonymizer pseudonymizer,
}) {
  final source = pseudonymizer.apply(text);
  return AiPrompt(
    task: AiTask.translate,
    system: 'Translate the text faithfully. Do not add or remove information.'
        '\n$_rules',
    user: '''
Translate into ${_languageName(targetLocale)}.
"text": the translation only.
Text:
$source''',
    schema: aiSchemaFor(AiTask.translate),
    allowedSource: source,
  );
}

/// Model çıktısını kabul eder: JSON çözümü, şema, yasak içerik, kodların geri
/// çevrilmesi ve şablon verisiyle birleştirme. Herhangi biri başarısızsa `null`.
AiResult? acceptModelOutput({
  required AiResult template,
  required AiPrompt prompt,
  required String rawOutput,
  required Pseudonymizer pseudonymizer,
}) {
  final Object? decoded;
  try {
    decoded = jsonDecode(rawOutput);
  } on FormatException {
    return null;
  }
  if (validateJson(decoded, prompt.schema) != null) return null;
  final out = Map<String, Object?>.from(decoded! as Map);
  if (forbiddenTermIn(allStrings(out), allowedSource: prompt.allowedSource) !=
      null) {
    return null;
  }
  final restored = pseudonymizer.restoreJson(out);
  if (restored == null) return null;
  final m = restored as Map<String, Object?>;
  final locale = template.locale;
  String t(String key) => translate(key, locale);
  final data = {...template.data};
  switch (template.task) {
    case AiTask.examAnalysis:
      // Not yoksa modelin söyleyecek bir şeyi yoktur.
      if (template.data['average'] == null) return null;
      final codes = [for (final c in m['suggestions']! as List) c as String];
      data
        ..['suggestions'] = codes
        ..['suggestionTexts'] = [
          for (final c in codes) t(SmsAiKeys.aiExamSuggest(c)),
        ]
        ..['teacherSummary'] = m['teacherSummary']
        ..['guardianSummary'] = m['guardianSummary'];
    case AiTask.absenceChecklist:
      if (template.data['absenceDays'] == 0) return null;
      final codes = [
        for (final c in m['possibleReasons']! as List) c as String,
      ];
      if (codes.isEmpty) return null;
      data
        ..['possibleReasons'] = codes
        ..['reasonTexts'] = absenceReasonTexts(codes, locale)
        ..['explanation'] = m['explanation'];
    case AiTask.guardianDraft:
      data['text'] = m['text'];
    case AiTask.lessonExplain:
      data
        ..['text'] = m['text']
        ..['simplified'] = true
        ..['note'] = t(SmsAiKeys.aiLessonSimplified);
    case AiTask.translate:
      data
        ..['text'] = m['text']
        ..['translated'] = true
        ..['label'] = t(SmsAiKeys.aiTranslated);
  }
  return template.withModel(data);
}
