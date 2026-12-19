/// Hub eşleşmesi (ADR-009).
///
/// 1. Hub ekranındaki QR (veya elle girilen adres + parmak izi) okunur.
/// 2. CA sertifikası düz HTTP'den indirilir. Bu kanal güvenli değildir;
///    bu yüzden 3. adım şarttır.
/// 3. İndirilen CA'nın SHA-256 parmak izi QR'dakiyle karşılaştırılır.
///    Tutmazsa eşleşme reddedilir: araya giren biri sahte CA vermiş olabilir.
/// 4. Bundan sonra hub'a yalnızca bu CA ile HTTPS üzerinden bağlanılır ve
///    roster imza anahtarı `/hub-info`'dan alınır.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';

import '../storage/local_store.dart';
import 'hub_client.dart';

const defaultHttpsPort = 8443;
const defaultHttpPort = 8080;

enum PairingProblem { invalidCode, unreachable, fingerprintMismatch }

class PairingError implements Exception {
  PairingError(this.problem, [this.detail]);
  final PairingProblem problem;
  final Object? detail;
  @override
  String toString() => 'PairingError($problem, $detail)';
}

/// Eşleşme için gereken bilgi: QR'dan veya elle.
class PairingCode {
  const PairingCode({
    required this.url,
    required this.caUrl,
    required this.caFingerprint,
    this.schoolName,
  });

  /// Hub'ın QR içeriği (`lumen_hub pairing` çıktısı).
  factory PairingCode.parse(String text) {
    try {
      final j = jsonDecode(text);
      if (j is! Map<String, Object?> || j['v'] != 1) {
        throw const FormatException('sürüm');
      }
      final url = Uri.parse(j['url']! as String);
      final caUrl = Uri.parse(j['caUrl']! as String);
      if (url.scheme != 'https' || caUrl.scheme != 'http' || url.host.isEmpty) {
        throw const FormatException('adres');
      }
      return PairingCode(
        url: Uri(scheme: 'https', host: url.host, port: url.port),
        caUrl: caUrl,
        caFingerprint: normalizeFingerprint(j['caFingerprint']! as String),
        schoolName: j['school'] as String?,
      );
    } on PairingError {
      rethrow;
    } catch (e) {
      throw PairingError(PairingProblem.invalidCode, e);
    }
  }

  /// Elle giriş: `192.168.1.20` veya `192.168.1.20:8443` ve parmak izi.
  factory PairingCode.manual(String address, String fingerprint) {
    final a = address.trim();
    final parsed = Uri.tryParse('https://$a');
    if (a.isEmpty || parsed == null || parsed.host.isEmpty || a.contains('/')) {
      throw PairingError(PairingProblem.invalidCode, 'adres');
    }
    final port = parsed.hasPort ? parsed.port : defaultHttpsPort;
    return PairingCode(
      url: Uri(scheme: 'https', host: parsed.host, port: port),
      caUrl: Uri(
        scheme: 'http',
        host: parsed.host,
        port: defaultHttpPort,
        path: '/ca.pem',
      ),
      caFingerprint: normalizeFingerprint(fingerprint),
    );
  }

  final Uri url;
  final Uri caUrl;
  final String caFingerprint;
  final String? schoolName;
}

/// `sha256:AB:CD:…` biçimine getirir. Boşluk, iki nokta ve harf büyüklüğü
/// önemsizdir; "sha256:" öneki isteğe bağlıdır. Geçersizse [PairingError].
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

/// Eşleşmeyi yapar ve kaydedilecek [HubPairing]'i döndürür.
Future<HubPairing> pairWithHub(
  PairingCode code, {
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

  final client = HubClient(code.url, caPem: caPem, timeout: timeout);
  try {
    final info = await client.hubInfo();
    // Hub'ın kendi bildirdiği parmak izi de aynı olmalı (tutarlılık denetimi).
    if (info['caFingerprint'] != code.caFingerprint) {
      throw PairingError(PairingProblem.fingerprintMismatch, 'hub-info');
    }
    return HubPairing(
      hubId: info['hubId']! as String,
      schoolName: info['schoolName']! as String,
      url: code.url,
      caPem: caPem,
      caFingerprint: code.caFingerprint,
      rosterPublicKey: info['rosterPublicKey']! as String,
      rosterKeyId: info['rosterKeyId']! as String,
      syncPublicKey: info['syncPublicKey'] as String?,
    );
  } on HubUnreachable catch (e) {
    throw PairingError(PairingProblem.unreachable, e);
  } on HubApiError catch (e) {
    throw PairingError(PairingProblem.unreachable, e);
  } finally {
    client.close();
  }
}

Future<String> _download(Uri url, Duration timeout) async {
  final http = HttpClient()..connectionTimeout = timeout;
  try {
    final req = await http.getUrl(url).timeout(timeout);
    final res = await req.close().timeout(timeout);
    if (res.statusCode != 200) {
      throw PairingError(PairingProblem.unreachable, 'HTTP ${res.statusCode}');
    }
    // CA PEM küçük bir dosyadır; sınırsız okumaya karşı 64 KiB sınırı.
    final bytes = <int>[];
    await for (final chunk in res.timeout(timeout)) {
      bytes.addAll(chunk);
      if (bytes.length > 64 * 1024) {
        throw PairingError(PairingProblem.invalidCode, 'CA çok büyük');
      }
    }
    return utf8.decode(bytes);
  } on PairingError {
    rethrow;
  } catch (e) {
    throw PairingError(PairingProblem.unreachable, e);
  } finally {
    http.close(force: true);
  }
}
