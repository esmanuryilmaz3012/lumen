import 'dart:convert';
import 'dart:math';

import 'package:lumen_core/lumen_core.dart';
import 'package:test/test.dart';

/// Rastgele bir cihazın rastgele olayları (yoklama, not, görüşme, silme).
List<Event> randomEvents(Random rnd, String deviceId, int count) {
  var clock = rnd.nextInt(50);
  final w = EventWriter(deviceId: deviceId, now: () => clock);
  final events = <Event>[];
  for (var i = 0; i < count; i++) {
    clock += rnd.nextInt(3); // bazen aynı ms → sayaç devreye girer
    final student = 's${rnd.nextInt(3)}';
    final day = '2026-12-${(1 + rnd.nextInt(3)).toString().padLeft(2, '0')}';
    final kind = rnd.nextInt(10);
    if (kind < 6) {
      events.add(
        w.create(EventTypes.attendance, {
          'studentId': student,
          'date': day,
          'status': rnd.nextBool() ? 'absent' : 'present',
        }),
      );
    } else if (kind < 8) {
      events.add(
        w.create(EventTypes.meeting, {'studentId': student, 'date': day}),
      );
    } else if (kind < 9 || events.isEmpty) {
      events.add(
        w.create(EventTypes.lessonNote, {'classId': 'c', 'title': 'n$i'}),
      );
    } else {
      final target = events[rnd.nextInt(events.length)];
      events.add(w.create(EventTypes.delete, {'targetId': target.id}));
    }
  }
  return events;
}

String fingerprint(EventLog log) => jsonEncode(log.toJson());

String attendanceFingerprint(EventLog log) {
  final view = AttendanceView.fromLog(log);
  final out = <String>[];
  for (final s in ['s0', 's1', 's2']) {
    for (final d in ['2026-12-01', '2026-12-02', '2026-12-03']) {
      out.add('$s|$d|${view.statusOf(s, d)}|${view.winningEvent(s, d)?.id}');
    }
  }
  return out.join('\n');
}

void main() {
  group('birleştirme özellikleri (rastgele, 200 deneme)', () {
    for (var seed = 0; seed < 200; seed++) {
      test('tohum $seed', () {
        final rnd = Random(seed);
        final a = EventLog(randomEvents(rnd, 'cihaz-a', 15));
        final b = EventLog(randomEvents(rnd, 'cihaz-b', 15));
        final c = EventLog(randomEvents(rnd, 'cihaz-c', 15));

        // Değişmeli
        expect(fingerprint(a.merge(b)), fingerprint(b.merge(a)));
        // Birleşmeli
        expect(
          fingerprint(a.merge(b).merge(c)),
          fingerprint(a.merge(b.merge(c))),
        );
        // İdempotent
        expect(fingerprint(a.merge(a)), fingerprint(a));
        // Kayıp yok
        final all = a.merge(b).merge(c);
        expect(all.length, a.length + b.length + c.length);

        // Hangi sırayla teslim edilirse edilsin aynı yoklama görünümü
        final shuffled = [...all.events]..shuffle(rnd);
        expect(
          attendanceFingerprint(EventLog(shuffled)),
          attendanceFingerprint(all),
        );
      });
    }
  });

  group('yoklama çakışması (§2.3)', () {
    test('son HLC kazanır; kaybeden olay günlükte kalır', () {
      final tablet = EventWriter(deviceId: 'tablet', now: () => 100);
      final telefon = EventWriter(deviceId: 'telefon', now: () => 200);
      final early = tablet.create(EventTypes.attendance, {
        'studentId': 's1',
        'date': '2026-12-19',
        'status': 'absent',
      });
      final late = telefon.create(EventTypes.attendance, {
        'studentId': 's1',
        'date': '2026-12-19',
        'status': 'present',
      });

      final merged = EventLog([early]).merge(EventLog([late]));
      final view = AttendanceView.fromLog(merged);
      expect(view.statusOf('s1', '2026-12-19'), AttendanceStatus.present);
      expect(merged.contains(early.id), isTrue,
          reason: 'hiçbir kayıt kaybolmaz');
    });

    test('HLC eşitse cihaz id karar verir', () {
      final x = EventWriter(deviceId: 'cihaz-x', now: () => 100);
      final y = EventWriter(deviceId: 'cihaz-y', now: () => 100);
      final fromX = x.create(EventTypes.attendance, {
        'studentId': 's1',
        'date': '2026-12-19',
        'status': 'absent',
      });
      final fromY = y.create(EventTypes.attendance, {
        'studentId': 's1',
        'date': '2026-12-19',
        'status': 'present',
      });
      expect(fromX.hlc.millis, fromY.hlc.millis);
      expect(fromX.hlc.counter, fromY.hlc.counter);

      for (final order in [
        [fromX, fromY],
        [fromY, fromX],
      ]) {
        final view = AttendanceView.fromLog(EventLog(order));
        expect(view.winningEvent('s1', '2026-12-19')!.deviceId, 'cihaz-y');
      }
    });

    test('kazanan silinirse bir önceki kayıt geçerli olur', () {
      final w = EventWriter(deviceId: 'd', now: () => 1);
      final first = w.create(EventTypes.attendance, {
        'studentId': 's1',
        'date': '2026-12-19',
        'status': 'absent',
      });
      final second = w.create(EventTypes.attendance, {
        'studentId': 's1',
        'date': '2026-12-19',
        'status': 'present',
      });
      final del = w.create(EventTypes.delete, {'targetId': second.id});
      final view = AttendanceView.fromLog(EventLog([first, second, del]));
      expect(view.statusOf('s1', '2026-12-19'), AttendanceStatus.absent);
    });
  });

  test('görüşmeler birleşir, hiçbiri kaybolmaz', () {
    final a = EventWriter(deviceId: 'a', now: () => 5);
    final b = EventWriter(deviceId: 'b', now: () => 5);
    final term = Term.fromDays('2026-09-01', '2027-01-31');
    final log = EventLog([
      a.create(EventTypes.meeting, {'studentId': 's1', 'date': '2026-12-19'}),
      b.create(EventTypes.meeting, {'studentId': 's1', 'date': '2026-12-19'}),
    ]);
    expect(meetingCount(log, 's1', term: term), 2);
  });

  test('aynı id farklı içerikle gelirse sessizce üzerine yazılmaz', () {
    final w = EventWriter(deviceId: 'd', now: () => 1);
    final e = w.create(EventTypes.lessonNote, {'title': 'a'});
    final tampered = e.withData({'title': 'b'});
    final log = EventLog([e]);
    expect(() => log.add(tampered), throwsA(isA<EventConflictError>()));
    expect(log.add(e), isFalse, reason: 'aynı olay idempotent');
  });

  test('JSON gidiş-dönüşü', () {
    final log = EventLog(randomEvents(Random(7), 'd', 20));
    final restored = EventLog.fromJson(
      jsonDecode(jsonEncode(log.toJson())) as List<Object?>,
    );
    expect(fingerprint(restored), fingerprint(log));
  });

  test('eşitleme farkı: karşı tarafın bilmediği olaylar', () {
    final w = EventWriter(deviceId: 'd', now: () => 1);
    final e1 = w.create(EventTypes.lessonNote, {'t': 1});
    final e2 = w.create(EventTypes.lessonNote, {'t': 2});
    final log = EventLog([e1, e2]);
    expect(log.missingFrom({e1.id}), [e2]);
  });
}
