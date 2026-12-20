/// Sınıf tablosu verisi: öğrenciler ve Öğrenci Risk Durumu.
///
/// Hesap yalnızca core risk motoruyla yapılır (`evaluateClass`); aynı olay
/// seti mobil ve web'de aynı sonucu verir (§16). Girdiler yalnızca üç
/// parametredir: devamsızlık, sınav ortalaması, veli görüşmesi (§7).
library;

import 'package:lumen_core/lumen_core.dart';

import 'storage/local_data.dart';

class StudentRow {
  const StudentRow(this.member, this.status);
  final RosterMember member;
  final StudentRiskStatus status;

  /// Sınav ortalaması; sınav yoksa `null`.
  double? get examAverage {
    final s = status.inputs.examScores;
    if (s.isEmpty) return null;
    return s.reduce((a, b) => a + b) / s.length;
  }
}

/// Roster'daki öğrenciler (ada göre).
List<RosterMember> studentsOf(Roster roster) =>
    roster.withRole(MemberRole.student).toList()
      ..sort((a, b) => a.displayName.compareTo(b.displayName));

/// En yüksek riskli öğrenci önce (core sıralaması).
List<StudentRow> classRiskRows(
  Roster roster,
  EventLog log, {
  required DateTime asOf,
}) {
  final day = DateTime.utc(asOf.year, asOf.month, asOf.day);
  final students = {for (final m in studentsOf(roster)) m.id: m};
  final statuses = evaluateClass(
    log,
    students.keys,
    term: termFor(day),
    asOf: day,
  );
  return [for (final s in statuses) StudentRow(students[s.studentId]!, s)];
}

/// Sınıflar tablosu için ışık sayıları.
class ClassSummary {
  const ClassSummary(
    this.data,
    this.students,
    this.red,
    this.yellow,
    this.green,
  );
  final ClassData data;
  final int students;
  final int red;
  final int yellow;
  final int green;
}

ClassSummary summarize(ClassData c, Roster roster, {required DateTime asOf}) {
  final rows = classRiskRows(roster, c.log, asOf: asOf);
  int count(Light l) => rows.where((r) => r.status.overall == l).length;
  return ClassSummary(
    c,
    rows.length,
    count(Light.red),
    count(Light.yellow),
    count(Light.green),
  );
}
