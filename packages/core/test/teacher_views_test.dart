/// Öğretmen ekranlarının (Adım 6) kullandığı sorgular: dönem, günlük yoklama,
/// geçen hafta, sınav listesi, görüşme listesi (ADR-018).
library;

import 'package:lumen_core/lumen_core.dart';
import 'package:test/test.dart';

void main() {
  group('termFor (MEB takvimi varsayımı)', () {
    void expectTerm(String day, String start, String end) {
      final t = termFor(parseDay(day));
      expect(formatDay(t.start), start, reason: day);
      expect(formatDay(t.end), end, reason: day);
    }

    test('dönem sınırları', () {
      expectTerm('2026-09-01', '2026-09-01', '2027-01-31');
      expectTerm('2026-12-20', '2026-09-01', '2027-01-31');
      expectTerm('2027-01-31', '2026-09-01', '2027-01-31');
      expectTerm('2027-02-01', '2027-02-01', '2027-06-30');
      expectTerm('2027-06-30', '2027-02-01', '2027-06-30');
    });

    test('yaz tatili biten döneme sayılır', () {
      expectTerm('2027-07-15', '2027-02-01', '2027-06-30');
      expectTerm('2027-08-31', '2027-02-01', '2027-06-30');
    });
  });

  group('günlük yoklama', () {
    Event mark(EventWriter w, String sid, String day, String status) =>
        w.create(EventTypes.attendance, {
          'studentId': sid,
          'date': day,
          'status': status,
        });

    test('günün durumları, düzeltmede son kayıt', () {
      final w = EventWriter(deviceId: 'd', now: () => 1);
      final view = AttendanceView.fromLog(
        EventLog([
          mark(w, 's1', '2026-12-14', 'absent'),
          mark(w, 's2', '2026-12-14', 'present'),
          mark(w, 's1', '2026-12-14', 'present'), // düzeltme
          mark(w, 's1', '2026-12-21', 'absent'),
        ]),
      );
      expect(view.dayStatuses('2026-12-14'), {
        's1': AttendanceStatus.present,
        's2': AttendanceStatus.present,
      });
      expect(view.sameDayLastWeek('2026-12-21'), {
        's1': AttendanceStatus.present,
        's2': AttendanceStatus.present,
      });
      expect(view.dayStatuses('2026-12-15'), isEmpty);
      expect(view.recordsOf('s1').map((r) => r.$1), [
        '2026-12-21',
        '2026-12-14',
      ]);
    });
  });

  group('sınavlar', () {
    Event result(
      EventWriter w,
      String sid,
      String examId,
      num score, {
      String? title,
      String date = '2026-11-10',
      num max = 100,
    }) =>
        w.create(EventTypes.examResult, {
          'studentId': sid,
          'examId': examId,
          'date': date,
          'score': score,
          'maxScore': max,
          if (title != null) 'title': title,
        });

    test('liste en yeni önce; düzeltilen not tek sayılır', () {
      final w = EventWriter(deviceId: 'd', now: () => 1);
      final view = ExamView.fromLog(
        EventLog([
          result(w, 's1', 'x1', 40, title: 'Matematik 1', max: 50),
          result(w, 's2', 'x1', 30, title: 'Matematik 1', max: 50),
          result(w, 's1', 'x1', 45, title: 'Matematik 1', max: 50),
          result(w, 's1', 'x2', 70, title: 'Türkçe', date: '2026-12-01'),
        ]),
      );
      final list = view.exams();
      expect([for (final x in list) x.examId], ['x2', 'x1']);
      expect(list[1].title, 'Matematik 1');
      expect(list[1].maxScore, 50);
      expect(list[1].resultCount, 2);
      expect(view.scoresOf('x1'), {'s1': 45, 's2': 30});
      final r = view.resultsFor('s1');
      expect([for (final x in r) x.$1.examId], ['x2', 'x1']);
      expect(r[1].$2, 90);
    });
  });

  test('görüşmeler: silinen düşer, en yeni önce', () {
    final w = EventWriter(deviceId: 'd', now: () => 1);
    Event meet(String day) => w.create(EventTypes.meeting, {
          'studentId': 's1',
          'date': day,
        });
    final a = meet('2026-10-01');
    final b = meet('2026-11-01');
    final c = meet('2026-09-15');
    final log = EventLog([
      a,
      b,
      c,
      w.create(EventTypes.delete, {'targetId': c.id}),
    ]);
    expect([for (final e in meetingsOf(log, 's1')) e.id], [b.id, a.id]);
  });
}
