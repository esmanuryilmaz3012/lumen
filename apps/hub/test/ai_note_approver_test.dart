/// #33, ADR-046: `ai_note`'u onaylayan, notu hub'a gönderen öğretmen olmalı.
library;

import 'package:lumen_core/lumen_core.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  late TestHub hub;
  late String ayse; // belirteç
  late String ayseId;
  late String mehmetId;
  late String classId;

  setUp(() async {
    hub = await TestHub.create();
    (teacher: ayse, classId: classId) = await hub.classWithTeacher();
    final admin = await hub.api.login('mudur', 'admin-sifresi', '9876');
    final (_, m) = await hub.api.call(
      'POST',
      '/api/v1/admin/teachers',
      token: admin,
      body: {
        'username': 'mehmet',
        'displayName': 'Mehmet Öğretmen',
        'password': 'ogretmen-sifre-2',
        'pin': '4321',
      },
    );
    mehmetId = m['id']! as String;
    final (s, _) = await hub.api.call(
      'POST',
      '/api/v1/classes/$classId/teachers',
      token: admin,
      body: {'teacherId': mehmetId},
    );
    expect(s, 200);
    final (_, list) =
        await hub.api.call('GET', '/api/v1/admin/teachers', token: admin);
    ayseId = [
      for (final t in list['teachers']! as List<Object?>)
        t! as Map<String, Object?>,
    ].firstWhere((t) => t['username'] == 'ayse')['id']! as String;
    final (s2, b2) = await hub.api.call(
      'POST',
      '/api/v1/classes/$classId/members',
      token: ayse,
      body: {'id': 'ogr-1', 'role': 'student', 'displayName': 'Ali'},
    );
    expect(s2, 201, reason: '$b2');
  });

  tearDown(() => hub.dispose());

  Event note(EventWriter w, String approvedBy) => w.create(
        EventTypes.aiNote,
        aiNoteData(
          studentId: 'ogr-1',
          task: AiTask.examAnalysis,
          source: AiSource.template,
          locale: 'tr',
          text: 'Sınav sonuçları istikrarlı.',
          approvedBy: approvedBy,
          audience: AiNoteAudience.studentGuardian,
        ),
      );

  Event attendance(EventWriter w) => w.create(EventTypes.attendance, {
        'studentId': 'ogr-1',
        'date': '2026-12-18',
        'status': 'present',
      });

  Future<(int, Map<String, Object?>)> postEvents(List<Event> events) =>
      hub.api.call(
        'POST',
        '/api/v1/classes/$classId/events',
        token: ayse,
        body: {
          'events': [for (final e in events) e.toJson()],
        },
      );

  Future<ClassPull> sync(String deviceId, List<Event> events) async {
    final (s, b) = await hub.api.sealed(
      '/api/v1/sync',
      token: ayse,
      body: HubSyncRequest(
        deviceId: deviceId,
        classes: [ClassPush(classId: classId, sinceSeq: 0, events: events)],
      ).toJson(),
    );
    expect(s, 200, reason: '$b');
    return HubSyncResponse.fromJson(b).classes.single;
  }

  bool inLog(Event e) => hub.runtime.service.classLog(classId).contains(e.id);

  group('/events', () {
    test('kendi adına onaylanan not kabul edilir', () async {
      final w = EventWriter(deviceId: 'tablet-ayse');
      final n = note(w, ayseId);
      final (s, b) = await postEvents([n]);
      expect(s, 200, reason: '$b');
      expect(inLog(n), isTrue);
    });

    test('başka öğretmen adına not 400 alır, hiçbir olay yazılmaz', () async {
      final w = EventWriter(deviceId: 'tablet-ayse');
      final a = attendance(w);
      final n = note(w, mehmetId);
      final (s, b) = await postEvents([a, n]);
      expect(s, 400);
      expect('$b', contains('başka bir öğretmen adına'));
      expect(inLog(a) || inLog(n), isFalse);
    });
  });

  group('/sync', () {
    test(
        'kendi cihazından başka öğretmen adına not yalnızca kendisi '
        'reddedilir', () async {
      final w = EventWriter(deviceId: 'tablet-ayse');
      final a = attendance(w);
      final n = note(w, mehmetId);
      final pull = await sync('tablet-ayse', [a, n]);
      expect(pull.accepted, [a.id]);
      expect(pull.rejected.single.id, n.id);
      expect(pull.rejected.single.reason, contains('başka bir öğretmen'));
      expect(inLog(n), isFalse);
    });

    test(
        'başka cihazdan aktarılan (QR/.lumen) başka öğretmen notu kabul '
        'edilir', () async {
      final fromMehmet = note(EventWriter(deviceId: 'tablet-mehmet'), mehmetId);
      final pull = await sync('tablet-ayse', [fromMehmet]);
      expect(pull.accepted, [fromMehmet.id]);
      expect(pull.rejected, isEmpty);
    });

    test('kendi adına not kabul edilir', () async {
      final n = note(EventWriter(deviceId: 'tablet-ayse'), ayseId);
      final pull = await sync('tablet-ayse', [n]);
      expect(pull.accepted, [n.id]);
    });
  });

  test('kurtarmada başka öğretmen adına not kabul edilir', () async {
    await hub.runtime.service.startRecovery();
    final n = note(EventWriter(deviceId: 'tablet-ayse'), mehmetId);
    final (s, b) = await hub.api.call(
      'POST',
      '/api/v1/classes/$classId/recovery/events',
      token: ayse,
      body: {
        'events': [n.toJson()],
      },
    );
    expect(s, 200, reason: '$b');
    expect(b['added'], 1);
    expect(inLog(n), isTrue);
  });
}
