import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import 'keystore.dart';

/// Şifre ve PIN özetleri: `argon2id$m$t$p$<tuz>$<özet>`.
///
/// Parametreler özetle birlikte saklanır; ileride parametreler güçlendirilse
/// bile eski özetler doğrulanabilir.
Future<String> hashSecret(
  String secret, {
  KdfParams params = KdfParams.production,
}) async {
  final salt = randomBytes(16);
  final key = await params.algorithm().deriveKeyFromPassword(
        password: secret,
        nonce: salt,
      );
  final hash = await key.extractBytes();
  return [
    'argon2id',
    params.memoryKib,
    params.iterations,
    params.parallelism,
    base64.encode(salt),
    base64.encode(hash),
  ].join(r'$');
}

/// Sabit zamanlı karşılaştırmayla doğrular.
Future<bool> verifySecret(String secret, String encoded) async {
  final parts = encoded.split(r'$');
  if (parts.length != 6 || parts[0] != 'argon2id') return false;
  final params = KdfParams(
    memoryKib: int.parse(parts[1]),
    iterations: int.parse(parts[2]),
    parallelism: int.parse(parts[3]),
  );
  final key = await params.algorithm().deriveKeyFromPassword(
        password: secret,
        nonce: base64.decode(parts[4]),
      );
  final actual = await key.extractBytes();
  final expected = base64.decode(parts[5]);
  if (actual.length != expected.length) return false;
  var diff = 0;
  for (var i = 0; i < actual.length; i++) {
    diff |= actual[i] ^ expected[i];
  }
  return diff == 0;
}

/// Davet kodu ve oturum belirteci gibi yüksek entropili ya da kısa ömürlü
/// değerler için anahtarlı özet (HMAC-SHA256, veri anahtarıyla).
Future<String> keyedHash(SecretKey key, String value) async {
  final mac = await Hmac.sha256().calculateMac(
    utf8.encode(value),
    secretKey: key,
  );
  return base64.encode(mac.bytes);
}
