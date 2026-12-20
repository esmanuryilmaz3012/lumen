/// Öğrenci ve veli ekranı özeti ve Katman 1 açıklamalar (Adım 10, ADR-019).
library;

import 'package:lumen_core/lumen_core.dart';
import 'package:test/test.dart';

Event absent(EventWriter w, String studentId, String day) =>
    w.create(EventTypes.attendance, {
      'studentId': studentId,
      'date': day,
      'status': 'absent',
    });

Event exam(
  EventWriter w,
  String studentId,
  String examId,
  String day,
  num score, {
  num maxScore = 100,
  String? title,
}) =>
    w.create(EventTypes.examResult, {
      'studentId': studentId,
      'examId': examId,
      'date': day,
      'score': score,
      'maxScore': maxScore,
      if (title != null) 'title': title,
    });

List<Event> absences(EventWriter w, String s, String from, int n) => [
      for (var i = 0; i < n; i++)
        absent(w, s, formatDay(parseDay(from).add(Duration(days: i)))),
    ];

void main() {
  final asOf = parseDay('2026-12-20');

  group('MemberStudentView', () {
    test('kesitten ışık, kalan hak, devamsız günler ve sınavlar', () {
      final w = EventWriter(deviceId: 'd', now: () => 1);
      final log = EventLog([
        absent(w, 's1', '2026-08-30'), // önceki dönem: sayılmaz
        absent(w, 's1', '2026-10-01'),
        absent(w, 's1', '2026-12-18'),
        exam(w, 's1', 'x1', '2026-10-10', 80, title: 'Matematik 1'),
        exam(w, 's1', 'x2', '2026-12-01', 30, maxScore: 50),
        exam(w, 's2', 'x1', '2026-10-10', 40,
            title: 'Matematik 1'), // başka öğrenci
      ]);
      final v = MemberStudentView.build(log, 's1', asOf: asOf);

      expect(v.attendance.absenceDays, 2);
      expect(v.attendance.remainingAllowance, 28);
      expect(v.absenceDates, ['2026-12-18', '2026-10-01']);
      expect(v.exams.map((e) => e.examId), ['x2', 'x1']);
      expect(v.exams.first.percent, 60);
      expect(v.exams.first.maxScore, 50);
      expect(v.exams.last.title, 'Matematik 1');
      expect(v.termScores, [80, 60]);
      // Öğretmen ekranıyla aynı hesap (§16).
      final teacher = evaluateStudent(
        's1',
        riskInputsFromLog(log, 's1', term: termFor(asOf), asOf: asOf),
      );
      expect(v.status.overall, teacher.overall);
      expect(v.status.reasonKeys, teacher.reasonKeys);
    });

    test('sınır: 10 gün yeşil, 11 gün sarı (devamsızlık ışığı)', () {
      final w = EventWriter(deviceId: 'd', now: () => 1);
      final ten = MemberStudentView.build(
        EventLog(absences(w, 's1', '2026-10-01', 10)),
        's1',
        asOf: asOf,
      );
      final eleven = MemberStudentView.build(
        EventLog(absences(w, 's1', '2026-10-01', 11)),
        's1',
        asOf: asOf,
      );
      expect(ten.status.absenceLight, Light.green);
      expect(eleven.status.absenceLight, Light.yellow);
      expect(eleven.attendance.remainingAllowance, 19);
    });

    test('kalan hak sıfırın altına düşmez', () {
      final w = EventWriter(deviceId: 'd', now: () => 1);
      final v = MemberStudentView.build(
        EventLog(absences(w, 's1', '2026-10-01', 35)),
        's1',
        asOf: asOf,
      );
      expect(v.attendance.absenceDays, 35);
      expect(v.attendance.remainingAllowance, 0);
    });

    test('boş kesit: veri yok, hata yok', () {
      final v = MemberStudentView.build(EventLog(const []), 's1', asOf: asOf);
      expect(v.attendance.absenceDays, 0);
      expect(v.exams, isEmpty);
      expect(v.absenceDates, isEmpty);
    });
  });

  group('Katman 1 açıklamalar', () {
    const rising = AttendanceSummary(
      absenceDays: 12,
      allowanceDays: 30,
      last2Weeks: 3,
      prev2Weeks: 1,
    );

    test('devamsızlık analizi üç dilde parametreyle dolar', () {
      expect(
        absenceExplanation(rising, 'tr'),
        'Bu dönem 12 gün devamsızlık var; kalan hak 18 gün. '
        'Son iki haftada artış var.',
      );
      for (final l in ['ar', 'en']) {
        final t = absenceExplanation(rising, l);
        expect(t, contains('12'));
        expect(t, contains('18'));
        expect(t, isNot(contains('{')));
      }
    });

    test('devamsızlık eğilimi: azalma, aynı, hiç yok', () {
      const falling = AttendanceSummary(
        absenceDays: 4,
        allowanceDays: 30,
        last2Weeks: 0,
        prev2Weeks: 2,
      );
      const steady = AttendanceSummary(
        absenceDays: 4,
        allowanceDays: 30,
        last2Weeks: 1,
        prev2Weeks: 1,
      );
      const none = AttendanceSummary(
        absenceDays: 0,
        allowanceDays: 30,
        last2Weeks: 0,
        prev2Weeks: 0,
      );
      expect(absenceExplanation(falling, 'tr'), endsWith('azalma var.'));
      expect(absenceExplanation(steady, 'tr'), endsWith('aynı.'));
      expect(absenceExplanation(none, 'tr'), endsWith('kalan hak 30 gün.'));
    });

    test('sınav özeti: ortalama ve belirgin değişim', () {
      expect(examExplanation([], 'tr'), 'Bu dönem sınav sonucu yok.');
      expect(examExplanation([70], 'tr'), 'Bu dönem 1 sınavın ortalaması %70.');
      expect(
        examExplanation([80, 50, 56], 'tr'),
        'Bu dönem 3 sınavın ortalaması %62. Son sınav bir öncekine yakın.',
      );
      expect(examExplanation([80, 60], 'tr'), endsWith('20 puan düşüş var.'));
      expect(examExplanation([40, 60], 'tr'), endsWith('20 puan artış var.'));
      // Eşik dahil değil: 10 puan "yakın" sayılır.
      expect(examExplanation([70, 60], 'tr'), endsWith('öncekine yakın.'));
      for (final l in ['ar', 'en']) {
        expect(examExplanation([80, 60], l), contains('20'));
        expect(examExplanation([80, 60], l), isNot(contains('{')));
      }
    });

    test('açıklamalar sağlık, aile veya kesin neden içermez (§4, §10)', () {
      const banned = [
        'hasta',
        'sağlık',
        'aile',
        'boşan',
        'yoksul',
        'çünkü',
        'nedeni',
        'health',
        'family',
        'because',
        'sick',
      ];
      final texts = [
        for (final l in ['tr', 'en'])
          for (final s in [
            absenceExplanation(rising, l),
            examExplanation([80, 50], l),
            examExplanation([50, 80], l),
            examExplanation([60, 62], l),
            examExplanation([], l),
          ])
            s.toLowerCase(),
      ];
      for (final t in texts) {
        for (final b in banned) {
          expect(t, isNot(contains(b)), reason: t);
        }
      }
    });

    test('her yeni anahtar üç dilde var', () {
      for (final k in [
        I18nKeys.sourceTemplate,
        I18nKeys.sourceHubModel,
        I18nKeys.sourceDeviceModel,
        I18nKeys.sourceCloud,
        I18nKeys.memberDataAsOf,
        I18nKeys.guardianExamScore,
        I18nKeys.studentAllowanceLeft,
      ]) {
        for (final l in ['tr', 'ar', 'en']) {
          expect(translations[l]![k], isNotNull, reason: '$l $k');
        }
      }
    });
  });
}
