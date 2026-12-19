/// Roster tabanlı giriş (§3.2–3.3, ADR-007, ADR-015).
///
/// Kural: her girişte yerelde saklı **imzalı** roster, eşleşmede sabitlenen
/// hub anahtarıyla doğrulanır ve `VerifiedRoster.canSignIn` sorulur. Roster'da
/// olmayan kişi çevrimdışı da giremez. Doğrulanmamış roster'la giriş tür
/// düzeyinde imkânsızdır: `canSignIn` yalnızca `VerifiedRoster`'da vardır.
library;

import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:lumen_core/lumen_core.dart';

import '../hub/hub_client.dart';
import '../storage/local_store.dart';
import 'local_auth.dart';

/// Bitişe bu kadar kala uyarı gösterilir (§3.3, varsayım: ADR-015).
const tokenWarningPeriod = Duration(days: 3);

enum SignInProblem {
  notInRoster,
  smsOnly,
  notPaired,
  unreachable,
  invalidCredentials,
  hubLocked,
  inviteInvalid,
  tooManyAttempts,
  invalidPin,
  rosterInvalid,
}

class SignInError implements Exception {
  SignInError(this.problem, [this.detail]);
  final SignInProblem problem;
  final Object? detail;
  @override
  String toString() => 'SignInError($problem, $detail)';
}

/// Belirtecin durumu. Süre dolsa da uygulama PIN ile açılır; yalnızca hub
/// eşitlemesi durur (kullanıcı kararı, ADR-015).
sealed class TokenState {}

class TokenValid extends TokenState {}

class TokenExpiring extends TokenState {
  TokenExpiring(this.daysLeft);
  final int daysLeft;
}

class TokenExpired extends TokenState {}

/// Açık oturum: PIN doğrulandı ve roster izin verdi.
class ActiveSession {
  ActiveSession(this.account, this.tokenState);
  final LocalAccount account;
  final TokenState tokenState;
}

/// Eşitleme sonucu.
class SyncReport {
  final List<String> removedAccounts = [];
  final List<String> needsReauth = [];
  bool reachedHub = false;
}

typedef HubClientFactory = HubClient Function(HubPairing pairing);

HubClient defaultClientFactory(HubPairing p) =>
    HubClient(p.url, caPem: p.caPem);

class AccessService {
  AccessService(
    this.store, {
    DateTime Function()? clock,
    this.pinParams = PinParams.production,
    HubClientFactory? clientFactory,
  }) : _clock = clock ?? (() => DateTime.now().toUtc()),
       _clientFactory = clientFactory ?? defaultClientFactory;

  final LocalStore store;
  final PinParams pinParams;
  final DateTime Function() _clock;
  final HubClientFactory _clientFactory;

  late final LocalAuth pins = LocalAuth(store, clock: _clock);

  RosterVerifier _verifier() {
    final p = store.pairing;
    if (p == null) throw SignInError(SignInProblem.notPaired);
    return RosterVerifier(
      SimplePublicKey(
        base64Decode(p.rosterPublicKey),
        type: KeyPairType.ed25519,
      ),
    );
  }

  HubClient _client() {
    final p = store.pairing;
    if (p == null) throw SignInError(SignInProblem.notPaired);
    return _clientFactory(p);
  }

  TokenState tokenState(LocalAccount a) {
    final exp = a.tokenExpiresAt;
    if (a.token == null || exp == null) return TokenExpired();
    final left = exp.difference(_clock());
    if (left <= Duration.zero) return TokenExpired();
    if (left <= tokenWarningPeriod) {
      return TokenExpiring((left.inHours / 24).ceil());
    }
    return TokenValid();
  }

  // --------------------------------------------------------- roster kararı

  /// Yerel imzalı roster'lara göre giriş kararı. Herhangi bir sınıfta izin
  /// varsa izinli. Roster yoksa veya imza bozuksa izin yok.
  Future<SignInDecision> rosterDecision(LocalAccount a) async {
    final verifier = _verifier();
    var worst = SignInDecision.notInRoster;
    for (final classId in a.classIds) {
      final signed = store.roster(classId);
      if (signed == null) continue;
      final VerifiedRoster verified;
      try {
        verified = await verifier.verify(signed);
      } on RosterVerificationError {
        continue;
      }
      final d = verified.canSignIn(a.id, a.role);
      if (d == SignInDecision.allowed) return d;
      if (d == SignInDecision.smsOnly) worst = d;
    }
    return worst;
  }

  /// Çevrimdışı PIN girişi. Önce roster, sonra PIN.
  Future<(PinResult, ActiveSession?)> signInWithPin(
    String accountId,
    String pin,
  ) async {
    final a = store.account(accountId);
    if (a == null) throw SignInError(SignInProblem.notInRoster);
    _throwUnlessAllowed(await rosterDecision(a));
    final result = await pins.check(accountId, pin);
    if (result is! PinOk) return (result, null);
    final fresh = store.account(accountId)!;
    return (result, ActiveSession(fresh, tokenState(fresh)));
  }

  void _throwUnlessAllowed(SignInDecision d) {
    switch (d) {
      case SignInDecision.allowed:
        return;
      case SignInDecision.smsOnly:
        throw SignInError(SignInProblem.smsOnly);
      case SignInDecision.notInRoster:
      case SignInDecision.roleMismatch:
        throw SignInError(SignInProblem.notInRoster);
    }
  }

  // ---------------------------------------------------- öğretmen ilk giriş

  /// Hub'a şifre + PIN ile giriş; sınıf roster'larını çeker ve doğrular,
  /// PIN özetini yerelde saklar. Sonraki girişler yalnızca PIN'le olur.
  Future<ActiveSession> teacherLogin(
    String username,
    String password,
    String pin,
  ) async {
    if (!isValidPin(pin)) throw SignInError(SignInProblem.invalidPin);
    final client = _client();
    try {
      final login = await client.login(
        username.trim().toLowerCase(),
        password,
        pin,
      );
      final token = login['token']! as String;
      final expiresAt = DateTime.parse(login['expiresAt']! as String);
      final acc = login['account']! as Map<String, Object?>;
      if (acc['role'] != 'teacher') {
        // Admin hesabı mobilde kullanılmaz; yönetim hub'dadır.
        throw SignInError(SignInProblem.notInRoster);
      }
      final id = acc['id']! as String;
      final verifier = _verifier();
      final classIds = <String>[];
      final verifiedRosters = <SignedRoster>[];
      for (final c in await client.classes(token)) {
        final signed = await client.roster(token, c['id']! as String);
        final v = await _verifyOrThrow(verifier, signed);
        if (v.canSignIn(id, MemberRole.teacher) == SignInDecision.allowed) {
          classIds.add(v.roster.classId);
          verifiedRosters.add(signed);
        }
      }
      if (classIds.isEmpty) throw SignInError(SignInProblem.notInRoster);

      final pinHash = await hashPin(pin, params: pinParams);
      final account = LocalAccount(
        id: id,
        role: MemberRole.teacher,
        displayName: acc['displayName']! as String,
        username: acc['username'] as String?,
        classIds: classIds,
        pinHash: pinHash,
        token: token,
        tokenExpiresAt: expiresAt,
      );
      store.transaction(() {
        verifiedRosters.forEach(store.saveRoster);
        store
          ..saveAccount(account)
          // Giriş, hub'dan güncel imzalı roster'ı da indirir: bir eşitlemedir.
          ..lastSync = _clock();
      });
      return ActiveSession(account, tokenState(account));
    } on HubApiError catch (e) {
      throw switch (e.code) {
        'locked' => SignInError(SignInProblem.hubLocked, e),
        'invalid_credentials' => SignInError(
          SignInProblem.invalidCredentials,
          e,
        ),
        _ => SignInError(SignInProblem.unreachable, e),
      };
    } on HubUnreachable catch (e) {
      throw SignInError(SignInProblem.unreachable, e);
    } finally {
      client.close();
    }
  }

  // ------------------------------------------------ öğrenci/veli aktivasyonu

  /// Davet koduyla aktivasyon. PIN cihazdan çıkmaz; yalnızca özeti saklanır.
  Future<ActiveSession> activate(String code, String newPin) async {
    if (!isValidPin(newPin)) throw SignInError(SignInProblem.invalidPin);
    final client = _client();
    try {
      final grant = await client.activate(code.trim(), store.deviceId);
      final person = grant['person']! as Map<String, Object?>;
      final id = person['id']! as String;
      final role = MemberRole.values.byName(person['role']! as String);
      final verifier = _verifier();
      final signedRoster = SignedRoster.fromJson(
        grant['roster']! as Map<String, Object?>,
      );
      final roster = await _verifyOrThrow(verifier, signedRoster);
      _throwUnlessAllowed(roster.canSignIn(id, role));
      final signedSlice = SignedSlice.fromJson(
        grant['slice']! as Map<String, Object?>,
      );
      try {
        await verifier.verifySlice(signedSlice, roster: roster);
      } on RosterVerificationError catch (e) {
        throw SignInError(SignInProblem.rosterInvalid, e);
      }

      final account = LocalAccount(
        id: id,
        role: role,
        displayName: person['displayName']! as String,
        className: person['className'] as String?,
        classIds: [roster.roster.classId],
        pinHash: await hashPin(newPin, params: pinParams),
        token: grant['token']! as String,
        tokenExpiresAt: DateTime.parse(grant['expiresAt']! as String),
      );
      store.transaction(() {
        store
          ..saveRoster(signedRoster)
          ..saveSlice(id, signedSlice)
          ..saveAccount(account)
          // Aktivasyon roster ve olay kesitini indirir: bir eşitlemedir.
          ..lastSync = _clock();
      });
      return ActiveSession(account, tokenState(account));
    } on HubApiError catch (e) {
      throw switch (e.code) {
        'invalid_invite' => SignInError(SignInProblem.inviteInvalid, e),
        'too_many_attempts' => SignInError(SignInProblem.tooManyAttempts, e),
        'sms_only' => SignInError(SignInProblem.smsOnly, e),
        'bad_request' => SignInError(SignInProblem.inviteInvalid, e),
        _ => SignInError(SignInProblem.unreachable, e),
      };
    } on HubUnreachable catch (e) {
      throw SignInError(SignInProblem.unreachable, e);
    } finally {
      client.close();
    }
  }

  // ------------------------------------------------------------- eşitleme

  /// Roster'ları ve kesitleri yeniler. Roster'dan çıkarılan kişinin yerel
  /// hesabı ve verisi silinir (§3.2). Olay eşitlemesi Adım 5'te.
  Future<SyncReport> sync() async {
    final report = SyncReport();
    final client = _client();
    try {
      final verifier = _verifier();
      for (final a in store.accounts()) {
        if (tokenState(a) is TokenExpired) {
          report.needsReauth.add(a.id);
          continue;
        }
        try {
          if (a.role == MemberRole.teacher) {
            await _syncTeacher(client, verifier, a);
          } else {
            await _syncMember(client, verifier, a);
          }
          report.reachedHub = true;
        } on HubApiError catch (e) {
          report.reachedHub = true;
          if (e.status == 403 && e.code == 'not_in_roster') {
            store.wipeAccount(a.id);
            report.removedAccounts.add(a.id);
          } else if (e.status == 401) {
            a
              ..token = null
              ..tokenExpiresAt = null;
            store.saveAccount(a);
            report.needsReauth.add(a.id);
          } else {
            rethrow;
          }
        }
        // Güncel roster'a göre artık izin yoksa yerel veri silinir.
        final still = store.account(a.id);
        if (still != null &&
            await rosterDecision(still) != SignInDecision.allowed) {
          store.wipeAccount(a.id);
          report.removedAccounts.add(a.id);
        }
      }
      if (report.reachedHub) store.lastSync = _clock();
      return report;
    } on HubUnreachable catch (e) {
      throw SignInError(SignInProblem.unreachable, e);
    } finally {
      client.close();
    }
  }

  Future<void> _syncTeacher(
    HubClient client,
    RosterVerifier verifier,
    LocalAccount a,
  ) async {
    final token = a.token!;
    final classIds = <String>[];
    for (final c in await client.classes(token)) {
      final signed = await client.roster(token, c['id']! as String);
      final v = await _acceptRoster(verifier, signed);
      if (v.canSignIn(a.id, MemberRole.teacher) == SignInDecision.allowed) {
        classIds.add(v.roster.classId);
      }
    }
    a.classIds = classIds;
    store.saveAccount(a);
  }

  Future<void> _syncMember(
    HubClient client,
    RosterVerifier verifier,
    LocalAccount a,
  ) async {
    final b = await client.memberSync(a.token!);
    final roster = await _acceptRoster(
      verifier,
      SignedRoster.fromJson(b['roster']! as Map<String, Object?>),
    );
    final slice = SignedSlice.fromJson(b['slice']! as Map<String, Object?>);
    try {
      await verifier.verifySlice(slice, roster: roster);
      store.saveSlice(a.id, slice);
    } on RosterVerificationError {
      // Kesit roster'dan eski/yeni olabilir; bir sonraki eşitlemede düzelir.
    }
  }

  /// İmzayı doğrular; yalnızca yerel sürümden yeniyse kaydeder. Eski sürüm
  /// (geri alma saldırısı) kabul edilmez; geçerli sürüm döner.
  Future<VerifiedRoster> _acceptRoster(
    RosterVerifier verifier,
    SignedRoster signed,
  ) async {
    final incoming = await _verifyOrThrow(verifier, signed);
    final stored = store.roster(signed.roster.classId);
    if (stored != null) {
      try {
        final current = await verifier.verify(stored);
        if (incoming.version <= current.version) return current;
      } on RosterVerificationError {
        // Yerel kopya bozuk: yenisiyle değiştir.
      }
    }
    store.saveRoster(signed);
    return incoming;
  }

  Future<VerifiedRoster> _verifyOrThrow(
    RosterVerifier verifier,
    SignedRoster signed,
  ) async {
    try {
      return await verifier.verify(signed);
    } on RosterVerificationError catch (e) {
      throw SignInError(SignInProblem.rosterInvalid, e);
    }
  }
}
