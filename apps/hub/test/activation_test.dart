/// Davet koduyla öğrenci/veli aktivasyonu, üye oturumları ve /me/sync.
library;

import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_hub/src/auth/activation_limiter.dart';
import 'package:lumen_hub/src/hub_service.dart' show HubError;
import 'package:test/test.dart';

import 'support.dart';

void main() {
  late TestHub hub;
  late DateTime now;
  late String teacher;
  late String classId;

  setUp(() async {
    now = DateTime.now().toUtc();
    hub = await TestHub.create(clock: () => now);
    (teacher: teacher, classId: classId) = await hub.classWithTeacher();
  });

  tearDown(() => hub.dispose());

  Future<Map<String, Object?>> add(Map<String, Object?> body) async {
    final (s, b) = await hub.api.call(
      'POST',
      '/api/v1/classes/$classId/members',
      token: teacher,
      body: body,
    );
    expect(s, 201, reason: '$b');
    return b;
  }

  Future<(int, Map<String, Object?>)> activate(String code) =>
      hub.api.call('POST', '/api/v1/activate', body: {'code': code});

  Future<RosterVerifier> verifier() async {
    final (_, info) = await hub.api.call('GET', '/api/v1/hub-info');
    return RosterVerifier(
      SimplePublicKey(
        base64.decode(info['rosterPublicKey']! as String),
        type: KeyPairType.ed25519,
      ),
    );
  }

  test('aktivasyon: tek kullanımlık kod, imzalı roster ve olay kesiti',
      () async {
    final s1 =
        await add({'id': 'ogr-1', 'role': 'student', 'displayName': 'Ali'});
    await add({'id': 'ogr-2', 'role': 'student', 'displayName': 'Zeynep'});
    final w = EventWriter(deviceId: 'tablet');
    await hub.api.call(
      'POST',
      '/api/v1/classes/$classId/events',
      token: teacher,
      body: {
        'events': [
          for (final sid in ['ogr-1', 'ogr-2'])
            w.create(EventTypes.attendance, {
              'studentId': sid,
              'date': '2026-12-18',
              'status': 'absent',
            }).toJson(),
        ],
      },
    );

    final (bad, badBody) = await activate('000000');
    expect(bad, 400);
    expect((badBody['error']! as Map)['code'], 'invalid_invite');

    final (status, grant) = await activate(s1['inviteCode']! as String);
    expect(status, 200, reason: '$grant');
    final person = grant['person']! as Map<String, Object?>;
    expect(person['id'], 'ogr-1');
    expect(person['className'], '3-A');

    final v = await verifier();
    final roster = await v.verify(
      SignedRoster.fromJson(grant['roster']! as Map<String, Object?>),
    );
    expect(
        roster.canSignIn('ogr-1', MemberRole.student), SignInDecision.allowed);
    expect(roster.roster.member('ogr-2'), isNull, reason: 'roster kesiti');
    final slice = await v.verifySlice(
      SignedSlice.fromJson(grant['slice']! as Map<String, Object?>),
      roster: roster,
    );
    expect(slice.log.events.map((e) => e.studentId).toSet(), {'ogr-1'});
    expect(jsonEncode(grant), isNot(contains('Zeynep')));

    final (again, _) = await activate(s1['inviteCode']! as String);
    expect(again, 400, reason: 'kod tek kullanımlık');
  });

  test('üye belirteci yalnızca /me/sync açar; hesap belirteci onu açamaz',
      () async {
    final s1 =
        await add({'id': 'ogr-1', 'role': 'student', 'displayName': 'Ali'});
    final (_, grant) = await activate(s1['inviteCode']! as String);
    final member = grant['token']! as String;

    expect(
        (await hub.api.call('GET', '/api/v1/classes', token: member)).$1, 401);
    expect((await hub.api.call('GET', '/api/v1/me', token: member)).$1, 401);
    final (ok, sync) =
        await hub.api.call('GET', '/api/v1/me/sync', token: member);
    expect(ok, 200);
    expect(sync.keys, containsAll(['roster', 'slice', 'expiresAt']));
    expect(
      (await hub.api.call('GET', '/api/v1/me/sync', token: teacher)).$1,
      401,
    );
  });

  test('roster\'dan çıkarılan kişi bir sonraki eşitlemede erişimini kaybeder',
      () async {
    final s1 =
        await add({'id': 'ogr-1', 'role': 'student', 'displayName': 'Ali'});
    final (_, grant) = await activate(s1['inviteCode']! as String);
    final member = grant['token']! as String;

    await hub.api.call(
      'DELETE',
      '/api/v1/classes/$classId/members/ogr-1',
      token: teacher,
    );
    // Her istekte aynı sinyal: cihaz ilk yanıtı kaçırsa da yine öğrenir.
    for (var i = 0; i < 2; i++) {
      final (s, body) =
          await hub.api.call('GET', '/api/v1/me/sync', token: member);
      expect(s, 403);
      expect((body['error']! as Map)['code'], 'not_in_roster');
    }
  });

  test('SMS velisi kod almaz; veli kesiti yalnızca bağlı öğrenciyi içerir',
      () async {
    await add({'id': 'ogr-1', 'role': 'student', 'displayName': 'Ali'});
    await add({'id': 'ogr-2', 'role': 'student', 'displayName': 'Zeynep'});
    final sms = await add({
      'id': 'veli-2',
      'role': 'guardian',
      'displayName': 'Hasan',
      'contactMode': 'sms',
      'linkedStudentIds': ['ogr-2'],
    });
    expect(sms.containsKey('inviteCode'), isFalse);
    final g = await add({
      'id': 'veli-1',
      'role': 'guardian',
      'displayName': 'Fatma',
      'linkedStudentIds': ['ogr-1'],
    });
    final (_, grant) = await activate(g['inviteCode']! as String);
    final roster =
        SignedRoster.fromJson(grant['roster']! as Map<String, Object?>);
    expect(
      {for (final m in roster.roster.members) m.id},
      containsAll(['veli-1', 'ogr-1']),
    );
    expect(roster.roster.member('ogr-2'), isNull);
    expect(roster.roster.member('veli-2'), isNull);
  });

  test('süresi dolmuş davet kodu reddedilir', () async {
    final s1 =
        await add({'id': 'ogr-1', 'role': 'student', 'displayName': 'Ali'});
    now = now.add(const Duration(days: 8));
    expect((await activate(s1['inviteCode']! as String)).$1, 400);
  });

  test('aynı IP\'den 5 hatalı deneme → 5 dakika kilit (doğru kod da)',
      () async {
    final s1 =
        await add({'id': 'ogr-1', 'role': 'student', 'displayName': 'Ali'});
    final code = s1['inviteCode']! as String;
    final wrong = code == '111111' ? '222222' : '111111';
    for (var i = 0; i < 5; i++) {
      expect((await activate(wrong)).$1, 400);
    }
    final (locked, body) = await activate(code);
    expect(locked, 429);
    expect((body['error']! as Map)['code'], 'too_many_attempts');
    now = now.add(const Duration(minutes: 5));
    expect((await activate(code)).$1, 200);
  });

  test('hub genelinde 24 saatte 50 hatalı deneme bütçesi', () {
    var t = DateTime.utc(2026, 12, 19);
    var warnings = 0;
    final limiter = ActivationLimiter(
      clock: () => t,
      onGlobalLimit: () => warnings++,
    );
    for (var i = 0; i < activationGlobalFailuresPerDay; i++) {
      final ip =
          '10.0.${i ~/ 4}.${i % 4}'; // her IP 4 deneme: IP kilidine takılmaz
      limiter
        ..check(ip)
        ..fail(ip);
    }
    expect(warnings, 1);
    expect(
      () => limiter.check('10.9.9.9'),
      throwsA(isA<HubError>().having((e) => e.status, 'status', 429)),
      reason: 'yeni bir IP de engellenir',
    );
    t = t.add(const Duration(hours: 24, seconds: 1));
    limiter.check('10.9.9.9');
  });
}
