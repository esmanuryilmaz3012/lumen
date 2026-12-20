/// Hub'ın kalıcı durumu: hesaplar, oturumlar, sınıflar, imzalı roster'lar,
/// davet kodları, veli telefonları, SMS kuyruğu ve gateway'ler. Veri anahtarıyla (DEK) şifreli tek dosyada, atomik yazılır.
library;

import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:lumen_core/lumen_core.dart';

import '../crypto/keystore.dart' show writeAtomic;
import '../crypto/sealed.dart' as sealed;

enum AccountRole { admin, teacher }

class Account {
  Account({
    required this.id,
    required this.username,
    required this.displayName,
    required this.role,
    required this.passwordHash,
    required this.pinHash,
    this.failedAttempts = 0,
    this.lockedUntil,
  });

  factory Account.fromJson(Map<String, Object?> j) => Account(
        id: j['id'] as String,
        username: j['username'] as String,
        displayName: j['displayName'] as String,
        role: AccountRole.values.byName(j['role'] as String),
        passwordHash: j['passwordHash'] as String,
        pinHash: j['pinHash'] as String,
        failedAttempts: (j['failedAttempts'] as int?) ?? 0,
        lockedUntil: j['lockedUntil'] == null
            ? null
            : DateTime.parse(j['lockedUntil'] as String),
      );

  final String id;
  final String username;
  final String displayName;
  final AccountRole role;
  final String passwordHash;
  final String pinHash;
  int failedAttempts;
  DateTime? lockedUntil;

  Map<String, Object?> toJson() => {
        'id': id,
        'username': username,
        'displayName': displayName,
        'role': role.name,
        'passwordHash': passwordHash,
        'pinHash': pinHash,
        'failedAttempts': failedAttempts,
        'lockedUntil': lockedUntil?.toUtc().toIso8601String(),
      };

  Map<String, Object?> toPublicJson() => {
        'id': id,
        'username': username,
        'displayName': displayName,
        'role': role.name,
      };
}

/// Öğrenci veya veli oturumunun sahibi (roster üyesi; hub hesabı değil).
class MemberSubject {
  const MemberSubject({
    required this.classId,
    required this.personId,
    required this.role,
  });

  factory MemberSubject.fromJson(Map<String, Object?> j) => MemberSubject(
        classId: j['classId'] as String,
        personId: j['personId'] as String,
        role: MemberRole.values.byName(j['role'] as String),
      );

  final String classId;
  final String personId;
  final MemberRole role;

  Map<String, Object?> toJson() => {
        'classId': classId,
        'personId': personId,
        'role': role.name,
      };
}

/// Oturum: bir hub hesabına (admin/öğretmen), bir roster üyesine ya da bir
/// SMS gateway telefonuna aittir.
class Session {
  Session({
    required this.tokenHash,
    required this.expiresAt,
    this.accountId,
    this.member,
    this.gatewayId,
  }) : assert(
          [accountId, member, gatewayId].where((x) => x != null).length == 1,
          'oturum tek bir sahibe (hesap, üye veya gateway) ait olmalı',
        );

  factory Session.fromJson(Map<String, Object?> j) => Session(
        tokenHash: j['tokenHash'] as String,
        accountId: j['accountId'] as String?,
        member: j['member'] == null
            ? null
            : MemberSubject.fromJson(j['member'] as Map<String, Object?>),
        gatewayId: j['gatewayId'] as String?,
        expiresAt: DateTime.parse(j['expiresAt'] as String),
      );

  /// Diskte belirtecin kendisi değil, anahtarlı özeti tutulur.
  final String tokenHash;
  final String? accountId;
  final MemberSubject? member;

  /// SMS gateway telefonunun oturumu (ADR-041); yalnızca `/gateway/*` açar.
  final String? gatewayId;
  final DateTime expiresAt;

  Map<String, Object?> toJson() => {
        'tokenHash': tokenHash,
        if (accountId != null) 'accountId': accountId,
        if (member != null) 'member': member!.toJson(),
        if (gatewayId != null) 'gatewayId': gatewayId,
        'expiresAt': expiresAt.toUtc().toIso8601String(),
      };
}

class ClassInfo {
  ClassInfo({required this.id, required this.name, required this.teacherIds});

  factory ClassInfo.fromJson(Map<String, Object?> j) => ClassInfo(
        id: j['id'] as String,
        name: j['name'] as String,
        teacherIds: [
          for (final t in j['teacherIds'] as List<Object?>) t as String
        ],
      );

  final String id;
  final String name;
  final List<String> teacherIds;

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'teacherIds': teacherIds,
      };
}

/// Yedekten geri yükleme sonrası kurtarma dönemi (ADR-044). Bu dönemde
/// öğretmen cihazları yedekten sonraki olayları ve son imzalı roster'ı geri
/// gönderebilir.
class RecoveryInfo {
  const RecoveryInfo({required this.epoch, required this.startedAt});

  factory RecoveryInfo.fromJson(Map<String, Object?> j) => RecoveryInfo(
        epoch: j['epoch']! as String,
        startedAt: DateTime.parse(j['startedAt']! as String),
      );

  /// Kurtarma süresi: admin daha önce bitirmezse.
  static const lifetime = Duration(days: 30);

  /// Her geri yüklemede yeni; cihazlar bu değer değişince bir kez gönderir.
  final String epoch;
  final DateTime startedAt;

  DateTime get expiresAt => startedAt.add(lifetime);
  bool isActive(DateTime now) => now.isBefore(expiresAt);

  Map<String, Object?> toJson() => {
        'epoch': epoch,
        'startedAt': startedAt.toUtc().toIso8601String(),
      };
}

/// Öğrenci veya veli için tek kullanımlık davet kodu (aktivasyon Adım 4'te).
class Invite {
  Invite({
    required this.codeHash,
    required this.classId,
    required this.personId,
    required this.expiresAt,
    this.usedAt,
  });

  /// Kullanılmamış ve süresi dolmamış mı?
  bool isActive(DateTime now) => usedAt == null && now.isBefore(expiresAt);

  factory Invite.fromJson(Map<String, Object?> j) => Invite(
        codeHash: j['codeHash'] as String,
        classId: j['classId'] as String,
        personId: j['personId'] as String,
        expiresAt: DateTime.parse(j['expiresAt'] as String),
        usedAt:
            j['usedAt'] == null ? null : DateTime.parse(j['usedAt'] as String),
      );

  final String codeHash;
  final String classId;
  final String personId;
  final DateTime expiresAt;
  DateTime? usedAt;

  Map<String, Object?> toJson() => {
        'codeHash': codeHash,
        'classId': classId,
        'personId': personId,
        'expiresAt': expiresAt.toUtc().toIso8601String(),
        'usedAt': usedAt?.toUtc().toIso8601String(),
      };
}

/// Kuyruktaki SMS ve gateway kirası (ADR-040, ADR-041).
///
/// Gateway'e verilen mesaj [leaseUntil] zamanına kadar başka bir gateway'e
/// verilmez. Durum bildirimi gelmezse kira dolar ve mesaj yeniden verilir.
class QueuedSms {
  QueuedSms(this.draft, {this.leaseUntil, this.gatewayId});

  factory QueuedSms.fromJson(Map<String, Object?> j) => QueuedSms(
        SmsDraft.fromJson(j['draft']! as Map<String, Object?>),
        leaseUntil: j['leaseUntil'] == null
            ? null
            : DateTime.parse(j['leaseUntil'] as String),
        gatewayId: j['gatewayId'] as String?,
      );

  SmsDraft draft;
  DateTime? leaseUntil;
  String? gatewayId;

  Map<String, Object?> toJson() => {
        'draft': draft.toJson(),
        if (leaseUntil != null)
          'leaseUntil': leaseUntil!.toUtc().toIso8601String(),
        if (gatewayId != null) 'gatewayId': gatewayId,
      };
}

/// Eşleşmiş SMS gateway telefonu (ADR-041).
class GatewayDevice {
  GatewayDevice({
    required this.id,
    required this.name,
    required this.pairedAt,
    this.lastSeenAt,
  });

  factory GatewayDevice.fromJson(Map<String, Object?> j) => GatewayDevice(
        id: j['id'] as String,
        name: j['name'] as String,
        pairedAt: DateTime.parse(j['pairedAt'] as String),
        lastSeenAt: j['lastSeenAt'] == null
            ? null
            : DateTime.parse(j['lastSeenAt'] as String),
      );

  final String id;
  final String name;
  final DateTime pairedAt;
  DateTime? lastSeenAt;

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'pairedAt': pairedAt.toUtc().toIso8601String(),
        'lastSeenAt': lastSeenAt?.toUtc().toIso8601String(),
      };
}

/// Veli telefonunun anahtarı: kişi id'leri yalnızca sınıf içinde tekildir.
String contactKey(String classId, String personId) => '$classId/$personId';

class HubState {
  HubState({
    required this.hubId,
    required this.schoolName,
    List<Account>? accounts,
    List<Session>? sessions,
    List<ClassInfo>? classes,
    Map<String, SignedRoster>? rosters,
    List<Invite>? invites,
    Map<String, String>? contacts,
    List<QueuedSms>? smsQueue,
    List<GatewayDevice>? gateways,
    this.recovery,
  })  : accounts = accounts ?? [],
        sessions = sessions ?? [],
        classes = classes ?? [],
        rosters = rosters ?? {},
        invites = invites ?? [],
        contacts = contacts ?? {},
        smsQueue = smsQueue ?? [],
        gateways = gateways ?? [];

  factory HubState.fromJson(Map<String, Object?> j) => HubState(
        hubId: j['hubId'] as String,
        schoolName: j['schoolName'] as String,
        accounts: [
          for (final a in j['accounts'] as List<Object?>)
            Account.fromJson(a as Map<String, Object?>),
        ],
        sessions: [
          for (final s in j['sessions'] as List<Object?>)
            Session.fromJson(s as Map<String, Object?>),
        ],
        classes: [
          for (final c in j['classes'] as List<Object?>)
            ClassInfo.fromJson(c as Map<String, Object?>),
        ],
        rosters: {
          for (final e in (j['rosters'] as Map<String, Object?>).entries)
            e.key: SignedRoster.fromJson(e.value as Map<String, Object?>),
        },
        invites: [
          for (final i in j['invites'] as List<Object?>)
            Invite.fromJson(i as Map<String, Object?>),
        ],
        // Adım 8 öncesi durum dosyalarında bu alanlar yoktur.
        contacts: {
          for (final e
              in ((j['contacts'] as Map<String, Object?>?) ?? const {}).entries)
            e.key: e.value! as String,
        },
        smsQueue: [
          for (final q in (j['smsQueue'] as List<Object?>?) ?? const [])
            QueuedSms.fromJson(q! as Map<String, Object?>),
        ],
        gateways: [
          for (final g in (j['gateways'] as List<Object?>?) ?? const [])
            GatewayDevice.fromJson(g! as Map<String, Object?>),
        ],
        recovery: j['recovery'] == null
            ? null
            : RecoveryInfo.fromJson(j['recovery']! as Map<String, Object?>),
      );

  final String hubId;
  final String schoolName;
  final List<Account> accounts;
  final List<Session> sessions;
  final List<ClassInfo> classes;
  final Map<String, SignedRoster> rosters;
  final List<Invite> invites;

  /// Veli telefonları, E.164 (ADR-040). Roster'a ve cihazlara gitmez.
  final Map<String, String> contacts;
  final List<QueuedSms> smsQueue;
  final List<GatewayDevice> gateways;

  /// Yedekten geri yüklendiyse kurtarma dönemi (ADR-044); yoksa `null`.
  RecoveryInfo? recovery;

  QueuedSms? smsById(String id) {
    for (final q in smsQueue) {
      if (q.draft.id == id) return q;
    }
    return null;
  }

  GatewayDevice? gatewayById(String id) {
    for (final g in gateways) {
      if (g.id == id) return g;
    }
    return null;
  }

  Account? accountById(String id) {
    for (final a in accounts) {
      if (a.id == id) return a;
    }
    return null;
  }

  Account? accountByUsername(String username) {
    for (final a in accounts) {
      if (a.username == username) return a;
    }
    return null;
  }

  ClassInfo? classById(String id) {
    for (final c in classes) {
      if (c.id == id) return c;
    }
    return null;
  }

  Map<String, Object?> toJson() => {
        'hubId': hubId,
        'schoolName': schoolName,
        'accounts': [for (final a in accounts) a.toJson()],
        'sessions': [for (final s in sessions) s.toJson()],
        'classes': [for (final c in classes) c.toJson()],
        'rosters': {for (final e in rosters.entries) e.key: e.value.toJson()},
        'invites': [for (final i in invites) i.toJson()],
        'contacts': contacts,
        'smsQueue': [for (final q in smsQueue) q.toJson()],
        'gateways': [for (final g in gateways) g.toJson()],
        if (recovery != null) 'recovery': recovery!.toJson(),
      };
}

/// Durumu şifreli dosyada tutar; yazımlar sıraya alınır.
class HubStateStore {
  HubStateStore._(this._file, this._key, this.state);

  static const _aad = 'lumen-hub-state-v1';

  static Future<HubStateStore> create(
    File file,
    SecretKey key,
    HubState state,
  ) async {
    final store = HubStateStore._(file, key, state);
    await store.save();
    return store;
  }

  static Future<HubStateStore> load(File file, SecretKey key) async {
    final json = await sealed.openJson(
      key,
      await file.readAsBytes(),
      aad: _aad.codeUnits,
    );
    return HubStateStore._(
      file,
      key,
      HubState.fromJson(json! as Map<String, Object?>),
    );
  }

  final File _file;
  final SecretKey _key;
  final HubState state;
  Future<void> _tail = Future.value();

  /// Her kayıttan sonra çağrılır (sürekli yedek, ADR-044).
  void Function()? onWrite;

  /// Durum dosyasını, yazma kuyruğunda bekleyerek tutarlı biçimde kopyalar.
  Future<void> snapshotTo(File target) {
    final result = _tail.then((_) => _file.copy(target.path));
    _tail = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<void> save() {
    final result = _tail.then((_) async {
      final data = await sealed.sealJson(
        _key,
        state.toJson(),
        aad: _aad.codeUnits,
      );
      await writeAtomic(_file, data);
      onWrite?.call();
    });
    _tail = result.then((_) {}, onError: (_) {});
    return result;
  }
}
