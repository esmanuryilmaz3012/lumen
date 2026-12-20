/// Öğretmen ve admin girişi (§3.3): şifre + PIN, kilit, 30 günlük belirteç.
library;

import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import '../crypto/keystore.dart';
import '../crypto/secret_hash.dart';
import '../store/hub_state.dart';

/// Bu kadar ardışık hatalı denemeden sonra hesap kilitlenir (varsayım, ADR-014).
const lockThreshold = 5;
const lockDuration = Duration(minutes: 5);
const tokenLifetime = Duration(days: 30);

/// SMS gateway belirteci (varsayım, ADR-041): okulda sabit duran telefon her
/// ay yeniden eşleşmesin diye uzun; gateway silinince hemen geçersizleşir.
const gatewayTokenLifetime = Duration(days: 365);

sealed class LoginResult {}

class LoginSuccess extends LoginResult {
  LoginSuccess(this.token, this.account, this.expiresAt);

  /// Yalnızca bir kez, yanıtta döner; diskte özeti tutulur.
  final String token;
  final Account account;
  final DateTime expiresAt;
}

class LoginInvalid extends LoginResult {}

class LoginLocked extends LoginResult {
  LoginLocked(this.until);

  final DateTime until;
}

/// Hesap oluşturma kuralları ihlal edildiğinde.
class AccountValidationError implements Exception {
  AccountValidationError(this.message, {this.code = 'invalid_request'});

  final String message;

  /// API hata kodu; kullanıcı adı alınmışsa `username_taken` (409).
  final String code;

  @override
  String toString() => message;
}

final _usernamePattern = RegExp(r'^[a-z0-9._-]{3,32}$');
final _pinPattern = RegExp(r'^\d{4,6}$');

/// Hesap kuralları (varsayım, ADR-014). Her biri sorun yoksa `null`, varsa
/// kullanıcıya gösterilecek mesajı döndürür; CLI girdiyi yazıldığı anda denetler.
String? usernameProblem(String username) =>
    _usernamePattern.hasMatch(username.trim().toLowerCase())
        ? null
        : 'kullanıcı adı 3–32 karakter olmalı; yalnızca a-z, 0-9 ve . _ - '
            '(boşluk ve Türkçe harf olmaz; ör. esmanur.yilmaz)';

String? displayNameProblem(String displayName) =>
    displayName.trim().isEmpty ? 'ad boş olamaz' : null;

String? passwordProblem(String password) =>
    password.length < 8 ? 'şifre en az 8 karakter olmalı' : null;

String? pinProblem(String pin) =>
    _pinPattern.hasMatch(pin) ? null : 'PIN 4–6 rakam olmalı';

class AuthService {
  AuthService(
    this._store,
    this._dataKey, {
    DateTime Function()? clock,
    this.kdfParams = KdfParams.production,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  final HubStateStore _store;
  final SecretKey _dataKey;
  final DateTime Function() _clock;
  final KdfParams kdfParams;

  HubState get _state => _store.state;

  /// Hesap açar. Şifre ≥ 8 karakter, PIN 4–6 rakam (varsayım, ADR-014).
  Future<Account> createAccount({
    required String username,
    required String displayName,
    required AccountRole role,
    required String password,
    required String pin,
    bool persist = true,
  }) async {
    final u = username.trim().toLowerCase();
    final problem = usernameProblem(u) ??
        displayNameProblem(displayName) ??
        passwordProblem(password) ??
        pinProblem(pin);
    if (problem != null) throw AccountValidationError(problem);
    if (_state.accountByUsername(u) != null) {
      throw AccountValidationError(
        'bu kullanıcı adı kullanılıyor',
        code: 'username_taken',
      );
    }
    final account = Account(
      id: 'h-${_hex(randomBytes(6))}',
      username: u,
      displayName: displayName.trim(),
      role: role,
      passwordHash: await hashSecret(password, params: kdfParams),
      pinHash: await hashSecret(pin, params: kdfParams),
    );
    _state.accounts.add(account);
    if (persist) await _store.save();
    return account;
  }

  Future<LoginResult> login(
      String username, String password, String pin) async {
    final now = _clock();
    final account = _state.accountByUsername(username.trim().toLowerCase());
    if (account == null) {
      // Var olmayan hesapta da aynı işi yap: yanıt süresinden hesap varlığı anlaşılmasın.
      await hashSecret(password, params: kdfParams);
      return LoginInvalid();
    }
    final locked = account.lockedUntil;
    if (locked != null && now.isBefore(locked)) return LoginLocked(locked);

    // İkisi de her zaman doğrulanır; hangisinin yanlış olduğu sızmaz.
    final passwordOk = await verifySecret(password, account.passwordHash);
    final pinOk = await verifySecret(pin, account.pinHash);

    if (!(passwordOk && pinOk)) {
      account.failedAttempts++;
      if (account.failedAttempts >= lockThreshold) {
        account
          ..failedAttempts = 0
          ..lockedUntil = now.add(lockDuration);
        await _store.save();
        return LoginLocked(account.lockedUntil!);
      }
      await _store.save();
      return LoginInvalid();
    }

    account
      ..failedAttempts = 0
      ..lockedUntil = null;
    final (token, expiresAt) = await _newSession(accountId: account.id);
    await _store.save();
    return LoginSuccess(token, account, expiresAt);
  }

  /// Yeni oturum açar (kaydetmez); belirteç yalnızca burada düz görünür.
  Future<(String, DateTime)> _newSession({
    String? accountId,
    MemberSubject? member,
    String? gatewayId,
  }) async {
    final now = _clock();
    _state.sessions.removeWhere((s) => !s.expiresAt.isAfter(now));
    final token = base64Url.encode(randomBytes(32)).replaceAll('=', '');
    final expiresAt =
        now.add(gatewayId == null ? tokenLifetime : gatewayTokenLifetime);
    _state.sessions.add(
      Session(
        tokenHash: await keyedHash(_dataKey, token),
        accountId: accountId,
        member: member,
        gatewayId: gatewayId,
        expiresAt: expiresAt,
      ),
    );
    return (token, expiresAt);
  }

  /// Öğrenci/veli oturumu (davet koduyla aktivasyon sonrası). Kaydeder.
  Future<(String, DateTime)> createMemberSession(MemberSubject member) async {
    final result = await _newSession(member: member);
    await _store.save();
    return result;
  }

  /// SMS gateway oturumu (eşleşme kodu sonrası, ADR-041). Kaydeder.
  Future<(String, DateTime)> createGatewaySession(String gatewayId) async {
    final result = await _newSession(gatewayId: gatewayId);
    await _store.save();
    return result;
  }

  /// Gateway belirtecini doğrular; gateway silinmişse veya başka türde bir
  /// belirteçse `null`.
  Future<Session?> authenticateGateway(String token) async {
    final s = await _session(token);
    final id = s?.gatewayId;
    return id == null || _state.gatewayById(id) == null ? null : s;
  }

  Future<Session?> _session(String token) async {
    final hash = await keyedHash(_dataKey, token);
    final now = _clock();
    for (final s in _state.sessions) {
      if (s.tokenHash == hash) return s.expiresAt.isAfter(now) ? s : null;
    }
    return null;
  }

  /// Hesap belirtecini doğrular; geçersiz, süresi dolmuş veya bir üye
  /// belirteciyse `null` (üye belirteci hesap uç noktalarına giremez).
  Future<Account?> authenticate(String token) async {
    final id = (await _session(token))?.accountId;
    return id == null ? null : _state.accountById(id);
  }

  /// Üye belirtecini doğrular; hesap belirteciyse `null`.
  Future<Session?> authenticateMember(String token) async {
    final s = await _session(token);
    return s?.member == null ? null : s;
  }

  Future<void> logout(String token) async {
    final hash = await keyedHash(_dataKey, token);
    _state.sessions.removeWhere((s) => s.tokenHash == hash);
    await _store.save();
  }
}

String _hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
