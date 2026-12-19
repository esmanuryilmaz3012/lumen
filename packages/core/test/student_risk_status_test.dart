import 'package:lumen_core/lumen_core.dart';
import 'package:test/test.dart';

void main() {
  group('Öğrenci Risk Durumu', () {
    test('öğretmen profili: üç ayrı ışık, genel ışık ve skor', () {
      final status = evaluateStudent(
        's1',
        const RiskInputs(absenceDays: 21, examScores: [49], meetingCount: 10),
      );
      expect(status.absenceLight, Light.red);
      expect(status.examLight, Light.red);
      expect(status.meetingLight, Light.green);
      expect(status.overall, Light.yellow);
      expect(status.scoreText('tr'), '1,33');
      expect(status.scoreText('en'), '1.33');
      expect(StudentRiskStatus.titleKey, 'risk.status.title');
      expect(
          translate(StudentRiskStatus.titleKey, 'tr'), 'Öğrenci Risk Durumu');
    });

    test('öğrenci/veli ekranı: kısa açıklama en kötü parametreden', () {
      final status = evaluateStudent(
        's1',
        const RiskInputs(absenceDays: 25, examScores: [60], meetingCount: 10),
      );
      expect(status.primaryReasonKey, I18nKeys.reasonAbsenceHigh);
      expect(translate(status.primaryReasonKey, 'tr'), 'Devamsızlık yüksek');
      expect(status.reasonKeys, [
        I18nKeys.reasonAbsenceHigh,
        I18nKeys.reasonExamBelowTarget,
      ]);
    });

    test('trend açıklaması ana açıklamanın ardından gelir', () {
      final status = evaluateStudent(
        's1',
        const RiskInputs(
          absenceDays: 12,
          absenceLast2Weeks: 4,
          absencePrev2Weeks: 1,
          examScores: [80],
          meetingCount: 10,
        ),
      );
      expect(status.reasonKeys, [
        I18nKeys.reasonAbsenceHigh,
        I18nKeys.reasonAbsenceRising,
      ]);
    });

    test('hepsi yeşilse "her şey yolunda"', () {
      final status = evaluateStudent(
        's1',
        const RiskInputs(absenceDays: 0, examScores: [90], meetingCount: 12),
      );
      expect(status.overall, Light.green);
      expect(status.reasonKeys, [I18nKeys.reasonAllGood]);
    });

    test('sınav yoksa sınav ışığı null ve "sınav yok" açıklaması', () {
      final status = evaluateStudent(
        's1',
        const RiskInputs(absenceDays: 0, meetingCount: 12),
      );
      expect(status.examLight, isNull);
      expect(status.reasonKeys, [
        I18nKeys.reasonAllGood,
        I18nKeys.reasonNoExams,
      ]);
    });
  });

  group('olay günlüğünden durum', () {
    final term = Term.fromDays('2026-09-08', '2027-01-22');
    final asOf = parseDay('2026-12-19');

    EventLog buildLog() {
      final w = EventWriter(deviceId: 'ogretmen-1', now: () => 1000);
      final events = <Event>[
        // s1: 21 gün devamsız → kırmızı
        for (var i = 0; i < 21; i++)
          w.create(EventTypes.attendance, {
            'studentId': 's1',
            'date': formatDay(parseDay('2026-10-01').add(Duration(days: i))),
            'status': 'absent',
          }),
        w.create(EventTypes.examResult, {
          'studentId': 's1',
          'examId': 'mat-1',
          'date': '2026-11-01',
          'score': 45,
        }),
        // s2: sorunsuz
        w.create(EventTypes.examResult, {
          'studentId': 's2',
          'examId': 'mat-1',
          'date': '2026-11-01',
          'score': 40,
          'maxScore': 50,
        }),
        for (var i = 0; i < 10; i++)
          w.create(EventTypes.meeting, {
            'studentId': 's2',
            'date': formatDay(parseDay('2026-10-01').add(Duration(days: i))),
            'note': 'görüşme',
          }),
      ];
      return EventLog(events);
    }

    test('girdiler yalnızca üç parametreden çıkarılır', () {
      final inputs =
          riskInputsFromLog(buildLog(), 's1', term: term, asOf: asOf);
      expect(inputs.absenceDays, 21);
      expect(inputs.examScores, [45]);
      expect(inputs.meetingCount, 0);
    });

    test('sınıf listesi en riskli öğrenci önce sıralanır', () {
      final statuses = evaluateClass(
        buildLog(),
        ['s2', 's1'],
        term: term,
        asOf: asOf,
      );
      expect([for (final s in statuses) s.studentId], ['s1', 's2']);
      expect(statuses.first.overall, Light.red);
      expect(statuses.last.overall, Light.green); // 40/50 = %80
    });
  });
}
