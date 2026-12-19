/// Uçtan uca LAN eşitlemesi (Adım 5a): gerçek hub + gerçek şifreli veritabanı.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_hub/src/net/mdns_responder.dart';
import 'package:lumen_mobile/src/auth/sign_in.dart';
import 'package:lumen_mobile/src/hub/hub_discovery.dart';
import 'package:lumen_mobile/src/hub/pairing.dart';
import 'package:lumen_mobile/src/storage/local_store.dart';

import 'support.dart';

void main() {
  late HubFixture hub;
  late String classId;
  final devices = <DeviceFixture>[];

  setUp(() async {
    hub = await HubFixture.start();
    classId = await hub.classWithTeacher();
    await hub.addMember(classId, {
      'id': 'ogr-1',
      'role': 'student',
      'displayName': 'Ali',
    });
  });

  tearDown(() async {
    for (final d in devices) {
      await d.dispose();
    }
    devices.clear();
    await hub.dispose();
  });

  /// Eşleşmiş ve öğretmen olarak giriş yapmış bir cihaz.
  Future<(DeviceFixture, LocalAccount)> teacherDevice({
    required int clockMs,
    HubDiscovery? discovery,
  }) async {
    final d = await DeviceFixture.create(
      clock: () => DateTime.fromMillisecondsSinceEpoch(clockMs, isUtc: true),
      discovery: discovery,
    );
    devices.add(d);
    d.store.savePairing(await pairWithHub(hub.code));
    final s = await d.access.teacherLogin('ayse', 'ogretmen-sifre', '1234');
    return (d, s.account);
  }

  Map<String, Object?> attendance(String status) => {
    'studentId': 'ogr-1',
    'date': '2026-12-18',
    'status': status,
  };

  test('§16: iki öğretmen cihazı hub üzerinden birleşir; son HLC kazanır, '
      'hiçbir kayıt kaybolmaz', () async {
    // Saatler hub'ın saatinin ilerisinde: girişte gelen hub olayları HLC'yi
    // belirlemez, B'nin kaydı gerçekten daha sonradır. (Saat hub'ın gerisinde
    // olsaydı iki kayıt aynı HLC'yi alır, eşitliği cihaz id'si bozardı:
    // ADR-003.)
    final base = DateTime.now().toUtc().add(const Duration(hours: 1));
    final (a, ta) = await teacherDevice(clockMs: base.millisecondsSinceEpoch);
    final (b, tb) = await teacherDevice(
      clockMs: base.add(const Duration(minutes: 1)).millisecondsSinceEpoch,
    );

    final ea = await a.access.recordEvent(
      ta,
      classId,
      EventTypes.attendance,
      attendance('present'),
    );
    final eb = await b.access.recordEvent(
      tb,
      classId,
      EventTypes.attendance,
      attendance('absent'),
    );
    expect(a.store.pendingEvents(classId).map((e) => e.id), [ea.id]);

    final ra = await a.access.sync();
    expect(ra.sent, 1);
    expect(a.store.pendingEvents(classId), isEmpty, reason: 'iletildi');

    final rb = await b.access.sync();
    expect(rb.sent, 1);
    await a.access.sync();

    for (final d in [a, b]) {
      final log = d.store.eventLog(classId);
      expect(log.contains(ea.id) && log.contains(eb.id), isTrue);
      expect(
        AttendanceView.fromLog(log).statusOf('ogr-1', '2026-12-18'),
        AttendanceStatus.absent,
        reason: 'B\'nin HLC\'si büyük',
      );
      expect(d.store.lastSyncPath, SyncPath.lan);
    }
  });

  test(
    'giriş hub\'daki olayları da indirir; tekrar eşitleme yinelemez',
    () async {
      final w = EventWriter(deviceId: 'web');
      final e = w.create(EventTypes.attendance, attendance('absent'));
      await hub.runtime.service.appendEvents(classId, [e]);
      final (d, _) = await teacherDevice(clockMs: 5);
      final log = d.store.eventLog(classId);
      // Hub'ın kendi roster_change olayları da gelir.
      expect(log.contains(e.id), isTrue);
      expect(log.length, hub.runtime.service.lastSeq(classId));
      final seq = d.store.hubSeq(classId);
      expect(seq, greaterThan(0));

      final r = await d.access.sync();
      expect(r.received, 0, reason: 'yalnızca son sıradan sonrası gelir');
      expect(d.store.hubSeq(classId), seq);
    },
  );

  test('çevrimdışıyken sınıftan çıkarılan öğrencinin kaydı reddedilir, '
      'eşitleme kilitlenmez', () async {
    final (d, t) = await teacherDevice(clockMs: 10);
    final stale = await d.access.recordEvent(
      t,
      classId,
      EventTypes.attendance,
      attendance('absent'),
    );
    await hub.runtime.service.removeMember(classId, 'ogr-1');

    final r = await d.access.sync();
    expect(r.rejected.single.id, stale.id);
    expect(d.store.eventLog(classId).contains(stale.id), isFalse);
    expect(d.store.pendingEvents(classId), isEmpty);
    // Sonraki eşitleme sorunsuz.
    expect((await d.access.sync()).rejected, isEmpty);
  });

  test('roster\'da olmayan öğrenci için kayıt cihazda da yazılmaz', () async {
    final (d, t) = await teacherDevice(clockMs: 10);
    await expectLater(
      d.access.recordEvent(t, classId, EventTypes.attendance, {
        'studentId': 'yabanci',
        'date': '2026-12-18',
        'status': 'absent',
      }),
      throwsA(
        isA<SignInError>().having(
          (e) => e.problem,
          'problem',
          SignInProblem.invalidEvent,
        ),
      ),
    );
    expect(d.store.pendingEvents(classId), isEmpty);
  });

  test('Adım 4\'te eşleşmiş cihaz eşitleme anahtarını hub\'dan alır', () async {
    final (d, _) = await teacherDevice(clockMs: 10);
    final p = d.store.pairing!;
    final old = HubPairing.fromJson(p.toJson()..remove('syncPublicKey'));
    d.store.savePairing(old);
    expect(d.store.pairing!.syncPublicKey, isNull);

    final r = await d.access.sync();
    expect(r.reachedHub, isTrue);
    expect(d.store.pairing!.syncPublicKey, p.syncPublicKey);
  });

  test(
    'hub\'ın adresi değişince yerel ağda bulunur ve kimliği doğrulanır',
    () async {
      final port = hub.servers.https.port;
      var asked = 0;
      final (d, _) = await teacherDevice(
        clockMs: 10,
        discovery: () async {
          asked++;
          return [
            // Sahte bir hub aynı adla yanıt verir: kimliği tutmaz, atlanır.
            DiscoveredHub(
              hubId: 'hub-sahte',
              schoolName: 'Sahte',
              fingerprintPrefix: '',
              port: port,
              addresses: const ['127.0.0.1'],
            ),
            DiscoveredHub(
              hubId: hub.runtime.info.hubId,
              schoolName: 'Deneme Okulu',
              fingerprintPrefix: '',
              port: port,
              addresses: const ['127.0.0.1'],
            ),
          ];
        },
      );
      final good = d.store.pairing!;
      // DHCP adresi değiştirmiş gibi: kayıtlı adres artık yanıt vermiyor.
      d.store.savePairing(good.withUrl(Uri.parse('https://127.0.0.1:1')));

      final r = await d.access.sync();
      expect(asked, 1);
      expect(r.relocated, isTrue);
      expect(r.reachedHub, isTrue);
      expect(d.store.pairing!.url, good.url);
    },
  );

  test('bulunan adres sabitlenmiş CA ile doğrulanamazsa kullanılmaz', () async {
    // Başka bir hub (başka CA) aynı kimliği iddia eder.
    final impostor = await HubFixture.start();
    addTearDown(impostor.dispose);
    final (d, _) = await teacherDevice(
      clockMs: 10,
      discovery: () async => [
        DiscoveredHub(
          hubId: hub.runtime.info.hubId,
          schoolName: 'Deneme Okulu',
          fingerprintPrefix: '',
          port: impostor.servers.https.port,
          addresses: const ['127.0.0.1'],
        ),
      ],
    );
    d.store.savePairing(
      d.store.pairing!.withUrl(Uri.parse('https://127.0.0.1:1')),
    );
    await expectLater(
      d.access.sync(),
      throwsA(
        isA<SignInError>().having(
          (e) => e.problem,
          'problem',
          SignInProblem.unreachable,
        ),
      ),
    );
    expect(d.store.pairing!.url.port, 1, reason: 'adres değişmedi');
  });

  test('gerçek UDP: cihaz hub yanıtlayıcısını bulur', () async {
    final responder = (await MdnsResponder.start(
      LumenService.forHub(
        hub.runtime.info,
        port: 8443,
        addresses: [InternetAddress('192.168.50.7')],
      ),
      port: 0,
    ))!;
    addTearDown(responder.close);
    final found = await discoverHubs(
      wait: const Duration(milliseconds: 600),
      target: InternetAddress.loopbackIPv4,
      port: responder.port,
    );
    expect(found.single.hubId, hub.runtime.info.hubId);
    expect(found.single.addresses, ['192.168.50.7']);
    expect(
      found.single.urlFor('192.168.50.7').toString(),
      'https://192.168.50.7:8443',
    );
    expect(found.single.schoolName, 'Deneme Okulu');
  });
}
