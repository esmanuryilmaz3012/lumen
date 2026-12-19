/// Öğretmen cihazlarının şifreli LAN eşitlemesi: `POST /api/v1/sync`.
library;

import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  late TestHub hub;
  late String teacher;
  late String classId;

  setUp(() async {
    hub = await TestHub.create();
    (teacher: teacher, classId: classId) = await hub.classWithTeacher();
    for (final (id, name) in [('ogr-1', 'Ali'), ('ogr-2', 'Zeynep')]) {
      final (s, b) = await hub.api.call(
        'POST',
        '/api/v1/classes/$classId/members',
        token: teacher,
        body: {'id': id, 'role': 'student', 'displayName': name},
      );
      expect(s, 201, reason: '$b');
    }
  });

  tearDown(() => hub.dispose());

  Event attendance(EventWriter w, String sid, String status) =>
      w.create(EventTypes.attendance, {
        'studentId': sid,
        'date': '2026-12-18',
        'status': status,
      });

  Future<(int, HubSyncResponse?)> sync(
    String deviceId,
    List<ClassPush> classes, {
    String? token,
  }) async {
    final (s, b) = await hub.api.sealed(
      '/api/v1/sync',
      token: token ?? teacher,
      body: HubSyncRequest(deviceId: deviceId, classes: classes).toJson(),
    );
    return (s, s == 200 ? HubSyncResponse.fromJson(b) : null);
  }

  test('iki cihaz hub üzerinden birleşir; çakışmada son HLC kazanır', () async {
    final a = EventWriter(deviceId: 'tablet-a', now: () => 1000);
    final b = EventWriter(deviceId: 'tablet-b', now: () => 2000);
    final fromA = attendance(a, 'ogr-1', 'present');
    final fromB = attendance(b, 'ogr-1', 'absent');

    final (s1, r1) = await sync('tablet-a', [
      ClassPush(classId: classId, sinceSeq: 0, events: [fromA]),
    ]);
    expect(s1, 200);
    final pullA = r1!.classes.single;
    expect(pullA.accepted, [fromA.id]);
    expect(pullA.rejected, isEmpty);
    expect(pullA.roster.roster.classId, classId);

    final (_, r2) = await sync('tablet-b', [
      ClassPush(classId: classId, sinceSeq: 0, events: [fromB]),
    ]);
    final pullB = r2!.classes.single;
    final logB = EventLog(pullB.events);
    expect(logB.contains(fromA.id) && logB.contains(fromB.id), isTrue);
    expect(
      AttendanceView.fromLog(logB).statusOf('ogr-1', '2026-12-18'),
      AttendanceStatus.absent,
    );

    // A kaldığı yerden çeker: yalnızca B'nin olayı (ve sonrası) gelir.
    final (_, r3) = await sync('tablet-a', [
      ClassPush(classId: classId, sinceSeq: pullA.lastSeq),
    ]);
    final ids = {for (final e in r3!.classes.single.events) e.id};
    expect(ids, contains(fromB.id));
    expect(ids, isNot(contains(fromA.id)));
    expect(r3.classes.single.lastSeq, pullB.lastSeq);
  });

  test('aynı olay iki kez gönderilirse bir kez eklenir', () async {
    final w = EventWriter(deviceId: 'tablet-a');
    final e = attendance(w, 'ogr-1', 'absent');
    final (_, r1) = await sync('tablet-a', [
      ClassPush(classId: classId, sinceSeq: 0, events: [e]),
    ]);
    final (_, r2) = await sync('tablet-a', [
      ClassPush(classId: classId, sinceSeq: 0, events: [e]),
    ]);
    expect(r2!.classes.single.accepted, [e.id]);
    expect(r2.classes.single.lastSeq, r1!.classes.single.lastSeq);
  });

  test('kurala uymayan olay yalnızca kendisi reddedilir, diğerleri eklenir',
      () async {
    final w = EventWriter(deviceId: 'tablet-a');
    final good = attendance(w, 'ogr-2', 'absent');
    final stranger = attendance(w, 'yabanci', 'absent');
    final hubType = w.create(EventTypes.rosterChange, {'x': 1});
    final (s, r) = await sync('tablet-a', [
      ClassPush(
        classId: classId,
        sinceSeq: 0,
        events: [good, stranger, hubType],
      ),
    ]);
    expect(s, 200);
    final pull = r!.classes.single;
    expect(pull.accepted, [good.id]);
    expect(
      {for (final x in pull.rejected) x.id},
      {stranger.id, hubType.id},
    );
    expect(pull.events.map((e) => e.id), contains(good.id));
    expect(pull.events.map((e) => e.id), isNot(contains(stranger.id)));
  });

  test('aynı id ile farklı içerik reddedilir, ilk kayıt korunur', () async {
    final w = EventWriter(deviceId: 'tablet-a', now: () => 5);
    final e = attendance(w, 'ogr-1', 'absent');
    await sync('tablet-a', [
      ClassPush(classId: classId, sinceSeq: 0, events: [e]),
    ]);
    final forged = Event(
      id: e.id,
      deviceId: e.deviceId,
      hlc: e.hlc,
      type: e.type,
      data: {...e.data, 'status': 'present'},
    );
    final (_, r) = await sync('tablet-a', [
      ClassPush(classId: classId, sinceSeq: 0, events: [forged]),
    ]);
    final pull = r!.classes.single;
    expect(pull.rejected.single.id, e.id);
    final stored = pull.events.singleWhere((x) => x.id == e.id);
    expect(stored.data['status'], 'absent');
  });

  test('öğretmeni olunmayan sınıf "dropped" döner ve olayları eklenmez',
      () async {
    final w = EventWriter(deviceId: 'tablet-a');
    final (s, r) = await sync('tablet-a', [
      ClassPush(
        classId: 'baska-sinif',
        sinceSeq: 0,
        events: [attendance(w, 'ogr-1', 'absent')],
      ),
    ]);
    expect(s, 200);
    expect(r!.dropped, ['baska-sinif']);
    expect(r.classes.single.classId, classId, reason: 'kendi sınıfı gelir');
  });

  test('hub geriye düşmüşse (yedekten dönüş) baştan gönderir', () async {
    final w = EventWriter(deviceId: 'tablet-a');
    await sync('tablet-a', [
      ClassPush(
        classId: classId,
        sinceSeq: 0,
        events: [attendance(w, 'ogr-1', 'absent')],
      ),
    ]);
    final (_, r) = await sync('tablet-a', [
      ClassPush(classId: classId, sinceSeq: 9999),
    ]);
    expect(r!.classes.single.events, isNotEmpty);
  });

  test('şifresiz gövde, admin ve oturumsuz istek reddedilir', () async {
    final (plain, _) = await hub.api.call(
      'POST',
      '/api/v1/sync',
      token: teacher,
      body: const HubSyncRequest(deviceId: 'x', classes: []).toJson(),
    );
    expect(plain, 400);

    final admin = await hub.api.login('mudur', 'admin-sifresi', '9876');
    expect((await sync('x', const [], token: admin)).$1, 403);

    final (anon, _) = await hub.api.sealed('/api/v1/sync', body: {});
    expect(anon, 401);
  });

  test('eşitleme anahtarı /hub-info ile yayınlanır, yeniden açılışta aynıdır',
      () async {
    final (_, before) = await hub.api.call('GET', '/api/v1/hub-info');
    expect(before['syncPublicKey'], isA<String>());
    await hub.stop();
    await hub.start();
    final (_, after) = await hub.api.call('GET', '/api/v1/hub-info');
    expect(after['syncPublicKey'], before['syncPublicKey']);
  });

  test('cihaz anahtarı gönderilirse hub imzalı cihaz sertifikası döner',
      () async {
    final (_, info) = await hub.api.call('GET', '/api/v1/hub-info');
    final hubKey = SimplePublicKey(
      base64.decode(info['rosterPublicKey']! as String),
      type: KeyPairType.ed25519,
    );
    final device = await DeviceSigner.generate();
    final (s, b) = await hub.api.sealed(
      '/api/v1/sync',
      token: teacher,
      body: HubSyncRequest(
        deviceId: 'tablet-a',
        classes: const [],
        devicePublicKey: device.publicKeyBase64,
      ).toJson(),
    );
    expect(s, 200, reason: '$b');
    final res = HubSyncResponse.fromJson(b);
    final cert = await res.certificate!.verify(
      hubKey,
      now: DateTime.now().toUtc(),
    );
    expect(cert.deviceId, 'tablet-a');
    expect(cert.displayName, 'Ayşe Öğretmen');
    expect(cert.classIds, [classId]);
    expect(cert.publicKey, device.publicKeyBase64);
    expect(
      cert.expiresAt.difference(cert.issuedAt),
      const Duration(days: 30),
    );

    // anahtarsız eşitlemede sertifika yok; bozuk anahtar reddedilir
    expect((await sync('tablet-a', const [])).$2!.certificate, isNull);
    final (bad, _) = await hub.api.sealed(
      '/api/v1/sync',
      token: teacher,
      body: HubSyncRequest(
        deviceId: 'tablet-a',
        classes: const [],
        devicePublicKey: base64.encode([1, 2, 3]),
      ).toJson(),
    );
    expect(bad, 400);
  });
}
