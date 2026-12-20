/// Öğrenci ve veli ekranlarının özeti (Adım 10, §5.3, §5.4, ADR-019).
///
/// Cihazdaki KVKK kesitinden (ADR-010) hesaplanır; internet ve hub gerekmez.
/// Hesaplar öğretmen ekranıyla aynı kodu kullanır (`riskInputsFromLog`,
/// `AttendanceView`, `ExamView`), bu yüzden ışık her cihazda aynıdır (§16).
library;

import 'package:meta/meta.dart';

import '../attendance/attendance.dart';
import '../events/event_log.dart';
import '../exams/exams.dart';
import '../risk/risk_config.dart';
import '../risk/student_risk_status.dart';
import '../util/dates.dart';

/// Bir sınav sonucu: ham puan ve yüzde.
@immutable
class MemberExamResult {
  const MemberExamResult({
    required this.examId,
    required this.title,
    required this.date,
    required this.score,
    required this.maxScore,
    required this.percent,
  });

  final String examId;
  final String? title;
  final String date;
  final double score;
  final double maxScore;
  final double percent;
}

/// Bir öğrencinin öğrenci/veli ekranındaki özeti.
@immutable
class MemberStudentView {
  const MemberStudentView({
    required this.studentId,
    required this.term,
    required this.status,
    required this.attendance,
    required this.absenceDates,
    required this.exams,
    required this.termScores,
  });

  /// [log] öğrencinin kesitidir; [asOf] bugünün UTC gece yarısı.
  factory MemberStudentView.build(
    EventLog log,
    String studentId, {
    required DateTime asOf,
    RiskConfig config = const RiskConfig(),
  }) {
    final term = termFor(asOf);
    final attendanceView = AttendanceView.fromLog(log);
    final examView = ExamView.fromLog(log);
    final absences = [
      for (final (day, s) in attendanceView.recordsOf(studentId))
        if (s == AttendanceStatus.absent && term.contains(parseDay(day))) day,
    ];
    final exams = <MemberExamResult>[
      for (final x in examView.exams())
        if (examView.scoresOf(x.examId)[studentId] case final score?)
          MemberExamResult(
            examId: x.examId,
            title: x.title,
            date: x.date,
            score: score,
            maxScore: x.maxScore,
            percent: x.maxScore <= 0 ? 0 : score / x.maxScore * 100,
          ),
    ];
    return MemberStudentView(
      studentId: studentId,
      term: term,
      status: evaluateStudent(
        studentId,
        riskInputsFromLog(log, studentId,
            term: term, asOf: asOf, config: config),
        config: config,
      ),
      attendance: attendanceView.summary(
        studentId,
        term: term,
        asOf: asOf,
        config: config,
      ),
      absenceDates: absences,
      exams: exams,
      termScores: examView.scoresFor(studentId, term: term, asOf: asOf),
    );
  }

  final String studentId;
  final Term term;
  final StudentRiskStatus status;
  final AttendanceSummary attendance;

  /// Dönem içindeki devamsız günler, en yeni önce.
  final List<String> absenceDates;

  /// Tüm sınav sonuçları, en yeni önce.
  final List<MemberExamResult> exams;

  /// Dönem içi sınav yüzdeleri, kronolojik (açıklama şablonu için).
  final List<double> termScores;
}
