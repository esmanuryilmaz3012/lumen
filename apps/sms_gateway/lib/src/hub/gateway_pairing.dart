/// Gateway eşleşmesi (ADR-041, ADR-009).
///
/// 1. Hub terminalindeki "gateway" QR'ı okunur: adres, CA adresi, CA parmak
///    izi ve tek kullanımlık kod.
/// 2. CA sertifikası düz HTTP'den indirilir; SHA-256 parmak izi QR'dakiyle
///    karşılaştırılır. Tutmazsa eşleşme durur (araya biri girmiş olabilir).
/// 3. Bundan sonra hub'a yalnızca bu CA'ya güvenen HTTPS ile bağlanılır ve
///    kodla gateway belirteci alınır.
///
/// Mobil uygulamanın eşleşme kodu E'nin alanında olduğu için kopyalanmadı;
/// gateway'e yetecek küçük bir uygulama burada yazıldı.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';

import 'gateway_client.dart';

const defaultHttpsPort = 8443;
const defaultHttpPort = 8080;

enum PairingProblem {
  invalidCode,
  unreachable,
  fingerprintMismatch,
  rejected,
  tooManyAttempts,
}

class PairingError implements Exception {
  PairingError(this.problem, [this.detail]);

  final PairingProblem problem;
  final Object? detail;

  @override
  String toString() => 'PairingError($problem, $detail)';
}

/// Eşleşme bilgisi: hub terminalindeki QR'dan veya elle.
class GatewayPairingCode {
  const GatewayPairingCode({
    required this.url,
    required this.caUrl,
    required this.caFingerprint,
    required this.code,
    this.schoolName,
  });

  /// QR içeriği: cihaz eşleşme QR'ı + `kind: "gateway"` + `code`.
  factory GatewayPairingCode.parse(String text) {
    try {
      final j = jsonDecode(text);
      if (j is! Map<String, Object?> || j['v'] != 1 || j['kind'] != 'gateway') {
        throw const FormatException('gateway kodu değil');
      }
      final url = Uri.parse(j['url']! as String);
      final caUrl = Uri.parse(j['caUrl']! as String);
      if (url.scheme != 'https' || caUrl.scheme != 'http' || url.host.isEmpty) {
        throw const FormatException('adres');
      }
      return GatewayPairingCode(
        url: Uri(scheme: 'https', host: url.host, port: url.port),
        caUrl: caUrl,
        caFingerprint: normalizeFingerprint(j['caFingerprint']! as String),
        code: _code(j['code']! as String),
        schoolName: j['school'] as String?,
      );
    } on PairingError {
      rethrow;
    } catch (e) {
      throw PairingError(PairingProblem.invalidCode, e);
    }
  }

  /// Elle giriş: `192.168.1.20` veya `192.168.1.20:8443`, parmak izi ve kod.
  factory GatewayPairingCode.manual(
    String address,
    String fingerprint,
    String code,
  ) {
    final a = address.trim();
    final parsed = Uri.tryParse('https://$a');
    if (a.isEmpty || parsed == null || parsed.host.isEmpty || a.contains('/')) {
      throw PairingError(PairingProblem.invalidCode, 'adres');
    }
    return GatewayPairingCode(
      url: Uri(
        scheme: 'https',
        host: parsed.host,
        port: parsed.hasPort ? parsed.port : defaultHttpsPort,
      ),
      caUrl: Uri(
        scheme: 'http',
        host: parsed.host,
        port: defaultHttpPort,
        path: '/ca.pem',
      ),
      caFingerprint: normalizeFingerprint(fingerprint),
      code: _code(code),
    );
  }

  final Uri url;
  final Uri caUrl;
  final String caFingerprint;
  final String code;
  final String? schoolName;
}

String _code(String raw) {
  final c = raw.replaceAll(RegExp(r'\s'), '');
  if (!RegExp(r'^\d{8}$').hasMatch(c)) {
    throw PairingError(PairingProblem.invalidCode, 'kod');
  }
  return c;
}

/// `sha256:AB:CD:…` biçimine getirir; geçersizse [PairingError].
String normalizeFingerprint(String input) {
  var s = input.trim().toLowerCase();
  if (s.startsWith('sha256:')) s = s.substring(7);
  s = s.replaceAll(RegExp(r'[\s:]'), '');
  if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(s)) {
    throw PairingError(PairingProblem.invalidCode, 'parmak izi');
  }
  final pairs = [
    for (var i = 0; i < 64; i += 2) s.substring(i, i + 2).toUpperCase(),
  ];
  return 'sha256:${pairs.join(':')}';
}

Future<String> pemFingerprint(String pem) async {
  final body = pem
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty && !l.startsWith('-----'))
      .join();
  final hash = await Sha256().hash(base64.decode(body));
  return normalizeFingerprint(
    hash.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join(),
  );
}

/// Eşleşmeyi yapar; kaydedilecek yapılandırmayı döner.
Future<GatewayConfig> pairGateway(
  GatewayPairingCode code, {
  required String deviceName,
  Duration timeout = const Duration(seconds: 8),
}) async {
  final caPem = await _download(code.caUrl, timeout);
  if (!caPem.contains('-----BEGIN CERTIFICATE-----')) {
    throw PairingError(PairingProblem.fingerprintMismatch, 'PEM değil');
  }
  final String actual;
  try {
    actual = await pemFingerprint(caPem);
  } catch (e) {
    throw PairingError(PairingProblem.fingerprintMismatch, e);
  }
  if (actual != code.caFingerprint) {
    throw PairingError(PairingProblem.fingerprintMismatch, actual);
  }

  final client = GatewayClient(code.url, caPem: caPem, timeout: timeout);
  try {
    final info = await client.hubInfo();
    if (info['caFingerprint'] != code.caFingerprint) {
      throw PairingError(PairingProblem.fingerprintMismatch, 'hub-info');
    }
    final grant = await client.pair(code.code, deviceName);
    return GatewayConfig(
      hubUrl: code.url,
      caPem: caPem,
      hubId: info['hubId']! as String,
      schoolName: info['schoolName']! as String,
      gatewayId: grant.gatewayId,
      token: grant.token,
    );
  } on GatewayHttpError catch (e) {
    throw PairingError(switch (e.status) {
      429 => PairingProblem.tooManyAttempts,
      400 => PairingProblem.rejected,
      _ => PairingProblem.unreachable,
    }, e);
  } on PairingError {
    rethrow;
  } catch (e) {
    throw PairingError(PairingProblem.unreachable, e);
  } finally {
    client.close();
  }
}

Future<String> _download(Uri url, Duration timeout) async {
  final client = HttpClient()..connectionTimeout = timeout;
  try {
    final req = await client.getUrl(url).timeout(timeout);
    final res = await req.close().timeout(timeout);
    if (res.statusCode != 200) {
      throw PairingError(PairingProblem.unreachable, res.statusCode);
    }
    return await res.transform(utf8.decoder).join().timeout(timeout);
  } on PairingError {
    rethrow;
  } catch (e) {
    throw PairingError(PairingProblem.unreachable, e);
  } finally {
    client.close(force: true);
  }
}
