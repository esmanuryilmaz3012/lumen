/// Tarayıcıdaki şifreli yerel veri (ADR-030). Açılışta belleğe yüklenir;
/// her değişiklik hemen şifreli depoya yazılır.
///
/// Kayıtlar: `device` (cihaz kimliği), `hub` (sabitlenen hub kimliği),
/// `meta` (son eşitleme), `account:<id>`, `class:<id>`.
library;

import 'dart:convert';
import 'dart:math';

import 'package:lumen_core/lumen_core.dart';

import 'kv_store.dart';

/// İlk girişte sabitlenen hub kimliği. Sonra değişirse giriş reddedilir.
class HubIdentity {
  const HubIdentity({
    required this.hubId,
    required this.schoolName,
    required this.rosterPublicKey,
    required this.rosterKeyId,
    required this.syncPublicKey,
  });

  factory HubIdentity.fromJson(Map<String, Object?> j) => HubIdentity(
    hubId: j['hubId']! as String,
    schoolName: j['schoolName']! as String,
    rosterPublicKey: j['rosterPublicKey']! as String,
    rosterKeyId: j['rosterKeyId']! as String,
    syncPublicKey: j['syncPublicKey']! as String,
  );

  final String hubId;
  final String schoolName;
  final String rosterPublicKey;
  final String rosterKeyId;
  final String syncPublicKey;

  /// Aynı hub mı? Okul adı değişebilir; kimlik ve anahtarlar değişemez.
  bool sameHubAs(HubIdentity other) =>
      hubId == other.hubId &&
      rosterPublicKey == other.rosterPublicKey &&
      rosterKeyId == other.rosterKeyId &&
      syncPublicKey == other.syncPublicKey;

  Map<String, Object?> toJson() => {
    'hubId': hubId,
    'schoolName': schoolName,
    'rosterPublicKey': rosterPublicKey,
    'rosterKeyId': rosterKeyId,
    'syncPublicKey': syncPublicKey,
  };
}

/// Bu tarayıcıda giriş yapmış öğretmen.
class WebAccount {
  WebAccount({
    required this.id,
    required this.username,
    required this.displayName,
    required this.classIds,
    required this.pinHash,
    this.token,
    this.tokenExpiresAt,
    this.failedAttempts = 0,
    this.lockedUntil,
    this.certificate,
  });

  factory WebAccount.fromJson(Map<String, Object?> j) => WebAccount(
    id: j['id']! as String,
    username: j['username']! as String,
    displayName: j['displayName']! as String,
    classIds: [for (final c in j['classIds']! as List<Object?>) c! as String],
    pinHash: j['pinHash']! as String,
    token: j['token'] as String?,
    tokenExpiresAt: _date(j['tokenExpiresAt']),
    failedAttempts: (j['failedAttempts'] as int?) ?? 0,
    lockedUntil: _date(j['lockedUntil']),
    certificate: j['certificate'] == null
        ? null
        : SignedDeviceCertificate.fromJson(
            j['certificate']! as Map<String, Object?>,
          ),
  );

  final String id;
  final String username;
  String displayName;
  List<String> classIds;
  String pinHash;
  String? token;
  DateTime? tokenExpiresAt;
  int failedAttempts;
  DateTime? lockedUntil;

  /// Hub'ın bu tarayıcıya verdiği cihaz sertifikası: `.lumen` göndermek için
  /// gerekir (ADR-016, ADR-032). Eşitlemede yenilenir.
  SignedDeviceCertificate? certificate;

  Map<String, Object?> toJson() => {
    'id': id,
    'username': username,
    'displayName': displayName,
    'classIds': classIds,
    'pinHash': pinHash,
    'token': token,
    'tokenExpiresAt': tokenExpiresAt?.toUtc().toIso8601String(),
    'failedAttempts': failedAttempts,
    'lockedUntil': lockedUntil?.toUtc().toIso8601String(),
    'certificate': certificate?.toJson(),
  };
}

/// Bir sınıfın yerel kopyası: imzalı roster, tam olay günlüğü (öğretmen
/// cihazı, ADR-010), hub'a gitmemiş olaylar ve hub sıra numarası.
class ClassData {
  ClassData({
    required this.classId,
    required this.name,
    this.roster,
    EventLog? log,
    Set<String>? pending,
    this.sinceSeq = 0,
  }) : log = log ?? EventLog(),
       pending = pending ?? {};

  factory ClassData.fromJson(Map<String, Object?> j) => ClassData(
    classId: j['classId']! as String,
    name: j['name']! as String,
    roster: j['roster'] == null
        ? null
        : SignedRoster.fromJson(j['roster']! as Map<String, Object?>),
    log: EventLog.fromJson(j['events']! as List<Object?>),
    pending: {for (final p in j['pending']! as List<Object?>) p! as String},
    sinceSeq: (j['sinceSeq'] as int?) ?? 0,
  );

  final String classId;
  String name;
  SignedRoster? roster;
  EventLog log;
  final Set<String> pending;
  int sinceSeq;

  List<Event> get pendingEvents => [
    for (final e in log.events)
      if (pending.contains(e.id)) e,
  ];

  Map<String, Object?> toJson() => {
    'classId': classId,
    'name': name,
    'roster': roster?.toJson(),
    'events': log.toJson(),
    'pending': pending.toList()..sort(),
    'sinceSeq': sinceSeq,
  };
}

enum SyncPath { lan, qr, file }

DateTime? _date(Object? v) => v is String ? DateTime.parse(v).toUtc() : null;

class LocalData {
  LocalData._(this._store);

  final EncryptedStore _store;

  String? _deviceId;
  List<int>? _signerSeed;

  /// Bu tarayıcının cihaz kimliği.
  String get deviceId => _deviceId!;
  HubIdentity? hub;
  DateTime? lastSyncAt;
  SyncPath? lastSyncPath;
  final Map<String, WebAccount> _accounts = {};
  final Map<String, ClassData> _classes = {};

  /// Kayıtlardan biri açılamazsa (anahtar kaybolmuş veya veri bozulmuş)
  /// yerel veri silinir; öğretmen hub'dan yeniden girer (ADR-015 ile aynı).
  bool wipedOnOpen = false;

  static Future<LocalData> open(EncryptedStore store) async {
    final d = LocalData._(store);
    try {
      await d._load();
    } on StoreDecryptError {
      for (final k in await store.keys()) {
        await store.delete(k);
      }
      d
        .._deviceId = null
        .._signerSeed = null
        ..hub = null
        ..lastSyncAt = null
        ..lastSyncPath = null
        .._accounts.clear()
        .._classes.clear()
        ..wipedOnOpen = true;
    }
    await d._ensureDevice();
    return d;
  }

  Future<void> _load() async {
    for (final key in await _store.keys()) {
      final v = await _store.read(key);
      if (v is! Map<String, Object?>) continue;
      if (key == 'device') {
        _deviceId = v['deviceId']! as String;
        final seed = v['signerSeed'] as String?;
        _signerSeed = seed == null ? null : base64.decode(seed);
      } else if (key == 'hub') {
        hub = HubIdentity.fromJson(v);
      } else if (key == 'meta') {
        lastSyncAt = _date(v['lastSyncAt']);
        final p = v['lastSyncPath'] as String?;
        lastSyncPath = p == null ? null : SyncPath.values.byName(p);
      } else if (key.startsWith('account:')) {
        final a = WebAccount.fromJson(v);
        _accounts[a.id] = a;
      } else if (key.startsWith('class:')) {
        final c = ClassData.fromJson(v);
        _classes[c.classId] = c;
      }
    }
  }

  Future<void> _ensureDevice() async {
    if (_deviceId != null) return;
    // Tarayıcı başına bir kez; HLC düğüm adı ve olay id'lerinin öneki.
    final rnd = Random.secure();
    final hex = [
      for (var i = 0; i < 8; i++)
        rnd.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
    _deviceId = 'web-$hex';
    await _saveDevice();
  }

  Future<void> _saveDevice() => _store.write('device', {
    'deviceId': _deviceId,
    if (_signerSeed != null) 'signerSeed': base64.encode(_signerSeed!),
  });

  /// Tarayıcının Ed25519 imza anahtarı (`.lumen` paketini imzalar). Tohum
  /// şifreli depoda durur; yoksa üretilir.
  Future<DeviceSigner> deviceSigner() async {
    final seed = _signerSeed;
    if (seed != null) return DeviceSigner.fromSeed(seed);
    final signer = await DeviceSigner.generate();
    _signerSeed = signer.seed;
    await _saveDevice();
    return signer;
  }

  // ----------------------------------------------------------------- hub

  Future<void> saveHub(HubIdentity h) async {
    hub = h;
    await _store.write('hub', h.toJson());
  }

  // ------------------------------------------------------------- hesaplar

  List<WebAccount> get accounts =>
      _accounts.values.toList()
        ..sort((a, b) => a.displayName.compareTo(b.displayName));

  WebAccount? account(String id) => _accounts[id];

  Future<void> saveAccount(WebAccount a) async {
    _accounts[a.id] = a;
    await _store.write('account:${a.id}', a.toJson());
  }

  /// Hesabı ve başka hesabın kullanmadığı sınıf verisini siler (§3.2).
  Future<void> wipeAccount(String id) async {
    final a = _accounts.remove(id);
    await _store.delete('account:$id');
    if (a != null) await dropUnusedClasses(a.classIds);
  }

  // -------------------------------------------------------------- sınıflar

  ClassData? classData(String id) => _classes[id];

  ClassData classOrNew(String id, String name) =>
      _classes.putIfAbsent(id, () => ClassData(classId: id, name: name));

  Future<void> saveClass(ClassData c) async {
    _classes[c.classId] = c;
    await _store.write('class:${c.classId}', c.toJson());
  }

  /// Hiçbir hesabın öğretmeni olmadığı sınıfların verisi bu tarayıcıda
  /// kalmaz (ADR-010).
  Future<void> dropUnusedClasses(Iterable<String> candidates) async {
    final used = {for (final a in _accounts.values) ...a.classIds};
    for (final id in candidates) {
      if (used.contains(id)) continue;
      _classes.remove(id);
      await _store.delete('class:$id');
    }
  }

  // ---------------------------------------------------------------- meta

  Future<void> markSynced(DateTime at, SyncPath path) async {
    lastSyncAt = at.toUtc();
    lastSyncPath = path;
    await _store.write('meta', {
      'lastSyncAt': lastSyncAt!.toIso8601String(),
      'lastSyncPath': path.name,
    });
  }
}
