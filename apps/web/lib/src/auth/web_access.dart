/// Roster tabanlı öğretmen girişi, hub eşitlemesi ve olay yazma (web).
///
/// Kurallar mobil ile aynıdır (§3.2–3.3, ADR-007, ADR-015, ADR-016):
/// - Her girişte yerelde saklı **imzalı** roster, sabitlenen hub anahtarıyla
///   doğrulanır ve `VerifiedRoster.canSignIn` sorulur. Roster'da olmayan
///   öğretmen çevrimdışı da giremez.
/// - İlk giriş hub'a şifre + PIN ile; sonrakiler çevrimdışı, yalnızca PIN ile.
/// - 5 hatalı PIN → 5 dakika kilit (şifreli depoda; sayfa yenilense de sürer).
/// - Belirteç süresi dolsa da PIN ile giriş sürer; yalnızca eşitleme durur.
library;

import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:lumen_core/lumen_core.dart';

import '../hub/web_hub_client.dart';
import '../storage/local_data.dart';
import 'pin.dart';

/// Bitişe bu kadar kala uyarı gösterilir (mobil ile aynı, ADR-015).
const tokenWarningPeriod = Duration(days: 3);

enum SignInProblem {
  notInRoster,
  unreachable,
  invalidCredentials,
  hubLocked,
  invalidPin,
  rosterInvalid,
  wrongRole,

  /// Bu tarayıcı başka bir hub'a bağlanmış (hub kimliği değişti, ADR-030).
  hubChanged,

  /// Olay kurala uymuyor (ör. öğrenci roster'da yok).
  invalidEvent,
}

/// Müdür oturumu: yalnızca bellekte tutulur.
class AdminToken {
  const AdminToken({
    required this.token,
    required this.displayName,
    required this.schoolName,
  });

  final String token;
  final String displayName;
  final String schoolName;
}

class SignInError implements Exception {
  SignInError(this.problem, [this.detail]);
  final SignInProblem problem;
  final Object? detail;
  @override
  String toString() => 'SignInError($problem, $detail)';
}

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
  final WebAccount account;
  final TokenState tokenState;
}

/// Eşitleme sonucu.
class SyncReport {
  final List<String> removedAccounts = [];
  final List<String> needsReauth = [];
  final List<RejectedEvent> rejected = [];
  bool reachedHub = false;
  int sent = 0;
  int received = 0;
}

class WebAccess {
  WebAccess(
    this.data,
    this.client, {
    DateTime Function()? clock,
    this.pinParams = PinParams.production,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  final LocalData data;
  final WebHubClient client;
  final PinParams pinParams;
  final DateTime Function() _clock;

  DateTime now() => _clock();

  /// Bugünün tarihi, öğretmenin yerel takvimine göre (UTC gece yarısı
  /// olarak). Yoklama günü ve dönem bununla seçilir: Türkiye'de gece 00-03
  /// arası UTC'de hâlâ önceki gündür.
  DateTime today() {
    final local = _clock().toLocal();
    return DateTime.utc(local.year, local.month, local.day);
  }

  RosterVerifier _verifier() {
    final h = data.hub;
    if (h == null) throw SignInError(SignInProblem.notInRoster);
    return RosterVerifier(
      SimplePublicKey(
        base64Decode(h.rosterPublicKey),
        type: KeyPairType.ed25519,
      ),
    );
  }

  TokenState tokenState(WebAccount a) {
    final exp = a.tokenExpiresAt;
    if (a.token == null || exp == null) return TokenExpired();
    final left = exp.difference(_clock());
    if (left <= Duration.zero) return TokenExpired();
    if (left <= tokenWarningPeriod) {
      return TokenExpiring((left.inHours / 24).ceil());
    }
    return TokenValid();
  }

  // ------------------------------------------------------------ roster kararı

  /// Doğrulanmış roster (imza bozuksa `null`).
  Future<VerifiedRoster?> verifiedRoster(String classId) async {
    final signed = data.classData(classId)?.roster;
    if (signed == null || data.hub == null) return null;
    try {
      return await _verifier().verify(signed);
    } on RosterVerificationError {
      return null;
    }
  }

  /// Yerel imzalı roster'lara göre öğretmen giriş kararı: herhangi bir
  /// sınıfta izin varsa izinli; roster yoksa veya imza bozuksa izin yok.
  Future<SignInDecision> rosterDecision(WebAccount a) async {
    for (final classId in a.classIds) {
      final v = await verifiedRoster(classId);
      if (v == null) continue;
      if (v.canSignIn(a.id, MemberRole.teacher) == SignInDecision.allowed) {
        return SignInDecision.allowed;
      }
    }
    return SignInDecision.notInRoster;
  }

  /// Öğretmenin giriş izni olan sınıfları (imzalı roster'a göre).
  Future<List<ClassData>> allowedClasses(WebAccount a) async {
    final out = <ClassData>[];
    for (final id in a.classIds) {
      final v = await verifiedRoster(id);
      if (v != null &&
          v.canSignIn(a.id, MemberRole.teacher) == SignInDecision.allowed) {
        out.add(data.classData(id)!);
      }
    }
    out.sort((x, y) => x.name.compareTo(y.name));
    return out;
  }

  // ------------------------------------------------------- çevrimdışı PIN

  Future<(PinResult, ActiveSession?)> signInWithPin(
    String accountId,
    String pin,
  ) async {
    final a = data.account(accountId);
    if (a == null) throw SignInError(SignInProblem.notInRoster);
    if (await rosterDecision(a) != SignInDecision.allowed) {
      throw SignInError(SignInProblem.notInRoster);
    }
    final now = _clock();
    final locked = a.lockedUntil;
    if (locked != null && now.isBefore(locked)) {
      return (PinLocked(locked), null);
    }
    if (await verifyPin(pin, a.pinHash)) {
      a
        ..failedAttempts = 0
        ..lockedUntil = null;
      await data.saveAccount(a);
      return (PinOk(), ActiveSession(a, tokenState(a)));
    }
    a.failedAttempts++;
    if (a.failedAttempts >= pinLockThreshold) {
      a
        ..failedAttempts = 0
        ..lockedUntil = now.add(pinLockDuration);
      await data.saveAccount(a);
      return (PinLocked(a.lockedUntil!), null);
    }
    await data.saveAccount(a);
    return (PinWrong(pinLockThreshold - a.failedAttempts), null);
  }

  // ------------------------------------------------------- hub ile ilk giriş

  /// Hub'a şifre + PIN ile giriş. Hub kimliği ilk kez sabitlenir (sonra
  /// değişirse reddedilir), sınıf roster'ları çekilip doğrulanır, PIN özeti
  /// yerelde saklanır ve sınıf olayları eşitlenir.
  Future<ActiveSession> teacherLogin(
    String username,
    String password,
    String pin,
  ) async {
    if (!isValidPin(pin)) throw SignInError(SignInProblem.invalidPin);
    try {
      await _pinHub();
      final login = await client.login(
        username.trim().toLowerCase(),
        password,
        pin,
      );
      final token = login['token']! as String;
      final expiresAt = DateTime.parse(login['expiresAt']! as String).toUtc();
      final acc = login['account']! as Map<String, Object?>;
      if (acc['role'] != 'teacher') {
        // Okul yöneticisi ekranı mobil uygulamadadır (ADR-017).
        throw SignInError(SignInProblem.wrongRole);
      }
      final id = acc['id']! as String;
      final verifier = _verifier();
      final allowed = <(Map<String, Object?>, SignedRoster)>[];
      for (final c in await client.classes(token)) {
        final signed = await client.roster(token, c['id']! as String);
        final VerifiedRoster v;
        try {
          v = await verifier.verify(signed);
        } on RosterVerificationError catch (e) {
          throw SignInError(SignInProblem.rosterInvalid, e);
        }
        if (v.canSignIn(id, MemberRole.teacher) == SignInDecision.allowed) {
          allowed.add((c, signed));
        }
      }
      if (allowed.isEmpty) throw SignInError(SignInProblem.notInRoster);

      for (final (info, signed) in allowed) {
        final cd = data.classOrNew(
          signed.roster.classId,
          info['name']! as String,
        )..name = info['name']! as String;
        await _keepNewerRoster(verifier, cd, signed);
        await data.saveClass(cd);
      }
      final previous = data.account(id);
      final account = WebAccount(
        id: id,
        username: acc['username'] as String? ?? username,
        displayName: acc['displayName']! as String,
        classIds: [for (final (_, s) in allowed) s.roster.classId]..sort(),
        pinHash: await hashPin(pin, params: pinParams),
        token: token,
        tokenExpiresAt: expiresAt,
      );
      await data.saveAccount(account);
      if (previous != null) {
        await data.dropUnusedClasses(previous.classIds);
      }
      // Giriş güncel imzalı roster'ı indirir: bir eşitlemedir.
      await data.markSynced(_clock(), SyncPath.lan);
      try {
        await _syncTeacher(account, SyncReport());
      } on Object {
        // Giriş başarılı; olay eşitlemesi bir sonraki "Eşitle"ye kalır.
      }
      final fresh = data.account(id) ?? account;
      return ActiveSession(fresh, tokenState(fresh));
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
    }
  }

  /// Okul yöneticisi (müdür) girişi: yalnızca hub'a bağlıyken, kurulum
  /// sihirbazı için. Tarayıcıya hiçbir şey kaydedilmez; belirteç yalnızca
  /// bellekte, sayfa kapanınca gider (ADR-035).
  Future<AdminToken> adminLogin(
    String username,
    String password,
    String pin,
  ) async {
    if (!isValidPin(pin)) throw SignInError(SignInProblem.invalidPin);
    try {
      await _pinHub();
      final login = await client.login(
        username.trim().toLowerCase(),
        password,
        pin,
      );
      final acc = login['account']! as Map<String, Object?>;
      if (acc['role'] != 'admin') {
        throw SignInError(SignInProblem.wrongRole);
      }
      return AdminToken(
        token: login['token']! as String,
        displayName: acc['displayName']! as String,
        schoolName: data.hub?.schoolName ?? '',
      );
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
    }
  }

  /// `/hub-info`'yu okur; ilk kez sabitler, sonra aynı hub olduğunu denetler.
  Future<void> _pinHub() async {
    final info = await client.hubInfo();
    final syncKey = info['syncPublicKey'];
    if (syncKey is! String) {
      throw HubApiError(200, 'bad_response', 'hub eşitleme anahtarı yok');
    }
    final seen = HubIdentity(
      hubId: info['hubId']! as String,
      schoolName: info['schoolName']! as String,
      rosterPublicKey: info['rosterPublicKey']! as String,
      rosterKeyId: info['rosterKeyId']! as String,
      syncPublicKey: syncKey,
    );
    final pinned = data.hub;
    if (pinned != null && !pinned.sameHubAs(seen)) {
      throw SignInError(SignInProblem.hubChanged);
    }
    await data.saveHub(seen);
  }

  /// İmzayı doğrular; yalnızca yerelden yeniyse saklar (geri alma saldırısı).
  Future<VerifiedRoster> _keepNewerRoster(
    RosterVerifier verifier,
    ClassData cd,
    SignedRoster incoming,
  ) async {
    final VerifiedRoster v;
    try {
      v = await verifier.verify(incoming);
    } on RosterVerificationError catch (e) {
      throw SignInError(SignInProblem.rosterInvalid, e);
    }
    final stored = cd.roster;
    if (stored != null) {
      try {
        final current = await verifier.verify(stored);
        if (v.version <= current.version) return current;
      } on RosterVerificationError {
        // Yerel kopya bozuk: yenisiyle değiştirilir.
      }
    }
    cd.roster = incoming;
    return v;
  }

  // ---------------------------------------------------------------- eşitleme

  /// Hub ile eşitler: bekleyen olaylar gider, yeni olaylar ve roster'lar
  /// gelir. Roster'dan çıkarılan öğretmenin yerel verisi silinir (§3.2).
  Future<SyncReport> sync() async {
    final report = SyncReport();
    try {
      for (final a in data.accounts) {
        if (tokenState(a) is TokenExpired) {
          report.needsReauth.add(a.id);
          continue;
        }
        try {
          await _syncTeacher(a, report);
          report.reachedHub = true;
        } on HubApiError catch (e) {
          report.reachedHub = true;
          if (e.status == 403 && e.code == 'not_in_roster') {
            await data.wipeAccount(a.id);
            report.removedAccounts.add(a.id);
            continue;
          } else if (e.status == 401) {
            a
              ..token = null
              ..tokenExpiresAt = null;
            await data.saveAccount(a);
            report.needsReauth.add(a.id);
          } else {
            rethrow;
          }
        }
        final still = data.account(a.id);
        if (still != null &&
            await rosterDecision(still) != SignInDecision.allowed) {
          await data.wipeAccount(a.id);
          report.removedAccounts.add(a.id);
        }
      }
      if (report.reachedHub) await data.markSynced(_clock(), SyncPath.lan);
      return report;
    } on HubUnreachable catch (e) {
      throw SignInError(SignInProblem.unreachable, e);
    }
  }

  Future<void> _syncTeacher(WebAccount a, SyncReport report) async {
    final hub = data.hub!;
    final key = syncPublicKeyFrom(hub.syncPublicKey);
    final verifier = _verifier();
    final before = {...a.classIds};
    var classes = {...a.classIds};
    final allowed = <String>{};
    // Hub bu anahtar için cihaz sertifikası verir: `.lumen` göndermek için
    // gerekir (ADR-016, ADR-032).
    final deviceKey = (await data.deviceSigner()).publicKeyBase64;
    // Sonsuz döngüye karşı üst sınır: 100 × 1000 olay.
    for (var round = 0; round < 100; round++) {
      var budget = hubSyncPageSize;
      var pendingLeft = false;
      final pushes = <ClassPush>[];
      for (final c in classes) {
        final cd = data.classData(c);
        final pending = cd?.pendingEvents ?? const <Event>[];
        final batch = pending.take(budget).toList();
        budget -= batch.length;
        if (batch.length < pending.length) pendingLeft = true;
        pushes.add(
          ClassPush(classId: c, sinceSeq: cd?.sinceSeq ?? 0, events: batch),
        );
      }
      final res = await client.sync(
        a.token!,
        key,
        HubSyncRequest(
          deviceId: data.deviceId,
          classes: pushes,
          devicePublicKey: round == 0 ? deviceKey : null,
        ),
      );
      if (res.certificate case final cert?) a.certificate = cert;
      var more = false;
      for (final pull in res.classes) {
        final cd = data.classOrNew(pull.classId, pull.classId);
        final v = await _keepNewerRoster(verifier, cd, pull.roster);
        if (v.roster.classId != pull.classId) {
          throw SignInError(SignInProblem.rosterInvalid, pull.classId);
        }
        if (v.canSignIn(a.id, MemberRole.teacher) == SignInDecision.allowed) {
          allowed.add(pull.classId);
        }
        // Hub kendi kabul ettiği olaylarımızı da geri gönderir; yalnızca
        // yeni olanlar "alındı" sayılır.
        final added = cd.log.addAll(pull.events);
        cd.pending.removeAll(pull.accepted);
        final rejected = {for (final r in pull.rejected) r.id};
        if (rejected.isNotEmpty) {
          // Hub'ın kabul etmediği olay bu tarayıcıda da kalmaz (ADR-016).
          cd.log = EventLog([
            for (final e in cd.log.events)
              if (!rejected.contains(e.id)) e,
          ]);
          cd.pending.removeAll(rejected);
        }
        cd.sinceSeq = pull.lastSeq;
        await data.saveClass(cd);
        report
          ..sent += pull.accepted.length
          ..received += added
          ..rejected.addAll(pull.rejected);
        more = more || pull.hasMore;
      }
      classes = {for (final pull in res.classes) pull.classId};
      if (!more && !pendingLeft) break;
    }
    a.classIds = allowed.toList()..sort();
    await data.saveAccount(a);
    await data.dropUnusedClasses(before.difference(allowed));
  }

  // -------------------------------------------------------------- olay yazma

  /// Öğretmenin yeni olayları (ör. toplu yoklama). Olaylar hub'ın da
  /// uyguladığı kurallarla denetlenir; biri bile uymazsa hiçbiri yazılmaz.
  /// Yerelde bekleyen olarak saklanır ve sonraki eşitlemede hub'a gider.
  Future<List<Event>> recordEvents(
    WebAccount teacher,
    String classId,
    List<(String type, Map<String, Object?> data)> items,
  ) async {
    if (!teacher.classIds.contains(classId)) {
      throw SignInError(SignInProblem.notInRoster);
    }
    final roster = await verifiedRoster(classId);
    if (roster == null) throw SignInError(SignInProblem.rosterInvalid);
    if (roster.canSignIn(teacher.id, MemberRole.teacher) !=
        SignInDecision.allowed) {
      throw SignInError(SignInProblem.notInRoster);
    }
    final cd = data.classData(classId)!;
    final writer = EventWriter(
      deviceId: data.deviceId,
      now: () => _clock().millisecondsSinceEpoch,
    )..observe(cd.log.events);
    final events = [for (final (t, d) in items) writer.create(t, d)];
    try {
      validateClientEvents(roster.roster, events, exists: cd.log.contains);
    } on EventRuleError catch (e) {
      throw SignInError(SignInProblem.invalidEvent, e);
    }
    cd.log.addAll(events);
    cd.pending.addAll([for (final e in events) e.id]);
    await data.saveClass(cd);
    return events;
  }
}
