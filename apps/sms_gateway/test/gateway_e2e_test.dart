/// Gateway uygulamasının saf Dart katmanı, gerçek bir hub'a karşı
/// (Adım 8, ADR-041): eşleşme, şifreli kuyruk, gönderim ve durum bildirimi.
library;

import 'dart:convert';
import 'dart:io';

import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_hub/hub.dart' hide GatewayPairingCode;
import 'package:lumen_sms_gateway/src/gateway_engine.dart';
import 'package:lumen_sms_gateway/src/hub/gateway_client.dart';
import 'package:lumen_sms_gateway/src/hub/gateway_pairing.dart';
import 'package:lumen_sms_gateway/src/sms/sms_sender.dart';
import 'package:lumen_sms_gateway/src/storage/gateway_store.dart';
import 'package:flutter_test/flutter_test.dart';

const _passphrase = 'test-anahtar-deposu-parolasi';

class FakeSender implements SmsSender {
  FakeSender({this.outcome = const SendOutcome.sent(), this.permitted = true});

  SendOutcome outcome;
  bool permitted;
  final sent = <(String, String)>[];

  @override
  Future<bool> hasPermission() async => permitted;
  @override
  Future<bool> requestPermission() async => permitted = true;
  @override
  Future<SendOutcome> send(String phone, String text) async {
    sent.add((phone, text));
    return outcome;
  }
}

void main() {
  late Directory dir;
  late HubRuntime runtime;
  late HubServers servers;
  late String classId;
  late String smsId;

  String qr(String code, {Map<String, Object?> extra = const {}}) =>
      jsonEncode({
        ...runtime.info.pairingPayload(
          addresses: const [],
          httpsPort: servers.https.port,
          httpPort: servers.http.port,
        ),
        'kind': 'gateway',
        'code': code,
        ...extra,
      });

  Future<GatewayConfig> pair() => pairGateway(
    GatewayPairingCode.parse(qr(runtime.sms.issuePairingCode().code)),
    deviceName: 'Test telefonu',
  );

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('lumen-gw-');
    final paths = HubPaths(Directory('${dir.path}/hub-data'));
    await setupHub(
      paths: paths,
      schoolName: 'Deneme Okulu',
      adminUsername: 'mudur',
      adminDisplayName: 'Müdür',
      adminPassword: 'admin-sifresi',
      adminPin: '9876',
      passphrase: _passphrase,
      kdfParams: KdfParams.testing,
    );
    runtime = await HubRuntime.open(
      paths,
      _passphrase,
      kdfParams: KdfParams.testing,
    );
    servers = await startHub(
      runtime,
      address: InternetAddress.loopbackIPv4,
      httpsPort: 0,
      httpPort: 0,
      certificateAddresses: [InternetAddress.loopbackIPv4],
    );

    // Öğretmen: öğrenci, SMS velisi, rıza, numara, taslak, onay.
    final s = runtime.service;
    final teacher = await s.createTeacher(
      username: 'ayse',
      displayName: 'Ayşe Öğretmen',
      password: 'ogretmen-sifre',
      pin: '1234',
    );
    classId = (await s.createClass('3-A', [teacher.id])).id;
    await s.addMember(classId, {
      'id': 'ogr-1',
      'role': 'student',
      'displayName': 'Ali Kaya',
    });
    await s.addMember(classId, {
      'id': 'veli-1',
      'role': 'guardian',
      'displayName': 'Ayşe Kaya',
      'contactMode': 'sms',
      'linkedStudentIds': ['ogr-1'],
    });
    await s.appendEvents(classId, [
      EventWriter(deviceId: 'tel').create(EventTypes.consent, {
        'studentId': 'ogr-1',
        'guardianId': 'veli-1',
        'granted': true,
      }),
    ]);
    await runtime.sms.setPhone(teacher, classId, 'veli-1', '0532 123 45 67');
    final drafts = await runtime.sms.createDrafts(teacher, classId, ['ogr-1']);
    smsId = ((drafts['created']! as List).single as Map)['id']! as String;
    await runtime.sms.approve(teacher, classId, smsId);
  });

  tearDown(() async {
    await servers.close();
    await dir.delete(recursive: true);
  });

  SmsStatus hubStatus() => runtime.service.state.smsById(smsId)!.draft.status;

  test('QR: cihaz eşleşme QR\'ı veya bozuk kod gateway kodu sayılmaz', () {
    final device = jsonEncode(
      runtime.info.pairingPayload(
        addresses: const [],
        httpsPort: servers.https.port,
        httpPort: servers.http.port,
      ),
    );
    for (final text in [device, qr('123'), 'merhaba']) {
      expect(
        () => GatewayPairingCode.parse(text),
        throwsA(
          isA<PairingError>().having(
            (e) => e.problem,
            'problem',
            PairingProblem.invalidCode,
          ),
        ),
      );
    }
  });

  test('eşleş → kuyruğu al → gönder → hub "gönderildi" görür', () async {
    final config = await pair();
    expect(config.schoolName, 'Deneme Okulu');
    expect(runtime.sms.gateways().single.name, 'Test telefonu');

    final sender = FakeSender();
    final store = MemoryGatewayStore();
    final engine = GatewayEngine(
      client: GatewayClient.fromConfig(config),
      sender: sender,
      store: store,
    );
    final r = await engine.runOnce();
    expect(r.state, CycleState.ok);
    expect(r.sent, 1);
    expect(sender.sent.single.$1, '+905321234567');
    expect(sender.sent.single.$2, startsWith('Ali Kaya için dönem bilgisi'));
    expect(hubStatus(), SmsStatus.sent);
    expect(store.log.single.maskedPhone, '+90 5** *** **67');
    expect(store.log.single.reported, isTrue);
    expect('${store.log.single.toJson()}', isNot(contains('5321234567')));

    // İkinci tur: gönderilecek bir şey yok.
    expect((await engine.runOnce()).sent, 0);
    expect(sender.sent, hasLength(1));
  });

  test('gönderim hatası nedeniyle bildirilir', () async {
    final engine = GatewayEngine(
      client: GatewayClient.fromConfig(await pair()),
      sender: FakeSender(outcome: const SendOutcome.failed('no_service')),
      store: MemoryGatewayStore(),
    );
    expect((await engine.runOnce()).failed, 1);
    final d = runtime.service.state.smsById(smsId)!.draft;
    expect(d.status, SmsStatus.failed);
    expect(d.failureReason, 'no_service');
  });

  test('izin yoksa hiçbir şey gönderilmez ve kira alınmaz', () async {
    final sender = FakeSender(permitted: false);
    final engine = GatewayEngine(
      client: GatewayClient.fromConfig(await pair()),
      sender: sender,
      store: MemoryGatewayStore(),
    );
    expect((await engine.runOnce()).state, CycleState.noPermission);
    expect(sender.sent, isEmpty);
    expect(runtime.service.state.smsById(smsId)!.leaseUntil, isNull);
  });

  test('parmak izi tutmazsa eşleşme durur', () async {
    final code = GatewayPairingCode.parse(
      qr(
        runtime.sms.issuePairingCode().code,
        extra: {'caFingerprint': 'sha256:${List.filled(32, 'AB').join(':')}'},
      ),
    );
    await expectLater(
      pairGateway(code, deviceName: 'x'),
      throwsA(
        isA<PairingError>().having(
          (e) => e.problem,
          'problem',
          PairingProblem.fingerprintMismatch,
        ),
      ),
    );
    expect(runtime.sms.gateways(), isEmpty);
  });

  test('kullanılmış kod reddedilir', () async {
    final code = GatewayPairingCode.parse(
      qr(runtime.sms.issuePairingCode().code),
    );
    await pairGateway(code, deviceName: 'a');
    await expectLater(
      pairGateway(code, deviceName: 'b'),
      throwsA(
        isA<PairingError>().having(
          (e) => e.problem,
          'problem',
          PairingProblem.rejected,
        ),
      ),
    );
  });

  test('hub gateway\'i silerse döngü "eşleşme yok" der', () async {
    final config = await pair();
    await runtime.sms.removeGateway(config.gatewayId);
    final engine = GatewayEngine(
      client: GatewayClient.fromConfig(config),
      sender: FakeSender(),
      store: MemoryGatewayStore(),
    );
    expect((await engine.runOnce()).state, CycleState.unauthorized);
  });
}
