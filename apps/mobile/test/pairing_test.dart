import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_mobile/src/hub/pairing.dart';

import 'support.dart';

void main() {
  group('QR ve elle giriş', () {
    const fp =
        'sha256:AB:CD:EF:01:23:45:67:89:AB:CD:EF:01:23:45:67:89:AB:CD:EF:01:23:45:67:89:AB:CD:EF:01:23:45:67:89';

    test('hub QR içeriği çözülür', () {
      final code = PairingCode.parse(
        jsonEncode({
          'v': 1,
          'hubId': 'hub-1',
          'school': 'Deneme',
          'url': 'https://192.168.1.20:8443',
          'addresses': ['192.168.1.20'],
          'caUrl': 'http://192.168.1.20:8080/ca.pem',
          'caFingerprint': fp,
        }),
      );
      expect(code.url.toString(), 'https://192.168.1.20:8443');
      expect(code.caUrl.toString(), 'http://192.168.1.20:8080/ca.pem');
      expect(code.schoolName, 'Deneme');
    });

    test('Lumen olmayan QR reddedilir', () {
      for (final bad in [
        'https://example.com',
        '{"v":2}',
        jsonEncode({
          'v': 1,
          'url': 'http://1.2.3.4:8443',
          'caUrl': 'http://1.2.3.4:8080/ca.pem',
          'caFingerprint': fp,
        }),
      ]) {
        expect(
          () => PairingCode.parse(bad),
          throwsA(
            isA<PairingError>().having(
              (e) => e.problem,
              'problem',
              PairingProblem.invalidCode,
            ),
          ),
          reason: bad,
        );
      }
    });

    test('elle giriş: varsayılan portlar ve esnek parmak izi yazımı', () {
      final code = PairingCode.manual(
        ' 10.0.2.2 ',
        'abcdef0123456789abcdef0123456789 abcdef0123456789abcdef0123456789',
      );
      expect(code.url.toString(), 'https://10.0.2.2:8443');
      expect(code.caUrl.toString(), 'http://10.0.2.2:8080/ca.pem');
      expect(code.caFingerprint, fp);
      expect(
        () => PairingCode.manual('10.0.2.2', 'sha256:AB:CD'),
        throwsA(isA<PairingError>()),
      );
      expect(() => PairingCode.manual('', fp), throwsA(isA<PairingError>()));
    });
  });

  group('gerçek hub ile', () {
    late HubFixture hub;
    setUp(() async => hub = await HubFixture.start());
    tearDown(() => hub.dispose());

    test(
      'eşleşme: CA indirilir, parmak izi tutar, roster anahtarı alınır',
      () async {
        final p = await pairWithHub(hub.code);
        expect(p.hubId, hub.runtime.info.hubId);
        expect(p.schoolName, 'Deneme Okulu');
        expect(p.caFingerprint, hub.runtime.info.caFingerprint);
        expect(p.rosterPublicKey, hub.runtime.info.rosterPublicKey);
      },
    );

    test('parmak izi tutmayan CA reddedilir (araya giren biri)', () async {
      final real = hub.code;
      final fake = PairingCode(
        url: real.url,
        caUrl: real.caUrl,
        caFingerprint: normalizeFingerprint('00' * 32),
      );
      expect(
        () => pairWithHub(fake),
        throwsA(
          isA<PairingError>().having(
            (e) => e.problem,
            'problem',
            PairingProblem.fingerprintMismatch,
          ),
        ),
      );
    });

    test('ulaşılamayan hub', () async {
      // İki adres de kapalı porta gider: makinede 8080'de çalışan başka bir
      // hub (ör. demo) testi etkilemesin.
      final code = PairingCode(
        url: Uri.parse('https://127.0.0.1:1'),
        caUrl: Uri.parse('http://127.0.0.1:1/ca.pem'),
        caFingerprint: normalizeFingerprint('00' * 32),
      );
      expect(
        () => pairWithHub(code, timeout: const Duration(seconds: 2)),
        throwsA(
          isA<PairingError>().having(
            (e) => e.problem,
            'problem',
            PairingProblem.unreachable,
          ),
        ),
      );
    });
  });
}
