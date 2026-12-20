/// SMS kuyruğu, veli telefonu ve gateway (Adım 8, §6, §16, ADR-040, ADR-041).
library;

import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_hub/hub.dart';
import 'package:lumen_hub/src/store/hub_state.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  late TestHub hub;
  late String teacher;
  late String classId;
  var now = DateTime.utc(2026, 12, 18, 9);
  final w = EventWriter(deviceId: 'ogretmen-tel', now: () => 1000);

  Future<Map<String, Object?>> ok(
    String method,
    String path, {
    Object? body,
    String? token,
    int expect = 200,
  }) async {
    final (s, b) = await hub.api.call(method, path, body: body, token: token);
    expectStatus(s, expect, b);
    return b;
  }

  Future<void> member(Map<String, Object?> body) =>
      ok('POST', '/api/v1/classes/$classId/members',
          token: teacher, body: body, expect: 201);

  Future<void> events(List<Event> list) =>
      ok('POST', '/api/v1/classes/$classId/events', token: teacher, body: {
        'events': [for (final e in list) e.toJson()]
      });

  Event consent(String guardian, bool granted, {String student = 'ogr-1'}) =>
      w.create(EventTypes.consent, {
        'studentId': student,
        'guardianId': guardian,
        'granted': granted,
      });

  Future<void> phone(String person, String number) => ok(
        'PUT',
        '/api/v1/classes/$classId/members/$person/phone',
        token: teacher,
        body: {'phone': number},
      );

  Future<List<Map<String, Object?>>> draft(List<String> students) async {
    final b = await ok('POST', '/api/v1/classes/$classId/sms',
        token: teacher, body: {'studentIds': students}, expect: 201);
    return [
      for (final c in b['created']! as List<Object?>) c! as Map<String, Object?>
    ];
  }

  Future<Map<String, Object?>> action(String smsId, String name) =>
      ok('POST', '/api/v1/classes/$classId/sms/$smsId/$name', token: teacher);

  Future<String> pairGateway([String name = 'Okul telefonu']) async {
    final code = hub.runtime.sms.issuePairingCode().code;
    final b = await ok('POST', '/api/v1/gateway/pair',
        body: {'code': code, 'deviceName': name}, expect: 201);
    return b['token']! as String;
  }

  Future<List<Map<String, Object?>>> queue(String gw) async {
    final (s, b) = await hub.api.sealed('/api/v1/gateway/queue', token: gw);
    expectStatus(s, 200, b);
    return [
      for (final m in b['messages']! as List<Object?>)
        m! as Map<String, Object?>
    ];
  }

  Future<List<Map<String, Object?>>> list() async {
    final b = await ok('GET', '/api/v1/classes/$classId/sms', token: teacher);
    return [
      for (final m in b['messages']! as List<Object?>)
        m! as Map<String, Object?>
    ];
  }

  setUp(() async {
    now = DateTime.utc(2026, 12, 18, 9);
    hub = await TestHub.create(clock: () => now);
    (teacher: teacher, classId: classId) = await hub.classWithTeacher();
    await member({'id': 'ogr-1', 'role': 'student', 'displayName': 'Ali Kaya'});
    await member({'id': 'ogr-2', 'role': 'student', 'displayName': 'Can Er'});
    await member({
      'id': 'veli-1',
      'role': 'guardian',
      'displayName': 'Ayşe Kaya',
      'contactMode': 'sms',
      'linkedStudentIds': ['ogr-1'],
    });
    await member({
      'id': 'veli-2',
      'role': 'guardian',
      'displayName': 'Mehmet Er',
      'contactMode': 'app',
      'linkedStudentIds': ['ogr-2'],
    });
    // Devamsızlık: Ali 21 gün yok (kırmızı).
    await events([
      for (var d = 1; d <= 21; d++)
        w.create(EventTypes.attendance, {
          'studentId': 'ogr-1',
          'date': formatDay(DateTime.utc(2026, 11, d)),
          'status': 'absent',
        }),
    ]);
  });

  tearDown(() => hub.dispose());

  group('veli telefonu (ADR-040)', () {
    test('geçersiz numara reddedilir, geçerli maskeli döner', () async {
      final (s, b) = await hub.api.call(
        'PUT',
        '/api/v1/classes/$classId/members/veli-1/phone',
        token: teacher,
        body: {'phone': '12'},
      );
      expect(s, 400);
      expect((b['error']! as Map)['code'], 'invalid_phone');

      final r = await ok(
        'PUT',
        '/api/v1/classes/$classId/members/veli-1/phone',
        token: teacher,
        body: {'phone': '0532 123 45 67'},
      );
      expect(r['phone'], '+90 5** *** **67');
      final phones =
          await ok('GET', '/api/v1/classes/$classId/phones', token: teacher);
      expect(phones['phones'], {'veli-1': '+90 5** *** **67'});
    });

    test('numara yalnızca veliye kaydedilir', () async {
      final (s, _) = await hub.api.call(
        'PUT',
        '/api/v1/classes/$classId/members/ogr-1/phone',
        token: teacher,
        body: {'phone': '05321234567'},
      );
      expect(s, 400);
    });

    test('numara roster\'a, olaylara ve eşitlemeye hiç girmez', () async {
      await phone('veli-1', '05321234567');
      final roster = await hub.api
          .call('GET', '/api/v1/classes/$classId/roster', token: teacher);
      final ev = await hub.api
          .call('GET', '/api/v1/classes/$classId/events', token: teacher);
      final (_, sync) = await hub.api.sealed(
        '/api/v1/sync',
        token: teacher,
        body: const HubSyncRequest(deviceId: 'tel', classes: []).toJson(),
      );
      for (final body in [roster.$2, ev.$2, sync]) {
        expect('$body', isNot(contains('5321234567')));
      }
    });

    test('veli roster\'dan çıkınca numarası silinir', () async {
      await phone('veli-1', '05321234567');
      await ok('DELETE', '/api/v1/classes/$classId/members/veli-1',
          token: teacher);
      expect(hub.runtime.service.state.contacts, isEmpty);
    });

    test('admin ve başka sınıfın öğretmeni numarayı göremez', () async {
      final admin = await hub.api.login('mudur', 'admin-sifresi', '9876');
      final (s, _) = await hub.api
          .call('GET', '/api/v1/classes/$classId/phones', token: admin);
      expect(s, 403);
      final (s2, _) = await hub.api
          .call('GET', '/api/v1/classes/$classId/sms', token: admin);
      expect(s2, 403);
    });
  });

  group('kuyruğa alma (§6, §16)', () {
    test('veli rızası olmayan öğrenci kuyruğa giremez', () async {
      await phone('veli-1', '05321234567');
      final b = await ok('POST', '/api/v1/classes/$classId/sms',
          token: teacher,
          body: {
            'studentIds': ['ogr-1']
          },
          expect: 201);
      expect(b['created'], isEmpty);
      expect(b['skipped'], [
        {'studentId': 'ogr-1', 'guardianId': 'veli-1', 'reason': 'no_consent'},
      ]);
      expect(await list(), isEmpty);
    });

    test('numara yoksa ve SMS velisi yoksa atlanır', () async {
      await events([consent('veli-1', true)]);
      final b = await ok('POST', '/api/v1/classes/$classId/sms',
          token: teacher,
          body: {
            'studentIds': ['ogr-1', 'ogr-2']
          },
          expect: 201);
      expect(
          b['skipped'],
          unorderedEquals([
            {
              'studentId': 'ogr-1',
              'guardianId': 'veli-1',
              'reason': 'no_phone'
            },
            {'studentId': 'ogr-2', 'reason': 'no_sms_guardian'},
          ]));
    });

    test('rıza + numara: şablondan taslak, onay bekler', () async {
      await events([consent('veli-1', true)]);
      await phone('veli-1', '05321234567');
      final created = await draft(['ogr-1']);
      final d = created.single;
      expect(d['status'], 'awaitingApproval');
      expect(
        d['text'],
        'Ali Kaya için dönem bilgisi: Devamsızlık 21 gün. '
        'Risk durumu: KIRMIZI (yüksek risk). Lütfen okulla görüşün.',
      );
      expect(d['phone'], '+90 5** *** **67');
      expect((d['length']! as Map)['segments'], 2);
      expect((d['length']! as Map)['needsWarning'], isTrue);

      // Aynı veliye ikinci taslak açılmaz.
      final again = await ok('POST', '/api/v1/classes/$classId/sms',
          token: teacher,
          body: {
            'studentIds': ['ogr-1']
          },
          expect: 201);
      expect((again['skipped']! as List).single,
          containsPair('reason', 'already_queued'));
    });

    test('mesaj velinin dilinde', () async {
      await member({
        'id': 'veli-3',
        'role': 'guardian',
        'displayName': 'Omar',
        'language': 'ar',
        'contactMode': 'sms',
        'linkedStudentIds': ['ogr-2'],
      });
      await events([consent('veli-3', true, student: 'ogr-2')]);
      await phone('veli-3', '+963 944 123 456');
      final d = (await draft(['ogr-2'])).single;
      expect(d['localeCode'], 'ar');
      expect(d['text'], contains('أصفر')); // görüşme yok: sarı
    });
  });

  group('onay ve gateway (§16: onaysız SMS gönderilmez)', () {
    late String smsId;
    late String gw;

    setUp(() async {
      await events([consent('veli-1', true)]);
      await phone('veli-1', '05321234567');
      smsId = (await draft(['ogr-1'])).single['id']! as String;
      gw = await pairGateway();
    });

    test('onaysız mesaj gateway kuyruğunda hiç görünmez', () async {
      expect(await queue(gw), isEmpty);
      final approved = await action(smsId, 'approve');
      expect(approved['status'], 'pending');
      final q = await queue(gw);
      expect(q.single['id'], smsId);
      expect(q.single['phone'], '+905321234567');
      expect(q.single['text'], contains('KIRMIZI'));
    });

    test('onay denetim izi olarak sms_approval olayı yazar', () async {
      await action(smsId, 'approve');
      final log = hub.runtime.service.classLog(classId);
      final approval = log.live(EventTypes.smsApproval).single;
      expect(approval.data['smsId'], smsId);
      expect(approval.data['studentId'], 'ogr-1');
    });

    test('onaydan sonra rıza geri çekilirse gönderilmez', () async {
      await action(smsId, 'approve');
      await events([consent('veli-1', false)]);
      expect(await queue(gw), isEmpty);
      final m = (await list()).single;
      expect(m['status'], 'cancelled');
      expect(m['failureReason'], 'consent_withdrawn');
    });

    test('taslaktan sonra rıza geri çekilirse onaylanamaz', () async {
      await events([consent('veli-1', false)]);
      final (s, b) = await hub.api.call(
          'POST', '/api/v1/classes/$classId/sms/$smsId/approve',
          token: teacher);
      expect(s, 409);
      expect((b['error']! as Map)['code'], 'no_consent');
    });

    test('iptal edilen mesaj onaylanamaz ve gönderilmez', () async {
      expect((await action(smsId, 'cancel'))['status'], 'cancelled');
      final (s, _) = await hub.api.call(
          'POST', '/api/v1/classes/$classId/sms/$smsId/approve',
          token: teacher);
      expect(s, 409);
      expect(await queue(gw), isEmpty);
    });

    test('kira: başka gateway alamaz, süre dolunca yeniden verilir', () async {
      await action(smsId, 'approve');
      final gw2 = await pairGateway('Yedek telefon');
      expect(await queue(gw), hasLength(1));
      expect(await queue(gw2), isEmpty);
      now = now.add(const Duration(minutes: 6));
      expect((await queue(gw2)).single['id'], smsId);
      // Artık gw'nin bildirimi kabul edilmez.
      final (s, _) = await hub.api.call(
          'POST', '/api/v1/gateway/sms/$smsId/status',
          token: gw, body: {'status': 'sent'});
      expect(s, 409);
    });

    test('gönderildi bildirimi; tekrar bildirim sessizce kabul', () async {
      await action(smsId, 'approve');
      await queue(gw);
      for (var i = 0; i < 2; i++) {
        await ok('POST', '/api/v1/gateway/sms/$smsId/status',
            token: gw, body: {'status': 'sent'});
      }
      expect((await list()).single['status'], 'sent');
      expect(await queue(gw), isEmpty);
    });

    test('hata bildirimi ve yeniden deneme', () async {
      await action(smsId, 'approve');
      await queue(gw);
      await ok('POST', '/api/v1/gateway/sms/$smsId/status',
          token: gw, body: {'status': 'failed', 'reason': 'no_service'});
      var m = (await list()).single;
      expect(m['status'], 'failed');
      expect(m['failureReason'], 'no_service');
      expect(await queue(gw), isEmpty);
      m = await action(smsId, 'retry');
      expect(m['status'], 'pending');
      expect(await queue(gw), hasLength(1));
    });

    test('veli roster\'dan çıkarsa onaylı mesaj durur', () async {
      await action(smsId, 'approve');
      await ok('DELETE', '/api/v1/classes/$classId/members/veli-1',
          token: teacher);
      expect(await queue(gw), isEmpty);
      expect((await list()).single['failureReason'], 'not_in_roster');
    });

    test('kuyruk hub yeniden başlayınca korunur', () async {
      await action(smsId, 'approve');
      await hub.stop();
      await hub.start(clock: () => now);
      expect((await queue(gw)).single['id'], smsId);
    });
  });

  group('gateway kimliği (ADR-041)', () {
    test('kod tek kullanımlık ve süreli', () async {
      final code = hub.runtime.sms.issuePairingCode().code;
      await ok('POST', '/api/v1/gateway/pair',
          body: {'code': code}, expect: 201);
      final (s, _) = await hub.api
          .call('POST', '/api/v1/gateway/pair', body: {'code': code});
      expect(s, 400);

      final c2 = hub.runtime.sms.issuePairingCode().code;
      now = now.add(gatewayPairingLifetime);
      final (s2, _) = await hub.api
          .call('POST', '/api/v1/gateway/pair', body: {'code': c2});
      expect(s2, 400);
    });

    test('yeni kod eskisini geçersiz kılar', () async {
      final old = hub.runtime.sms.issuePairingCode().code;
      hub.runtime.sms.issuePairingCode();
      final (s, _) = await hub.api
          .call('POST', '/api/v1/gateway/pair', body: {'code': old});
      expect(s, 400);
    });

    test('hatalı denemeler sınırlanır', () async {
      hub.runtime.sms.issuePairingCode();
      var last = 0;
      for (var i = 0; i < 6; i++) {
        (last, _) = await hub.api
            .call('POST', '/api/v1/gateway/pair', body: {'code': '00000000'});
      }
      expect(last, 429);
    });

    test('gateway ve hesap belirteçleri birbirinin uçlarını açamaz', () async {
      final gw = await pairGateway();
      final (s1, _) = await hub.api.call('GET', '/api/v1/classes', token: gw);
      expect(s1, 401);
      final (s2, _) = await hub.api.sealed('/api/v1/me/sync', token: gw);
      expect(s2, 401);
      final (s3, _) =
          await hub.api.sealed('/api/v1/gateway/queue', token: teacher);
      expect(s3, 401);
      final (s4, _) = await hub.api.call('POST', '/api/v1/gateway/sms/x/status',
          token: teacher, body: {'status': 'sent'});
      expect(s4, 401);
    });

    test('admin gateway\'i silince belirteç geçersiz olur', () async {
      final gw = await pairGateway('Okul telefonu');
      final admin = await hub.api.login('mudur', 'admin-sifresi', '9876');
      final list = await ok('GET', '/api/v1/admin/gateways', token: admin);
      final g = (list['gateways']! as List).single as Map<String, Object?>;
      expect(g['name'], 'Okul telefonu');
      await ok('DELETE', '/api/v1/admin/gateways/${g['id']}', token: admin);
      final (s, _) = await hub.api.sealed('/api/v1/gateway/queue', token: gw);
      expect(s, 401);
    });
  });

  test('Adım 8 öncesi durum dosyası açılır', () {
    final state = HubState.fromJson({
      'hubId': 'hub-1',
      'schoolName': 'Okul',
      'accounts': <Object?>[],
      'sessions': <Object?>[],
      'classes': <Object?>[],
      'rosters': <String, Object?>{},
      'invites': <Object?>[],
    });
    expect(state.contacts, isEmpty);
    expect(state.smsQueue, isEmpty);
    expect(state.gateways, isEmpty);
  });

  test('varsayılan dönem Türkiye okul takvimine göre', () {
    final t1 = defaultTermFor(DateTime.utc(2026, 12, 18));
    expect(
        [formatDay(t1.start), formatDay(t1.end)], ['2026-09-01', '2027-01-31']);
    final t2 = defaultTermFor(DateTime.utc(2027, 1, 10));
    expect(formatDay(t2.start), '2026-09-01');
    final t3 = defaultTermFor(DateTime.utc(2027, 3, 1));
    expect(
        [formatDay(t3.start), formatDay(t3.end)], ['2027-02-01', '2027-08-31']);
  });
}

void expectStatus(int actual, int expected, Object? body) =>
    expect(actual, expected, reason: '$body');
