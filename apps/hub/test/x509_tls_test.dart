import 'dart:convert';
import 'dart:io';

import 'package:lumen_hub/src/pki/der.dart';
import 'package:lumen_hub/src/pki/local_ca.dart';
import 'package:lumen_hub/src/pki/x509_builder.dart';
import 'package:test/test.dart';

/// Bizim CA'mızın düzenlediği sertifikayla gerçek bir TLS sunucusu açar.
Future<HttpServer> startTlsServer(LocalCa ca, EcKeyPair serverKey) async {
  final cert = ca.issueServerCert(
    serverKey: serverKey,
    ipAddresses: [InternetAddress.loopbackIPv4],
  );
  final context = SecurityContext(withTrustedRoots: false)
    ..useCertificateChainBytes(utf8.encode(cert.pem + ca.cert.pem))
    ..usePrivateKeyBytes(utf8.encode(serverKey.privateKeyPem()));
  final server = await HttpServer.bindSecure(
    InternetAddress.loopbackIPv4,
    0,
    context,
  );
  server.listen((req) {
    req.response
      ..write('merhaba')
      ..close();
  });
  return server;
}

HttpClient clientTrusting(LocalCa ca) => HttpClient(
      context: SecurityContext(withTrustedRoots: false)
        ..setTrustedCertificatesBytes(utf8.encode(ca.cert.pem)),
    );

void main() {
  late LocalCa ca;
  late EcKeyPair serverKey;
  late HttpServer server;

  setUpAll(() async {
    ca = LocalCa.create(schoolName: 'Deneme Okulu');
    serverKey = EcKeyPair.generate();
    server = await startTlsServer(ca, serverKey);
  });

  tearDownAll(() => server.close(force: true));

  test(
      'yalnızca bizim CA\'ya güvenen istemci 127.0.0.1\'e HTTPS ile bağlanır '
      '(IP SAN ve zincir doğru)', () async {
    final client = clientTrusting(ca);
    final req = await client.getUrl(
      Uri.parse('https://127.0.0.1:${server.port}/'),
    );
    final res = await req.close();
    expect(await res.transform(utf8.decoder).join(), 'merhaba');
    client.close();
  });

  test('localhost adıyla da bağlanır (DNS SAN)', () async {
    final client = clientTrusting(ca);
    final res = await (await client.getUrl(
      Uri.parse('https://localhost:${server.port}/'),
    ))
        .close();
    expect(res.statusCode, 200);
    client.close();
  });

  test('başka bir CA\'ya güvenen istemci el sıkışmasında reddedilir', () async {
    final other = LocalCa.create(schoolName: 'Başka Okul');
    final client = clientTrusting(other);
    await expectLater(
      client
          .getUrl(Uri.parse('https://127.0.0.1:${server.port}/'))
          .then((r) => r.close()),
      throwsA(isA<HandshakeException>()),
    );
    client.close();
  });

  test('anahtar 32 baytlık skalerden aynen geri yüklenir', () {
    final restored = EcKeyPair.fromPrivateBytes(serverKey.privateBytes);
    expect(restored.publicBytes, serverKey.publicBytes);
  });

  test('parmak izi biçimi', () {
    expect(
      ca.fingerprint,
      matches(RegExp(r'^sha256:([0-9A-F]{2}:){31}[0-9A-F]{2}$')),
    );
  });

  test('yenileme kararı: süre azaldıysa veya IP değiştiyse', () {
    final now = DateTime.utc(2026, 12, 19);
    final meta = ServerCertMeta(
      notAfter: now.add(const Duration(days: 200)),
      ipAddresses: const ['127.0.0.1', '192.168.1.20'],
    );
    final same = [
      InternetAddress('127.0.0.1'),
      InternetAddress('192.168.1.20')
    ];
    expect(meta.needsRenewal(same, now), isFalse);
    expect(meta.needsRenewal(same, now.add(const Duration(days: 180))), isTrue);
    expect(
      meta.needsRenewal([InternetAddress('10.0.0.5')], now),
      isTrue,
      reason: 'yeni IP',
    );
  });

  test('DER yardımcıları', () {
    expect(derSmallInteger(0), [0x02, 0x01, 0x00]);
    expect(derSmallInteger(128), [0x02, 0x02, 0x00, 0x80]);
    expect(derOid('1.2.840.10045.2.1'), [
      0x06, 0x07, 0x2a, 0x86, 0x48, 0xce, 0x3d, 0x02, 0x01, //
    ]);
    expect(derNamedBits(0x06), [0x03, 0x02, 0x01, 0x06]);
    expect(derNamedBits(0x80), [0x03, 0x02, 0x07, 0x80]);
    expect(derTlv(0x04, List.filled(200, 0)).sublist(0, 3), [0x04, 0x81, 200]);
    expect(fromPem(toPem('X', [1, 2, 3])), [1, 2, 3]);
  });

  test('openssl varsa zinciri ve SAN\'ı bağımsız olarak doğrular', () async {
    final openssl = _findOpenssl();
    if (openssl == null) {
      markTestSkipped('openssl bulunamadı');
      return;
    }
    final dir = await Directory.systemTemp.createTemp('lumen-x509-');
    try {
      final caFile = File('${dir.path}/ca.pem')..writeAsStringSync(ca.cert.pem);
      final leaf = ca.issueServerCert(
        serverKey: serverKey,
        ipAddresses: [InternetAddress('192.168.1.20')],
      );
      final leafFile = File('${dir.path}/leaf.pem')
        ..writeAsStringSync(leaf.pem);
      final verify = await Process.run(openssl, [
        'verify',
        '-CAfile',
        caFile.path,
        '-verify_ip',
        '192.168.1.20',
        '-purpose',
        'sslserver',
        leafFile.path,
      ]);
      expect(verify.stdout.toString(), contains('OK'),
          reason: '${verify.stderr}');
    } finally {
      await dir.delete(recursive: true);
    }
  });
}

String? _findOpenssl() {
  for (final c in [
    'openssl',
    r'C:\Program Files\Git\usr\bin\openssl.exe',
    r'C:\Program Files\Git\mingw64\bin\openssl.exe',
  ]) {
    try {
      final r = Process.runSync(c, ['version']);
      if (r.exitCode == 0) return c;
    } on ProcessException {
      continue;
    }
  }
  return null;
}
