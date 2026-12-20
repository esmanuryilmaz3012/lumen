import 'package:meta/meta.dart';

import '../attendance/attendance.dart';
import '../events/event_log.dart';
import '../exams/exams.dart';
import '../i18n/keys.dart';
import '../i18n/locales.dart';
import '../meetings/meetings.dart';
import '../util/dates.dart';
import 'risk_config.dart';
import 'risk_engine.dart';
import 'risk_models.dart';

/// Öğrenci Risk Durumu (ADR-008): her öğrenci için gösterime hazır trafik ışığı.
///
/// - Öğretmen profili: [absenceLight], [examLight], [meetingLight], [overall], [scoreText].
/// - Öğrenci ve veli ekranı: [overall] ve [primaryReasonKey].
/// - SMS: [overall] metin olarak.
///
/// Tüm ekranlar bu nesneyi kullandığı için ışık her yerde aynı renk ve metindir (§5.1).
@immutable
class StudentRiskStatus {
  const StudentRiskStatus({
    required this.studentId,
    required this.inputs,
    required this.result,
  });

  final String studentId;
  final RiskInputs inputs;
  final RiskResult result;

  /// Ekran başlığı anahtarı: "Öğrenci Risk Durumu".
  static const titleKey = I18nKeys.riskStatusTitle;

  Light get overall => result.overall;
  Light get absenceLight => result.absence.light;

  /// Sınav yoksa `null` ("Sınav yok" gösterilir).
  Light? get examLight => result.exam.hasData ? result.exam.light : null;
  Light get meetingLight => result.meeting.light;

  /// Örn. tr "1,33", en "1.33".
  String scoreText(String localeCode) => formatScore(
        result.scoreNumerator,
        result.scoreDenominator,
        localeCode,
      );

  /// Açıklama anahtarları, en önemli olan önce. Hepsi yeşilse yalnızca `all_good`.
  List<String> get reasonKeys {
    // score: parametre puanı (yüksek önce); rank: aynı puanda parametre sırası,
    // ana açıklama trend açıklamasından önce.
    final items = <({int score, int rank, String key})>[];
    void add(ParamScore p, String high, String elevated, String? trend) {
      if (!p.hasData || p.score == 0) return;
      final rank = p.parameter.index * 2;
      items.add(
          (score: p.score, rank: rank, key: p.score == 2 ? high : elevated));
      if (p.trendApplied && trend != null) {
        items.add((score: p.score, rank: rank + 1, key: trend));
      }
    }

    add(
      result.absence,
      I18nKeys.reasonAbsenceHigh,
      I18nKeys.reasonAbsenceElevated,
      I18nKeys.reasonAbsenceRising,
    );
    add(
      result.exam,
      I18nKeys.reasonExamLow,
      I18nKeys.reasonExamBelowTarget,
      I18nKeys.reasonExamDropping,
    );
    add(
      result.meeting,
      I18nKeys.reasonMeetingsLow,
      I18nKeys.reasonMeetingsBelowTarget,
      null,
    );
    items.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      return byScore != 0 ? byScore : a.rank.compareTo(b.rank);
    });

    final keys = [for (final i in items) i.key];
    if (keys.isEmpty) keys.add(I18nKeys.reasonAllGood);
    if (!result.exam.hasData) keys.add(I18nKeys.reasonNoExams);
    return keys;
  }

  /// Öğrenci ve veli ekranındaki kısa açıklama (ör. "Devamsızlık yüksek").
  String get primaryReasonKey => reasonKeys.first;
}

/// Hazır girdilerden Öğrenci Risk Durumu.
StudentRiskStatus evaluateStudent(
  String studentId,
  RiskInputs inputs, {
  RiskConfig config = const RiskConfig(),
}) =>
    StudentRiskStatus(
      studentId: studentId,
      inputs: inputs,
      result: computeRisk(inputs, config: config),
    );

/// Olay günlüğünden risk girdilerini çıkarır. Yalnızca üç parametre okunur.
RiskInputs riskInputsFromLog(
  EventLog log,
  String studentId, {
  required Term term,
  required DateTime asOf,
  RiskConfig config = const RiskConfig(),
}) {
  final attendance = AttendanceView.fromLog(
    log,
  ).summary(studentId, term: term, asOf: asOf, config: config);
  return RiskInputs(
    absenceDays: attendance.absenceDays,
    absenceLast2Weeks: attendance.last2Weeks,
    absencePrev2Weeks: attendance.prev2Weeks,
    examScores: ExamView.fromLog(
      log,
    ).scoresFor(studentId, term: term, asOf: asOf),
    meetingCount: meetingCount(log, studentId, term: term, asOf: asOf),
  );
}

/// Sınıfın tüm öğrencileri için durum; en yüksek riskli öğrenci önce.
List<StudentRiskStatus> evaluateClass(
  EventLog log,
  Iterable<String> studentIds, {
  required Term term,
  required DateTime asOf,
  RiskConfig config = const RiskConfig(),
}) {
  final statuses = [
    for (final id in studentIds)
      evaluateStudent(
        id,
        riskInputsFromLog(log, id, term: term, asOf: asOf, config: config),
        config: config,
      ),
  ];
  return sortByRisk(statuses);
}

/// En yüksek riskli öğrenci önce; eşitlikte öğrenci kimliği sırası. Öğretmen,
/// veli ve müdür listeleri aynı sırayı kullanır (ADR-018, ADR-022).
List<StudentRiskStatus> sortByRisk(List<StudentRiskStatus> statuses) => statuses
  ..sort((a, b) {
    final byScore = (b.result.score).compareTo(a.result.score);
    return byScore != 0 ? byScore : a.studentId.compareTo(b.studentId);
  });
