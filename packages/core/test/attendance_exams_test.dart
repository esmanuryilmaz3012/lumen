import 'package:lumen_core/lumen_core.dart';
import 'package:test/test.dart';

Event absent(EventWriter w, String studentId, String day) =>
    w.create(EventTypes.attendance, {
      'studentId': studentId,
      'date': day,
      'status': 'absent',
    });

void main() {
  final term = Term.fromDays('2026-09-08', '2027-01-22');

  group('devamsızlık özeti', () {
    test('kalan hak ve dönem dışı kayıtlar', () {
      final w = EventWriter(deviceId: 'd', now: () => 1);
      final log = EventLog([
        absent(w, 's1', '2026-09-01'), // dönemden önce: sayılmaz
        absent(w, 's1', '2026-10-01'),
        absent(w, 's1', '2026-10-02'),
        absent(w, 's1', '2026-12-25'), // asOf'tan sonra: sayılmaz
      ]);
      final s = AttendanceView.fromLog(
        log,
      ).summary('s1', term: term, asOf: parseDay('2026-12-19'));
      expect(s.absenceDays, 2);
      expect(s.remainingAllowance, 28);
    });

    test('son iki hafta ve önceki iki hafta pencereleri', () {
      final w = EventWriter(deviceId: 'd', now: () => 1);
      final asOf = parseDay('2026-12-19');
      final log = EventLog([
        absent(w, 's1', '2026-12-19'), // son 14 gün (bugün dahil)
        absent(w, 's1', '2026-12-06'), // son 14 günün ilk günü
        absent(w, 's1', '2026-12-05'), // önceki 14 günün son günü
        absent(w, 's1', '2026-11-22'), // önceki 14 günün ilk günü
        absent(w, 's1', '2026-11-21'), // hiçbir pencerede değil
      ]);
      final s =
          AttendanceView.fromLog(log).summary('s1', term: term, asOf: asOf);
      expect(s.last2Weeks, 2);
      expect(s.prev2Weeks, 2);
      expect(s.absenceDays, 5);
    });

    test('hak aşılırsa kalan 0 olur', () {
      final w = EventWriter(deviceId: 'd', now: () => 1);
      final log = EventLog([
        for (var i = 0; i < 35; i++)
          absent(w, 's1',
              formatDay(parseDay('2026-10-01').add(Duration(days: i)))),
      ]);
      final s = AttendanceView.fromLog(
        log,
      ).summary('s1', term: term, asOf: parseDay('2026-12-19'));
      expect(s.absenceDays, 35);
      expect(s.remainingAllowance, 0);
    });
  });

  group('sınav görünümü', () {
    test('kronolojik sıra ve maxScore ile yüzde', () {
      final w = EventWriter(deviceId: 'd', now: () => 1);
      final log = EventLog([
        w.create(EventTypes.examResult, {
          'studentId': 's1',
          'examId': 'b',
          'date': '2026-11-10',
          'score': 30,
          'maxScore': 40,
        }),
        w.create(EventTypes.examResult, {
          'studentId': 's1',
          'examId': 'a',
          'date': '2026-10-10',
          'score': 90,
        }),
      ]);
      expect(ExamView.fromLog(log).scoresFor('s1'), [90, 75]);
    });

    test('not düzeltmesi: aynı sınav için son olay kazanır', () {
      final w = EventWriter(deviceId: 'd', now: () => 1);
      final log = EventLog([
        w.create(EventTypes.examResult, {
          'studentId': 's1',
          'examId': 'a',
          'date': '2026-10-10',
          'score': 40,
        }),
        w.create(EventTypes.examResult, {
          'studentId': 's1',
          'examId': 'a',
          'date': '2026-10-10',
          'score': 60,
        }),
      ]);
      expect(ExamView.fromLog(log).scoresFor('s1'), [60]);
    });
  });

  test('tarih yardımcıları', () {
    expect(formatDay(parseDay('2026-02-03')), '2026-02-03');
    expect(() => parseDay('2026/02/03'), throwsFormatException);
    expect(
        () => Term.fromDays('2027-01-01', '2026-01-01'), throwsArgumentError);
  });

  test('kanonik JSON anahtar sırasından ve 80.0/80 farkından bağımsız', () {
    expect(
      canonicalJson({'b': 1, 'a': 80.0}),
      canonicalJson({'a': 80, 'b': 1}),
    );
  });
}
