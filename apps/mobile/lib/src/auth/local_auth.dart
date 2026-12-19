/// Çevrimdışı PIN (ADR-015): Argon2id özeti, 5 hatalı denemede 5 dakika kilit.
/// Sayaç ve kilit şifreli veritabanında durur; uygulamayı kapatıp açmak
/// kilidi kaldırmaz.
library;

import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

import '../storage/local_store.dart';

const pinLockThreshold = 5;
const pinLockDuration = Duration(minutes: 5);

class PinParams {
  const PinParams(this.memory, this.iterations);

  /// OWASP önerisi: 19 MiB, 2 tur.
  static const production = PinParams(19456, 2);

  /// Yalnızca testler.
  static const testing = PinParams(64, 1);

  final int memory;
  final int iterations;
}

/// PIN biçim kuralı: 4–6 rakam (hub ile aynı).
bool isValidPin(String pin) => RegExp(r'^\d{4,6}$').hasMatch(pin);

/// `argon2id$m$t$p$tuz$özet` (hub'daki biçimle aynı).
Future<String> hashPin(String pin, {PinParams params = PinParams.production}) {
  final rnd = Random.secure();
  final salt = List.generate(16, (_) => rnd.nextInt(256));
  return Isolate.run(() async {
    final hash = await _derive(pin, salt, params.memory, params.iterations);
    return 'argon2id\$${params.memory}\$${params.iterations}\$1'
        '\$${base64Encode(salt)}\$${base64Encode(hash)}';
  });
}

Future<bool> verifyPin(String pin, String encoded) {
  final parts = encoded.split(r'$');
  if (parts.length != 6 || parts[0] != 'argon2id') return Future.value(false);
  final m = int.parse(parts[1]);
  final t = int.parse(parts[2]);
  final salt = base64Decode(parts[4]);
  final expected = base64Decode(parts[5]);
  return Isolate.run(() async {
    final actual = await _derive(pin, salt, m, t);
    if (actual.length != expected.length) return false;
    var diff = 0;
    for (var i = 0; i < actual.length; i++) {
      diff |= actual[i] ^ expected[i];
    }
    return diff == 0;
  });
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

class LocalAuth {
  LocalAuth(this._store, {DateTime Function()? clock})
    : _clock = clock ?? (() => DateTime.now().toUtc());

  final LocalStore _store;
  final DateTime Function() _clock;

  /// PIN'i denetler; sayaç ve kilidi kalıcı olarak günceller.
  Future<PinResult> check(String accountId, String pin) async {
    final a = _store.account(accountId);
    if (a == null) return PinWrong(0);
    final now = _clock();
    final locked = a.lockedUntil;
    if (locked != null && now.isBefore(locked)) return PinLocked(locked);

    if (await verifyPin(pin, a.pinHash)) {
      a
        ..failedAttempts = 0
        ..lockedUntil = null;
      _store.saveAccount(a);
      return PinOk();
    }
    a.failedAttempts++;
    if (a.failedAttempts >= pinLockThreshold) {
      a
        ..failedAttempts = 0
        ..lockedUntil = now.add(pinLockDuration);
      _store.saveAccount(a);
      return PinLocked(a.lockedUntil!);
    }
    _store.saveAccount(a);
    return PinWrong(pinLockThreshold - a.failedAttempts);
  }
}
