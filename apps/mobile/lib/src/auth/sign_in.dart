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
import '../hub/hub_discovery.dart';
import '../storage/local_store.dart';
import '../sync/transfer_service.dart' show loadDeviceSigner;
import 'admin_session.dart';
import 'local_auth.dart';

export 'admin_session.dart';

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

  /// Olay kurala uymuyor (ör. öğrenci roster'da yok).
  invalidEvent,

  /// Hesap bu giriş için değil: yönetici "Öğretmen"den, öğretmen
  /// "Okul yöneticisi"nden girmeye çalıştı.
  wrongRole,

  /// Hub oturumu sona ermiş; hub gerektiren işlem için yeniden giriş gerekir.
  tokenExpired,

  /// Hub roster değişikliğini reddetti (girdi kurala uymuyor).
  rosterChangeRejected,

  /// Hub isteği reddetti (ör. geçersiz numara, rıza yok); kod [SignInError.hubCode].
  requestRejected,
}

/// Sınıfa eklenen kişi ve (uygulama kullanacaksa) davet kodu.
class AddedMember {
  AddedMember(this.member, this.inviteCode, this.inviteExpiresAt);

  final RosterMember member;

  /// SMS ile bilgilendirilen veliye kod üretilmez: `null`.
  final String? inviteCode;
  final DateTime? inviteExpiresAt;
}

class SignInError implements Exception {
  SignInError(this.problem, [this.detail]);
  final SignInProblem problem;
  final Object? detail;

  /// Hub'ın hata kodu (ör. `invalid_phone`, `no_consent`), varsa.
  String? get hubCode => switch (detail) {
    HubApiError(:final code) => code,
    _ => null,
  };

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

  /// Hub'a iletilen ve hub'dan alınan olay sayıları.
  int sent = 0;
  int received = 0;

  /// Hub'ın kurala uymadığı için reddettiği, yerelden silinen olaylar
  /// (ör. çevrimdışıyken sınıftan çıkarılmış öğrenci için yoklama).
  final List<RejectedEvent> rejected = [];

  /// Hub'ın adresi değişmişti; yerel ağda bulunup güncellendi.
  bool relocated = false;

  /// Hub yedekten açılmıştı ve bu cihaz kurtarma adımını yaptı (ADR-044).
  bool recovered = false;

  /// Kurtarmada hub'a yeniden eklenen olay sayısı.
  int recoveryAdded = 0;

  /// Kurtarmada hub'ın kabul etmediği olaylar. Normal eşitlemenin tersine
  /// bunlar yerelden **silinmez**; kullanıcıya gösterilir.
  final List<RecoveryRejection> recoveryRejected = [];

  /// Yedekte bulunmayan sınıflar (yedekten sonra açılmış, ADR-044).
  final List<String> recoveryMissingClasses = [];
}

/// Yedek hub'ın kurtarmada kabul etmediği bir olay.
class RecoveryRejection {
  const RecoveryRejection(this.classId, this.eventId, this.reason);

  final String classId;
  final String eventId;

  /// Hub'ın gerekçesi (hub dilinde, Türkçe).
  final String reason;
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
    HubDiscovery? discovery,
  }) : _clock = clock ?? (() => DateTime.now().toUtc()),
       _clientFactory = clientFactory ?? defaultClientFactory,
       _discovery = discovery ?? discoverHubs;

  final LocalStore store;
  final PinParams pinParams;
  final DateTime Function() _clock;
  final HubClientFactory _clientFactory;
  final HubDiscovery _discovery;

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
        // Yönetici "Okul yöneticisi" girişini kullanır (ADR-017).
        throw SignInError(SignInProblem.wrongRole);
      }
      final id = acc['id']! as String;
      final verifier = _verifier();
      final classIds = <String>[];
      final verifiedRosters = <SignedRoster>[];
      final names = <String, String>{};
      for (final c in await client.classes(token)) {
        if (c['name'] case final String name) names[c['id']! as String] = name;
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
        for (final c in classIds) {
          if (names[c] case final name?) store.saveClassName(c, name);
        }
        store
          ..saveAccount(account)
          // Giriş, hub'dan güncel imzalı roster'ı da indirir: bir eşitlemedir.
          ..markSynced(_clock(), SyncPath.lan);
      });
      // Sınıfların olayları da hemen gelsin; olmazsa sonraki eşitlemede.
      try {
        await _syncTeacher(
          client,
          verifier,
          account,
          await _syncKey(client),
          SyncReport(),
        );
      } on Object {
        // Giriş başarılı; olay eşitlemesi ertelenir.
      }
      final fresh = store.account(id) ?? account;
      return ActiveSession(fresh, tokenState(fresh));
    } on HubApiError catch (e) {
      throw _loginError(e);
    } on HubUnreachable catch (e) {
      throw SignInError(SignInProblem.unreachable, e);
    } finally {
      client.close();
    }
  }

  static SignInError _loginError(HubApiError e) => switch (e.code) {
    'locked' => SignInError(SignInProblem.hubLocked, e),
    'invalid_credentials' => SignInError(SignInProblem.invalidCredentials, e),
    _ => SignInError(SignInProblem.unreachable, e),
  };

  // ------------------------------------------------ okul yöneticisi

  /// Yönetici girişi (ADR-017). Her zaman hub ile yapılır; cihaza hiçbir şey
  /// kaydedilmez: belirteç yalnızca açık oturumun belleğinde tutulur.
  Future<AdminSession> adminLogin(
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
      final acc = login['account']! as Map<String, Object?>;
      final token = login['token']! as String;
      if (acc['role'] != 'admin') {
        try {
          await client.logout(token);
        } on Object {
          // Belirteç hub'da kendiliğinden süresi dolunca geçersizleşir.
        }
        throw SignInError(SignInProblem.wrongRole);
      }
      return AdminSession(
        client,
        token,
        displayName: acc['displayName']! as String,
      );
    } on HubApiError catch (e) {
      client.close();
      throw _loginError(e);
    } on HubUnreachable catch (e) {
      client.close();
      throw SignInError(SignInProblem.unreachable, e);
    } on SignInError {
      client.close();
      rethrow;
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
          ..markSynced(_clock(), SyncPath.lan);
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

  /// Hub ile eşitler: roster'lar, öğrenci/veli kesitleri ve öğretmenin sınıf
  /// olayları (gönder + al). Roster'dan çıkarılan kişinin yerel hesabı ve
  /// verisi silinir (§3.2).
  ///
  /// Hub'a ulaşılamazsa yerel ağda aranır (adresi değişmiş olabilir); bulunup
  /// kimliği doğrulanırsa eşitleme yeni adresle bir kez daha denenir.
  Future<SyncReport> sync() async {
    try {
      return await _syncOnce();
    } on SignInError catch (e) {
      if (e.problem != SignInProblem.unreachable) rethrow;
      if (!await relocateHub()) rethrow;
      return (await _syncOnce())..relocated = true;
    }
  }

  Future<SyncReport> _syncOnce() async {
    final report = SyncReport();
    final client = _client();
    try {
      final verifier = _verifier();
      SimplePublicKey? key;
      final epoch = await _newRestoreEpoch(client);
      // Dönem ancak bütün öğretmen hesapları kurtarmayı yapınca kaydedilir.
      var recoveryDone = true;
      for (final a in store.accounts()) {
        final teacher = a.role == MemberRole.teacher;
        if (tokenState(a) is TokenExpired) {
          report.needsReauth.add(a.id);
          if (teacher) recoveryDone = false;
          continue;
        }
        try {
          key ??= await _syncKey(client);
          if (teacher) {
            final held = epoch == null
                ? const <String>{}
                : await _recover(client, a, report);
            // Geri verilemeyen sınıf varsa kurtarma sonraki eşitlemede
            // yeniden denenir (admin öğretmeni sınıfa atayınca biter).
            if (held.isNotEmpty) recoveryDone = false;
            await _syncTeacher(client, verifier, a, key, report, keep: held);
          } else {
            await _syncMember(client, verifier, a, key);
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
            if (teacher) recoveryDone = false;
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
      if (report.reachedHub) store.markSynced(_clock(), SyncPath.lan);
      if (epoch != null && recoveryDone) {
        store.savePairing(store.pairing!.withRestoreEpoch(epoch));
      }
      return report;
    } on HubUnreachable catch (e) {
      throw SignInError(SignInProblem.unreachable, e);
    } finally {
      client.close();
    }
  }

  /// Hub yedekten açıldıysa ve bu cihaz o dönemin kurtarmasını henüz
  /// yapmadıysa dönemin kimliği; değilse `null` (ADR-044). Yalnızca geçerli
  /// oturumlu bir öğretmen hesabı varsa sorulur: kurtarma öğretmen işidir.
  Future<String?> _newRestoreEpoch(HubClient client) async {
    final teacherOnline = store.accounts().any(
      (a) => a.role == MemberRole.teacher && tokenState(a) is! TokenExpired,
    );
    if (!teacherOnline) return null;
    final info = await client.hubInfo();
    final p = store.pairing!;
    if (info['hubId'] != p.hubId) {
      throw HubApiError(200, 'bad_response', 'hub-info eşleşmiyor');
    }
    final epoch = info['restoreEpoch'];
    return epoch is String && epoch != p.restoreEpoch ? epoch : null;
  }

  /// Yedekten açılan hub'a bu öğretmenin sınıflarını geri verir (#20):
  /// önce son imzalı roster, sonra **tüm** günlük (hub'dan gelenler dahil)
  /// sayfa sayfa. Reddedilen olaylar silinmez, rapora yazılır. Ardından
  /// `hubSeq` sıfırlanır; normal eşitleme hub'ın günlüğünü baştan çeker.
  ///
  /// Hub'ın kabul etmediği sınıflar döner: yedekte yok (404) veya öğretmen
  /// o sınıfa yedekten sonra atanmış (403). Bu sınıfların verisi kurtarma
  /// dönemi boyunca telefonda tutulur; yedekten sonraki kayıtların tek kopyası
  /// burada olabilir (ADR-021).
  Future<Set<String>> _recover(
    HubClient client,
    LocalAccount a,
    SyncReport report,
  ) async {
    final token = a.token!;
    final held = <String>{};
    for (final c in a.classIds) {
      try {
        if (store.roster(c) case final signed?) {
          await client.recoveryRoster(token, c, signed);
        }
        final events = store.eventLog(c).events;
        for (var i = 0; i < events.length; i += hubSyncPageSize) {
          final end = i + hubSyncPageSize < events.length
              ? i + hubSyncPageSize
              : events.length;
          final b = await client.recoveryEvents(
            token,
            c,
            events.sublist(i, end),
          );
          report.recoveryAdded += (b['added'] as num?)?.toInt() ?? 0;
          final rejected = [
            for (final r in (b['rejected'] as List<Object?>?) ?? const [])
              RejectedEvent.fromJson(r! as Map<String, Object?>),
          ];
          // Bekleyen bir olay reddedildiyse normal eşitleme onu yeniden
          // gönderip reddedilince silerdi. Gönderilmiş sayılır ve yerelde
          // kalır; kullanıcı ne yapacağına karar verir.
          store.markSent(c, [for (final x in rejected) x.id]);
          report.recoveryRejected.addAll([
            for (final x in rejected) RecoveryRejection(c, x.id, x.reason),
          ]);
        }
        store.setHubSeq(c, 0);
      } on HubApiError catch (e) {
        // 404: sınıf yedekte yok (yedekten sonra açılmış).
        // 403: öğretmen sınıfa yedekten sonra atanmış; admin yeniden atar.
        if (e.status == 404 || e.status == 403) {
          held.add(c);
          report.recoveryMissingClasses.add(c);
          continue;
        }
        // Hub kurtarma dönemini kapatmış: geri verilecek bir yer kalmadı.
        if (e.status == 409 && e.code == 'not_in_recovery') {
          held.clear();
          break;
        }
        rethrow;
      }
    }
    report.recovered = true;
    return held;
  }

  /// Hub'ın X25519 eşitleme anahtarı. Adım 4'te eşleşmiş cihazda yoksa
  /// sabitlenmiş TLS üzerinden `/hub-info`'dan alınıp kaydedilir.
  Future<SimplePublicKey> _syncKey(HubClient client) async {
    final p = store.pairing!;
    var key = p.syncPublicKey;
    if (key == null) {
      final info = await client.hubInfo();
      if (info['hubId'] != p.hubId || info['syncPublicKey'] is! String) {
        throw HubApiError(200, 'bad_response', 'hub-info eşleşmiyor');
      }
      key = info['syncPublicKey']! as String;
      store.savePairing(p.withSyncPublicKey(key));
    }
    try {
      return syncPublicKeyFrom(key);
    } on Object catch (e) {
      throw HubApiError(200, 'bad_response', 'eşitleme anahtarı geçersiz: $e');
    }
  }

  /// Öğretmen sınıflarının olay eşitlemesi (ADR-016). Bekleyen olaylar
  /// [hubSyncPageSize]'lık parçalarla gönderilir; hub'ın yeni olayları
  /// `hasMore` bitene kadar çekilir.
  Future<void> _syncTeacher(
    HubClient client,
    RosterVerifier verifier,
    LocalAccount a,
    SimplePublicKey key,
    SyncReport report, {
    Set<String> keep = const {},
  }) async {
    final token = a.token!;
    final before = {...a.classIds};
    var classes = {...a.classIds};
    final allowed = <String>{};
    // QR ve dosya aktarımı için cihaz sertifikası her LAN eşitlemesinde
    // yenilenir (ADR-016).
    final deviceKey = (await loadDeviceSigner(store)).publicKeyBase64;
    // Sonsuz döngüye karşı üst sınır: 100 × 1000 olay.
    for (var round = 0; round < 100; round++) {
      var budget = hubSyncPageSize;
      var pendingLeft = false;
      final pushes = <ClassPush>[];
      for (final c in classes) {
        final pending = store.pendingEvents(c);
        final batch = pending.take(budget).toList();
        budget -= batch.length;
        if (batch.length < pending.length) pendingLeft = true;
        pushes.add(
          ClassPush(classId: c, sinceSeq: store.hubSeq(c), events: batch),
        );
      }
      final res = await client.sync(
        token,
        key,
        HubSyncRequest(
          deviceId: store.deviceId,
          classes: pushes,
          devicePublicKey: round == 0 ? deviceKey : null,
        ),
      );
      if (res.certificate case final cert?) {
        store.saveDeviceCertificate(a.id, cert);
      }
      var more = false;
      for (final pull in res.classes) {
        final v = await _acceptRoster(verifier, pull.roster);
        if (v.roster.classId != pull.classId) {
          throw SignInError(SignInProblem.rosterInvalid, pull.classId);
        }
        if (v.canSignIn(a.id, MemberRole.teacher) == SignInDecision.allowed) {
          allowed.add(pull.classId);
        }
        store.transaction(() {
          store
            ..applyHubEvents(pull.classId, pull.events)
            ..markSent(pull.classId, pull.accepted)
            ..deleteEvents(pull.classId, [for (final r in pull.rejected) r.id])
            ..setHubSeq(pull.classId, pull.lastSeq);
        });
        report
          ..sent += pull.accepted.length
          ..received += pull.events.length
          ..rejected.addAll(pull.rejected);
        more = more || pull.hasMore;
      }
      // Hub öğretmenin şu anki sınıflarının hepsini döner (yenileri dahil).
      classes = {for (final pull in res.classes) pull.classId};
      if (!more && !pendingLeft) break;
    }
    // [keep]: kurtarmada geri verilemeyen sınıflar; hub onları döndürmese de
    // telefondaki tek kopya silinmez.
    final kept = before.intersection(keep);
    a.classIds = {...allowed, ...kept}.toList()..sort();
    // Hub'ın sonradan eklediği sınıfın adı henüz bilinmiyorsa bir kez sorulur.
    if (allowed.any((c) => store.className(c) == null)) {
      try {
        for (final c in await client.classes(token)) {
          if ((c['id'], c['name']) case (final String id, final String name)) {
            store.saveClassName(id, name);
          }
        }
      } on Object {
        // Ad gelmezse sınıf kimliği gösterilir; eşitleme başarılıdır.
      }
    }
    store
      ..saveAccount(a)
      // Öğretmeni olmadığı sınıfların verisi bu cihazda kalmaz (ADR-010).
      ..dropUnusedClasses(before.difference(allowed).difference(kept));
  }

  Future<void> _syncMember(
    HubClient client,
    RosterVerifier verifier,
    LocalAccount a,
    SimplePublicKey key,
  ) async {
    final b = await client.memberSync(a.token!, key);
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

  /// Eşleşmiş hub'ı yerel ağda arar. Bulunan her adres, sabitlenmiş CA ile
  /// TLS kurulup `/hub-info` aynı hub kimliğini ve parmak izini söylerse
  /// kabul edilir ve kaydedilir. mDNS verisine tek başına güvenilmez.
  Future<bool> relocateHub() async {
    final p = store.pairing;
    if (p == null) return false;
    final List<DiscoveredHub> found;
    try {
      found = await _discovery();
    } on Object {
      return false;
    }
    for (final hub in found) {
      if (hub.hubId != p.hubId) continue;
      for (final address in hub.addresses) {
        final url = hub.urlFor(address);
        if (url == p.url) continue;
        final client = _clientFactory(p.withUrl(url));
        try {
          final info = await client.hubInfo();
          if (info['hubId'] == p.hubId &&
              info['caFingerprint'] == p.caFingerprint) {
            store.savePairing(p.withUrl(url));
            return true;
          }
        } on Object {
          // Bu adres olmadı; sıradakini dene.
        } finally {
          client.close();
        }
      }
    }
    return false;
  }

  // ---------------------------------------------------------- olay yazma

  /// Birden çok olayı tek işlemde kaydeder ("Tümünü geldi", sınav notları).
  /// Olaylar aynı yazıcıyla, artan HLC ile üretilir. Biri bile kurala
  /// uymazsa hiçbiri yazılmaz.
  Future<List<Event>> recordEvents(
    LocalAccount teacher,
    String classId,
    List<(String type, Map<String, Object?> data)> items,
  ) async {
    if (items.isEmpty) return const [];
    final roster = await _teacherRoster(teacher, classId);
    final log = store.eventLog(classId);
    final writer = EventWriter(
      deviceId: store.deviceId,
      now: () => _clock().millisecondsSinceEpoch,
    )..observe(log.events);
    final events = [
      for (final (type, data) in items) writer.create(type, data),
    ];
    final batchIds = {for (final e in events) e.id};
    for (final e in events) {
      final problem = clientEventProblem(
        roster.roster,
        e,
        exists: (id) => log.contains(id) || batchIds.contains(id),
      );
      if (problem != null) {
        throw SignInError(SignInProblem.invalidEvent, problem);
      }
    }
    store.transaction(() => store.addLocalEvents(classId, events));
    return events;
  }

  Future<VerifiedRoster> _teacherRoster(
    LocalAccount teacher,
    String classId,
  ) async {
    if (teacher.role != MemberRole.teacher ||
        !teacher.classIds.contains(classId)) {
      throw SignInError(SignInProblem.notInRoster);
    }
    final signed = store.roster(classId);
    if (signed == null) throw SignInError(SignInProblem.notInRoster);
    final VerifiedRoster roster;
    try {
      roster = await _verifier().verify(signed);
    } on RosterVerificationError catch (e) {
      throw SignInError(SignInProblem.rosterInvalid, e);
    }
    _throwUnlessAllowed(roster.canSignIn(teacher.id, MemberRole.teacher));
    return roster;
  }

  /// Öğretmenin yeni bir olay kaydetmesi (yoklama, not, görüşme…). Olay
  /// hub'ın da uyguladığı kurallarla denetlenir, yerelde saklanır ve bir
  /// sonraki eşitlemede hub'a gider. Çevrimdışı çalışır.
  Future<Event> recordEvent(
    LocalAccount teacher,
    String classId,
    String type,
    Map<String, Object?> data,
  ) async => (await recordEvents(teacher, classId, [(type, data)])).single;

  // ------------------------------------------------- roster değişikliği

  /// Sınıfa öğrenci veya veli ekler. Roster hub imzası gerektirdiği için
  /// yalnızca hub'a bağlıyken çalışır (ADR-018). Başarılıysa güncel imzalı
  /// roster hemen indirilir.
  Future<AddedMember> addMember(
    LocalAccount teacher,
    String classId, {
    required MemberRole role,
    required String displayName,
    String language = 'tr',
    ContactMode contactMode = ContactMode.app,
    List<String> linkedStudentIds = const [],
  }) => _rosterChange(teacher, classId, (client, token) async {
    final res = await client.addMember(token, classId, {
      'role': role.name,
      'displayName': displayName,
      'language': language,
      'contactMode': contactMode.name,
      if (linkedStudentIds.isNotEmpty) 'linkedStudentIds': linkedStudentIds,
    });
    final expires = res['inviteExpiresAt'] as String?;
    return AddedMember(
      RosterMember.fromJson(res['member']! as Map<String, Object?>),
      res['inviteCode'] as String?,
      expires == null ? null : DateTime.parse(expires),
    );
  });

  /// Kişiyi sınıftan çıkarır (çevrimiçi).
  Future<void> removeMember(
    LocalAccount teacher,
    String classId,
    String personId,
  ) => _rosterChange(
    teacher,
    classId,
    (client, token) => client.removeMember(token, classId, personId),
  );

  Future<T> _rosterChange<T>(
    LocalAccount teacher,
    String classId,
    Future<T> Function(HubClient client, String token) change,
  ) => teacherOnline(
    teacher,
    classId,
    change,
    refreshRoster: true,
    rejected: SignInProblem.rosterChangeRejected,
  );

  /// Öğretmenin sınıfı için hub'a çevrimiçi istek (roster, SMS, telefon).
  /// Belirteç bitmişse istek gönderilmez. [refreshRoster] ise ardından güncel
  /// roster indirilir.
  Future<T> teacherOnline<T>(
    LocalAccount teacher,
    String classId,
    Future<T> Function(HubClient client, String token) call, {
    bool refreshRoster = false,
    SignInProblem rejected = SignInProblem.requestRejected,
  }) async {
    if (teacher.role != MemberRole.teacher ||
        !teacher.classIds.contains(classId)) {
      throw SignInError(SignInProblem.notInRoster);
    }
    if (tokenState(teacher) is TokenExpired) {
      throw SignInError(SignInProblem.tokenExpired);
    }
    final token = teacher.token!;
    final client = _client();
    try {
      final result = await call(client, token);
      if (refreshRoster) {
        await _acceptRoster(_verifier(), await client.roster(token, classId));
      }
      return result;
    } on HubApiError catch (e) {
      if (e.status == 401) throw SignInError(SignInProblem.tokenExpired, e);
      if (e.status == 403) throw SignInError(SignInProblem.notInRoster, e);
      throw SignInError(rejected, e);
    } on HubUnreachable catch (e) {
      throw SignInError(SignInProblem.unreachable, e);
    } finally {
      client.close();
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
