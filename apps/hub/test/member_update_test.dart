/// Davet kodunu yenileme ve veli bilgisi güncelleme (#9, ADR-042).
library;

import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  late TestHub hub;
  late String admin;
  late String teacher;
  late String classId;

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

  Future<(int, Map<String, Object?>)> renew(String personId, {String? token}) =>
      hub.api.call(
        'POST',
        '/api/v1/classes/$classId/members/$personId/invite',
        token: token ?? teacher,
      );

  Future<(int, Map<String, Object?>)> patch(
    String personId,
    Map<String, Object?> body, {
    String? token,
  }) =>
      hub.api.call(
        'PATCH',
        '/api/v1/classes/$classId/members/$personId',
        token: token ?? teacher,
        body: body,
      );

  Future<(int, Map<String, Object?>)> activate(String code) =>
      hub.api.call('POST', '/api/v1/activate', body: {'code': code});

  String errorCode(Map<String, Object?> b) =>
      (b['error']! as Map)['code']! as String;

  setUp(() async {
    hub = await TestHub.create();
    (teacher: teacher, classId: classId) = await hub.classWithTeacher();
    admin = await hub.api.login('mudur', 'admin-sifresi', '9876');
    await add({'id': 'ogr-1', 'role': 'student', 'displayName': 'Ali'});
  });

  tearDown(() => hub.dispose());

  group('davet yenileme', () {
    test('yeni kod çalışır, eski kod geçersiz olur', () async {
      final first = await add({
        'id': 'veli-1',
        'role': 'guardian',
        'displayName': 'Ayşe',
        'linkedStudentIds': ['ogr-1'],
      });
      final version = hub.runtime.service.roster(classId).roster.version;

      final (s, b) = await renew('veli-1');
      expect(s, 200, reason: '$b');
      final code = b['inviteCode']! as String;
      expect(code, matches(RegExp(r'^\d{6}$')));
      expect(DateTime.parse(b['inviteExpiresAt']! as String).isUtc, isTrue);
      expect(hub.runtime.service.roster(classId).roster.version, version,
          reason: 'roster değişmez');

      final (old, ob) = await activate(first['inviteCode']! as String);
      expect(old, 400);
      expect(errorCode(ob), 'invalid_invite');
      final (ok, grant) = await activate(code);
      expect(ok, 200, reason: '$grant');
    });

    test('öğrenciye de kod üretilir; kod yeniden başlatmadan sonra geçerli',
        () async {
      final (s, b) = await renew('ogr-1');
      expect(s, 200);
      await hub.stop();
      await hub.start();
      final (ok, _) = await activate(b['inviteCode']! as String);
      expect(ok, 200);
    });

    test('SMS velisi ve öğretmen için 400, olmayan kişi 404', () async {
      await add({
        'id': 'veli-sms',
        'role': 'guardian',
        'displayName': 'Fatma',
        'contactMode': 'sms',
        'linkedStudentIds': ['ogr-1'],
      });
      expect((await renew('veli-sms')).$1, 400);
      final teacherId = hub.runtime.service
          .roster(classId)
          .roster
          .members
          .firstWhere((m) => m.role == MemberRole.teacher)
          .id;
      expect((await renew(teacherId)).$1, 400);
      expect((await renew('yok')).$1, 404);
    });

    test('admin ve başka sınıfın öğretmeni 403', () async {
      expect((await renew('ogr-1', token: admin)).$1, 403);
      final other = await _otherTeacher(hub, admin);
      expect((await renew('ogr-1', token: other)).$1, 403);
    });
  });

  group('veli güncelleme', () {
    setUp(() async {
      await add({
        'id': 'veli-1',
        'role': 'guardian',
        'displayName': 'Ayşe',
        'linkedStudentIds': ['ogr-1'],
      });
    });

    test('dil ve tercih değişir; roster yeni sürümle imzalanır', () async {
      final before = hub.runtime.service.roster(classId).roster.version;
      final seq = hub.runtime.service.lastSeq(classId);
      final (s, b) = await patch('veli-1', {'language': 'ar'});
      expect(s, 200, reason: '$b');
      expect((b['member']! as Map)['language'], 'ar');

      final (_, info) = await hub.api.call('GET', '/api/v1/hub-info');
      final verified = await RosterVerifier(
        SimplePublicKey(
          base64.decode(info['rosterPublicKey']! as String),
          type: KeyPairType.ed25519,
        ),
      ).verify(SignedRoster.fromJson(b['roster']! as Map<String, Object?>));
      expect(verified.roster.version, before + 1);
      expect(verified.roster.member('veli-1')!.language, 'ar');
      expect(verified.roster.member('veli-1')!.linkedStudentIds, ['ogr-1']);
      expect(hub.runtime.service.lastSeq(classId), seq + 1,
          reason: 'roster_change olayı yazılır');
    });

    test('değişiklik yoksa sürüm artmaz', () async {
      final before = hub.runtime.service.roster(classId).roster.version;
      final (s, _) =
          await patch('veli-1', {'language': 'tr', 'contactMode': 'app'});
      expect(s, 200);
      expect(hub.runtime.service.roster(classId).roster.version, before);
    });

    test('SMS tercihine geçişte açık davet geçersiz olur', () async {
      final (_, r) = await renew('veli-1');
      final (s, b) = await patch('veli-1', {'contactMode': 'sms'});
      expect(s, 200, reason: '$b');
      expect((b['member']! as Map)['contactMode'], 'sms');
      final (a, ab) = await activate(r['inviteCode']! as String);
      expect(a, 400);
      expect(errorCode(ab), 'invalid_invite');
      expect((await renew('veli-1')).$1, 400);

      // Uygulamaya geri dönünce kod otomatik üretilmez; öğretmen yeniler.
      final (back, bb) = await patch('veli-1', {'contactMode': 'app'});
      expect(back, 200);
      expect(bb.containsKey('inviteCode'), isFalse);
      expect((await renew('veli-1')).$1, 200);
    });

    test('geçersiz değerler ve veli olmayan kişi 400', () async {
      for (final body in [
        {'language': 'ku'},
        {'language': 5},
        {'contactMode': 'email'},
        {'displayName': 'Başka'},
      ]) {
        expect((await patch('veli-1', body)).$1, 400, reason: '$body');
      }
      expect((await patch('ogr-1', {'language': 'en'})).$1, 400);
      expect((await patch('yok', {'language': 'en'})).$1, 404);
    });

    test('admin ve başka sınıfın öğretmeni 403', () async {
      expect((await patch('veli-1', {'language': 'en'}, token: admin)).$1, 403);
      final other = await _otherTeacher(hub, admin);
      expect((await patch('veli-1', {'language': 'en'}, token: other)).$1, 403);
    });
  });
}

/// Kendi sınıfı olan ikinci öğretmen; belirtecini döndürür.
Future<String> _otherTeacher(TestHub hub, String admin) async {
  final (s, t) = await hub.api.call(
    'POST',
    '/api/v1/admin/teachers',
    token: admin,
    body: {
      'username': 'mehmet',
      'displayName': 'Mehmet Öğretmen',
      'password': 'ogretmen-sifre',
      'pin': '5678',
    },
  );
  expect(s, 201, reason: '$t');
  final (c, cb) = await hub.api.call(
    'POST',
    '/api/v1/classes',
    token: admin,
    body: {
      'name': '4-B',
      'teacherIds': [t['id']],
    },
  );
  expect(c, 201, reason: '$cb');
  return hub.api.login('mehmet', 'ogretmen-sifre', '5678');
}
