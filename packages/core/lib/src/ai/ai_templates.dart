/// Katman 1: her yapay zeka görevinin model olmadan çalışan çıktısı (§4,
/// ADR-005, ADR-043). İnternet ve model gerektirmez; her zaman çalışır.
///
/// Her görev önce "olgular"ı (sayılar ve kodlar) olay günlüğünden çıkarır.
/// Şablon metni bu olgulardan kurulur; Katman 2a modeline de yalnızca bu
/// olgular (kimliksizleştirilmiş) gönderilir. Sayılar her zaman olgulardan
/// gelir; model sayı uyduramaz.
library;

import '../attendance/attendance.dart';
import '../events/event_log.dart';
import '../exams/exams.dart';
import '../i18n/keys_sms_ai.dart';
import '../i18n/locales.dart';
import '../meetings/meetings.dart' as meetings;
import '../risk/risk_config.dart';
import '../risk/risk_models.dart';
import '../risk/student_risk_status.dart';
import '../util/dates.dart';
import 'ai_models.dart';

/// Sayılı ifade ("3 sınav", "1 day", "3 أيام"); ekranda gösterildiği için
/// `translate()` ile (Arapçada FSI/PDI yalıtımlı) kurulur (ADR-045).
String countText(String base, int n, String locale) =>
    translate(countKey(base, n, locale), locale, params: {'n': n});

// ------------------------------------------------------------- sınav analizi

enum ExamTrend { up, down, flat, insufficient }

/// Öğretmene öneri kodları (sabit liste; model de yalnızca bunlardan seçer).
const examSuggestionCodes = [
  'review_weak_topics',
  'extra_practice',
  'check_understanding',
  'peer_study',
  'meet_guardian',
  'praise_progress',
];

class ExamFacts {
  ExamFacts._(this.results, this.average, this.trend);

  /// Dönem içinde ve [asOf]'a kadar, kronolojik sırada.
  factory ExamFacts.fromLog(
    EventLog log,
    String studentId, {
    required Term term,
    required DateTime asOf,
  }) {
    final results = [
      for (final (exam, percent) in ExamView.fromLog(log).resultsFor(studentId))
        if (term.contains(parseDay(exam.date)) &&
            !parseDay(exam.date).isAfter(asOf))
          (title: exam.title ?? exam.date, date: exam.date, percent: percent),
    ]..sort((a, b) => a.date.compareTo(b.date));
    if (results.isEmpty) {
      return ExamFacts._(results, null, ExamTrend.insufficient);
    }
    final avg =
        results.fold<double>(0, (s, r) => s + r.percent) / results.length;
    var trend = ExamTrend.insufficient;
    if (results.length >= 2) {
      final last = results.last.percent;
      final before = results.sublist(0, results.length - 1);
      final prevAvg =
          before.fold<double>(0, (s, r) => s + r.percent) / before.length;
      final diff = last - prevAvg;
      trend = diff >= 5
          ? ExamTrend.up
          : diff <= -5
              ? ExamTrend.down
              : ExamTrend.flat;
    }
    return ExamFacts._(results, avg, trend);
  }

  final List<({String title, String date, double percent})> results;
  final double? average;
  final ExamTrend trend;

  ({String title, String date, double percent})? get strongest =>
      results.isEmpty
          ? null
          : results.reduce((a, b) => b.percent > a.percent ? b : a);

  ({String title, String date, double percent})? get weakest =>
      results.length < 2
          ? null
          : results.reduce((a, b) => b.percent < a.percent ? b : a);

  List<String> get suggestions {
    final avg = average;
    if (avg == null) return const [];
    final out = <String>[
      if (avg < 50) ...[
        'check_understanding',
        'extra_practice',
        'meet_guardian'
      ],
      if (trend == ExamTrend.down) ...['review_weak_topics', 'meet_guardian'],
      if (trend == ExamTrend.up || (trend == ExamTrend.flat && avg >= 70))
        'praise_progress',
      if (avg >= 50 && trend != ExamTrend.up) ...[
        'review_weak_topics',
        'peer_study',
      ],
    ];
    return out.toSet().take(3).toList();
  }
}

String _pct(double v) => v.round().toString();

String _examLine(({String title, String date, double percent}) r) =>
    '${r.title} (%${_pct(r.percent)})';

AiResult examAnalysisTemplate(ExamFacts f, {required String locale}) {
  String t(String key, [Map<String, Object> p = const {}]) =>
      translate(key, locale, params: p);
  if (f.average == null) {
    return AiResult(
      task: AiTask.examAnalysis,
      source: AiSource.template,
      locale: locale,
      data: {
        'trend': ExamTrend.insufficient.name,
        'average': null,
        'examCount': 0,
        'strongest': null,
        'weakest': null,
        'suggestions': const <String>[],
        'suggestionTexts': const <String>[],
        'teacherSummary': t(SmsAiKeys.aiExamNone),
        'guardianSummary': t(SmsAiKeys.aiExamNone),
        'note': t(SmsAiKeys.aiTeacherCheck),
      },
    );
  }
  final trendText = t(SmsAiKeys.aiExamTrend(f.trend.name));
  final best = f.strongest!;
  final worst = f.weakest;
  final teacher = [
    t(SmsAiKeys.aiExamAverage, {
      'avg': _pct(f.average!),
      'exams': countText(SmsAiKeys.countExams, f.results.length, locale),
    }),
    trendText,
    t(SmsAiKeys.aiExamBest, {'exam': _examLine(best)}),
    if (worst != null) t(SmsAiKeys.aiExamWorst, {'exam': _examLine(worst)}),
  ].join(' ');
  return AiResult(
    task: AiTask.examAnalysis,
    source: AiSource.template,
    locale: locale,
    data: {
      'trend': f.trend.name,
      'average': double.parse(f.average!.toStringAsFixed(1)),
      'examCount': f.results.length,
      'strongest': {'title': best.title, 'percent': best.percent.round()},
      'weakest': worst == null
          ? null
          : {'title': worst.title, 'percent': worst.percent.round()},
      'suggestions': f.suggestions,
      'suggestionTexts': [
        for (final s in f.suggestions) t(SmsAiKeys.aiExamSuggest(s)),
      ],
      'teacherSummary': teacher,
      'guardianSummary':
          t(SmsAiKeys.aiExamGuardian(f.trend.name), {'avg': _pct(f.average!)}),
      'note': t(SmsAiKeys.aiTeacherCheck),
    },
  );
}

// -------------------------------------------- devamsızlık kontrol listesi

/// Gözlenen örüntü kodları.
const absencePatternCodes = [
  'rising',
  'monday_cluster',
  'friday_cluster',
  'consecutive_days',
  'near_limit',
];

/// Olası nedenler: **sabit liste**. Sağlık ve aile durumu bilinçli olarak
/// yoktur (§4, §10); model de yalnızca bu listeden seçebilir (şema enum'u).
const absenceReasonCodes = [
  'transport',
  'economic',
  'digital_access',
  'seasonal_work',
  'school_climate',
  'other',
];

class AbsenceFacts {
  AbsenceFacts._({
    required this.absenceDays,
    required this.last2Weeks,
    required this.prev2Weeks,
    required this.allowanceDays,
    required this.weekdayCounts,
    required this.patterns,
  });

  factory AbsenceFacts.fromLog(
    EventLog log,
    String studentId, {
    required Term term,
    required DateTime asOf,
    RiskConfig config = const RiskConfig(),
  }) {
    final view = AttendanceView.fromLog(log);
    final s = view.summary(studentId, term: term, asOf: asOf, config: config);
    final end = asOf.isAfter(term.end) ? term.end : asOf;
    final days = [
      for (final (day, status) in view.recordsOf(studentId))
        if (status == AttendanceStatus.absent &&
            dayInRange(parseDay(day), term.start, end))
          parseDay(day),
    ]..sort();
    final weekday = <int, int>{};
    for (final d in days) {
      weekday[d.weekday] = (weekday[d.weekday] ?? 0) + 1;
    }
    bool cluster(int wd) =>
        days.length >= 3 && (weekday[wd] ?? 0) * 2 >= days.length;
    var run = days.isEmpty ? 0 : 1;
    var longest = run;
    for (var i = 1; i < days.length; i++) {
      run = _nextSchoolDay(days[i - 1]) == days[i] ? run + 1 : 1;
      if (run > longest) longest = run;
    }
    final patterns = <String>[
      if (s.last2Weeks > s.prev2Weeks && s.last2Weeks >= 2) 'rising',
      if (cluster(DateTime.monday)) 'monday_cluster',
      if (cluster(DateTime.friday)) 'friday_cluster',
      if (longest >= 3) 'consecutive_days',
      if (s.absenceDays > 0 && s.remainingAllowance * 4 <= s.allowanceDays)
        'near_limit',
    ];
    return AbsenceFacts._(
      absenceDays: s.absenceDays,
      last2Weeks: s.last2Weeks,
      prev2Weeks: s.prev2Weeks,
      allowanceDays: s.allowanceDays,
      weekdayCounts: {
        for (final e in weekday.entries) _weekdayCodes[e.key - 1]: e.value,
      },
      patterns: patterns,
    );
  }

  final int absenceDays;
  final int last2Weeks;
  final int prev2Weeks;
  final int allowanceDays;

  /// Haftanın günü kodu (mon…sun) → devamsız gün sayısı.
  final Map<String, int> weekdayCounts;
  final List<String> patterns;

  /// Örüntülerden olası nedenler (kural tabanlı, yalnızca öneri).
  List<String> get reasons {
    if (absenceDays == 0) return const [];
    final out = <String>{
      for (final p in patterns)
        ...switch (p) {
          'rising' => ['school_climate', 'economic'],
          'monday_cluster' || 'friday_cluster' => [
              'transport',
              'seasonal_work'
            ],
          'consecutive_days' => ['economic', 'seasonal_work'],
          _ => const <String>[],
        },
      // §4 örneği: ulaşım, ekonomik, dijital erişim.
      'transport', 'economic', 'digital_access',
      'other',
    };
    return [
      for (final c in absenceReasonCodes)
        if (out.contains(c)) c,
    ];
  }
}

const _weekdayCodes = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];

DateTime _nextSchoolDay(DateTime d) {
  var n = d.add(const Duration(days: 1));
  while (n.weekday == DateTime.saturday || n.weekday == DateTime.sunday) {
    n = n.add(const Duration(days: 1));
  }
  return n;
}

/// Neden kodlarından [locale] dilinde kontrol listesi maddeleri.
List<String> absenceReasonTexts(List<String> codes, String locale) => [
      for (final c in codes) translate(SmsAiKeys.aiAbsenceReason(c), locale),
    ];

AiResult absenceChecklistTemplate(AbsenceFacts f, {required String locale}) {
  String t(String key, [Map<String, Object> p = const {}]) =>
      translate(key, locale, params: p);
  final reasons = f.reasons;
  return AiResult(
    task: AiTask.absenceChecklist,
    source: AiSource.template,
    locale: locale,
    data: {
      'absenceDays': f.absenceDays,
      'last2Weeks': f.last2Weeks,
      'prev2Weeks': f.prev2Weeks,
      'patterns': f.patterns,
      'patternTexts': [
        for (final p in f.patterns) t(SmsAiKeys.aiAbsencePattern(p)),
      ],
      'possibleReasons': reasons,
      'reasonTexts': absenceReasonTexts(reasons, locale),
      'summary': f.absenceDays == 0
          ? t(SmsAiKeys.aiAbsenceNone)
          : t(SmsAiKeys.aiAbsenceSummary, {
              'absence': countText(SmsAiKeys.countDays, f.absenceDays, locale),
              'last': f.last2Weeks,
              'prev': f.prev2Weeks,
            }),
      'explanation': null,
      'note': t(SmsAiKeys.aiTeacherCheck),
    },
  );
}

// ------------------------------------------------ veli bilgilendirme taslağı

class GuardianFacts {
  GuardianFacts._(
      this.overall, this.absenceDays, this.examAverage, this.meetingCount);

  factory GuardianFacts.fromLog(
    EventLog log,
    String studentId, {
    required Term term,
    required DateTime asOf,
    RiskConfig config = const RiskConfig(),
  }) {
    final inputs = riskInputsFromLog(log, studentId,
        term: term, asOf: asOf, config: config);
    final status = evaluateStudent(studentId, inputs, config: config);
    final scores = inputs.examScores;
    return GuardianFacts._(
      status.overall,
      inputs.absenceDays,
      scores.isEmpty ? null : scores.reduce((a, b) => a + b) / scores.length,
      meetings.meetingCount(log, studentId, term: term, asOf: asOf),
    );
  }

  final Light overall;
  final int absenceDays;
  final double? examAverage;
  final int meetingCount;
}

AiResult guardianDraftTemplate(
  GuardianFacts f, {
  required String studentName,
  required String locale,
}) {
  final exam = f.examAverage == null
      ? translate(SmsAiKeys.aiGuardianExamNone, locale)
      : translate(SmsAiKeys.aiGuardianExamAvg, locale,
          params: {'avg': _pct(f.examAverage!)});
  return AiResult(
    task: AiTask.guardianDraft,
    source: AiSource.template,
    locale: locale,
    data: {
      'overall': f.overall.name,
      'text': translate(SmsAiKeys.aiGuardianDraft, locale, params: {
        'name': studentName,
        'absence': countText(SmsAiKeys.countDays, f.absenceDays, locale),
        'exam': exam,
        'light': lightWord(f.overall, locale),
        'level': levelWord(f.overall, locale),
      }),
      'note': translate(SmsAiKeys.aiTeacherCheck, locale),
    },
  );
}

// ------------------------------------------- ders notu ve çeviri

/// Katman 1 ders notunu sadeleştiremez: özgün metin, "sade açıklama yok" notuyla.
AiResult lessonExplainTemplate({
  required String title,
  required String text,
  required String locale,
}) =>
    AiResult(
      task: AiTask.lessonExplain,
      source: AiSource.template,
      locale: locale,
      data: {
        'title': title,
        'text': text,
        'simplified': false,
        'note': translate(SmsAiKeys.aiLessonNotSimplified, locale),
      },
    );

/// Katman 1 çeviri yapmaz: özgün metin "Çevrilmedi" etiketiyle döner (§8).
AiResult translateTemplate({
  required String text,
  required String targetLocale,
}) =>
    AiResult(
      task: AiTask.translate,
      source: AiSource.template,
      locale: targetLocale,
      data: {
        'text': text,
        'translated': false,
        'label': translate(SmsAiKeys.aiNotTranslated, targetLocale),
      },
    );
