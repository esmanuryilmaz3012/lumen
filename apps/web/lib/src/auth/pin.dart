/// Çevrimdışı PIN (ADR-015 ile aynı kurallar, ADR-030): Argon2id özeti,
/// 5 hatalı denemede 5 dakika kilit. Tarayıcıda isolate olmadığı için özet
/// ana iş parçacığında hesaplanır; arayüz bu sırada bekleme göstergesi açar.
library;

import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

const pinLockThreshold = 5;
const pinLockDuration = Duration(minutes: 5);

class PinParams {
  const PinParams(this.memory, this.iterations);

  /// OWASP önerisi: 19 MiB, 2 tur (mobil ve hub ile aynı).
  static const production = PinParams(19456, 2);

  /// Yalnızca testler.
  static const testing = PinParams(64, 1);

  final int memory;
  final int iterations;
}

/// PIN biçim kuralı: 4–6 rakam (hub ile aynı).
bool isValidPin(String pin) => RegExp(r'^\d{4,6}$').hasMatch(pin);

/// `argon2id$m$t$p$tuz$özet` (hub ve mobildeki biçimle aynı).
Future<String> hashPin(
  String pin, {
  PinParams params = PinParams.production,
}) async {
  final rnd = Random.secure();
  final salt = List.generate(16, (_) => rnd.nextInt(256));
  final hash = await _derive(pin, salt, params.memory, params.iterations);
  return 'argon2id\$${params.memory}\$${params.iterations}\$1'
      '\$${base64Encode(salt)}\$${base64Encode(hash)}';
}

Future<bool> verifyPin(String pin, String encoded) async {
  final parts = encoded.split(r'$');
  if (parts.length != 6 || parts[0] != 'argon2id') return false;
  final m = int.tryParse(parts[1]);
  final t = int.tryParse(parts[2]);
  if (m == null || t == null) return false;
  final actual = await _derive(pin, base64Decode(parts[4]), m, t);
  final expected = base64Decode(parts[5]);
  if (actual.length != expected.length) return false;
  var diff = 0;
  for (var i = 0; i < actual.length; i++) {
    diff |= actual[i] ^ expected[i];
  }
  return diff == 0;
}

Future<List<int>> _derive(String pin, List<int> salt, int m, int t) async {
  final key = await Argon2id(
    parallelism: 1,
    memory: m,
    iterations: t,
    hashLength: 32,
  ).deriveKey(secretKey: SecretKey(utf8.encode(pin)), nonce: salt);
  return key.extractBytes();
}

sealed class PinResult {}

class PinOk extends PinResult {}

class PinWrong extends PinResult {
  PinWrong(this.attemptsLeft);
  final int attemptsLeft;
}

class PinLocked extends PinResult {
  PinLocked(this.until);
  final DateTime until;
}
