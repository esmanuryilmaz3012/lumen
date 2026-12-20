/// Şifreli veritabanı üzerindeki tipli erişim: ayarlar, hub eşleşmesi,
/// imzalı roster'lar, yerel hesaplar ve imzalı kesitler.
library;

import 'dart:convert';
import 'dart:math';

import 'package:lumen_core/lumen_core.dart';

import 'local_db.dart';

/// Eşleşmede sabitlenen hub bilgileri. Güven zinciri:
/// QR'daki parmak izi → CA → TLS → `/hub-info` → roster açık anahtarı.
class HubPairing {
  const HubPairing({
    required this.hubId,
    required this.schoolName,
    required this.url,
    required this.caPem,
    required this.caFingerprint,
    required this.rosterPublicKey,
    required this.rosterKeyId,
    this.syncPublicKey,
    this.restoreEpoch,
  });

  factory HubPairing.fromJson(Map<String, Object?> j) => HubPairing(
    hubId: j['hubId']! as String,
    schoolName: j['schoolName']! as String,
    url: Uri.parse(j['url']! as String),
    caPem: j['caPem']! as String,
    caFingerprint: j['caFingerprint']! as String,
    rosterPublicKey: j['rosterPublicKey']! as String,
    rosterKeyId: j['rosterKeyId']! as String,
    syncPublicKey: j['syncPublicKey'] as String?,
    restoreEpoch: j['restoreEpoch'] as String?,
  );

  final String hubId;
  final String schoolName;

  /// `https://<adres>:8443`
  final Uri url;
  final String caPem;
  final String caFingerprint;

  /// Base64 Ed25519 açık anahtarı.
  final String rosterPublicKey;
  final String rosterKeyId;

  /// Base64 X25519 eşitleme anahtarı (ADR-016). Adım 4'te eşleşmiş
  /// cihazlarda yoktur; ilk eşitlemede sabitlenmiş TLS ile alınır.
  final String? syncPublicKey;

  /// Hub'ın yedekten açıldığında başlattığı ve bu cihazın kurtarma adımını
  /// tamamladığı son kurtarma dönemi (ADR-044, ADR-021). Hiç olmadıysa `null`.
  final String? restoreEpoch;

  HubPairing withUrl(Uri newUrl) => _copy(url: newUrl);

  HubPairing withSyncPublicKey(String key) => _copy(syncPublicKey: key);

  HubPairing withRestoreEpoch(String epoch) => _copy(restoreEpoch: epoch);

  HubPairing _copy({Uri? url, String? syncPublicKey, String? restoreEpoch}) =>
      HubPairing(
        hubId: hubId,
        schoolName: schoolName,
        url: url ?? this.url,
        caPem: caPem,
        caFingerprint: caFingerprint,
        rosterPublicKey: rosterPublicKey,
        rosterKeyId: rosterKeyId,
        syncPublicKey: syncPublicKey ?? this.syncPublicKey,
        restoreEpoch: restoreEpoch ?? this.restoreEpoch,
      );

  Map<String, Object?> toJson() => {
    'hubId': hubId,
    'schoolName': schoolName,
    'url': url.toString(),
    'caPem': caPem,
    'caFingerprint': caFingerprint,
    'rosterPublicKey': rosterPublicKey,
    'rosterKeyId': rosterKeyId,
    if (syncPublicKey != null) 'syncPublicKey': syncPublicKey,
    if (restoreEpoch != null) 'restoreEpoch': restoreEpoch,
  };
}

/// Son eşitlemenin yolu (§2.2): ekranda "Son eşitleme: … (Yerel ağ)".
enum SyncPath { lan, qr, file }

/// Bu cihazda kayıtlı bir kişi. PIN yalnızca Argon2id özeti olarak durur.
class LocalAccount {
  LocalAccount({
    required this.id,
    required this.role,
    required this.displayName,
    required this.classIds,
    required this.pinHash,
    this.username,
    this.className,
    this.failedAttempts = 0,
    this.lockedUntil,
    this.token,
    this.tokenExpiresAt,
  });

  factory LocalAccount.fromJson(Map<String, Object?> j) => LocalAccount(
    id: j['id']! as String,
    role: MemberRole.values.byName(j['role']! as String),
    displayName: j['displayName']! as String,
    classIds: [for (final c in j['classIds']! as List<Object?>) c! as String],
    pinHash: j['pinHash']! as String,
    username: j['username'] as String?,
    className: j['className'] as String?,
    failedAttempts: j['failedAttempts'] as int? ?? 0,
    lockedUntil: _date(j['lockedUntil']),
    token: j['token'] as String?,
    tokenExpiresAt: _date(j['tokenExpiresAt']),
  );

  /// Roster'daki kişi id'si (öğretmende hub hesap id'si; ikisi aynıdır).
  final String id;
  final MemberRole role;
  String displayName;
  List<String> classIds;
  String pinHash;

  /// Yalnızca öğretmen.
  final String? username;

  /// Öğrenci/veli için sınıf adı (aktivasyonda gelir).
  String? className;
  int failedAttempts;
  DateTime? lockedUntil;

  /// Hub oturum belirteci. Veritabanı şifreli olduğu için burada durabilir.
  String? token;
  DateTime? tokenExpiresAt;

  Map<String, Object?> toJson() => {
    'id': id,
    'role': role.name,
    'displayName': displayName,
    'classIds': classIds,
    'pinHash': pinHash,
    if (username != null) 'username': username,
    if (className != null) 'className': className,
    'failedAttempts': failedAttempts,
    if (lockedUntil != null) 'lockedUntil': lockedUntil!.toIso8601String(),
    if (token != null) 'token': token,
    if (tokenExpiresAt != null)
      'tokenExpiresAt': tokenExpiresAt!.toIso8601String(),
  };
}

DateTime? _date(Object? v) => v == null ? null : DateTime.parse(v as String);

class LocalStore {
  LocalStore(this._db);

  final LocalDb _db;

  // ------------------------------------------------------------- ayarlar

  String? setting(String key) {
    final rows = _db.db.select('select value from settings where key = ?', [
      key,
    ]);
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  void setSetting(String key, String? value) {
    if (value == null) {
      _db.db.execute('delete from settings where key = ?', [key]);
    } else {
      _db.db.execute(
        'insert into settings(key, value) values (?, ?) '
        'on conflict(key) do update set value = excluded.value',
        [key, value],
      );
    }
  }

  String? get language => setting('language');
  set language(String? code) => setSetting('language', code);

  /// Cihazın kalıcı kimliği (HLC ve olay yazarı için).
  String get deviceId {
    final existing = setting('deviceId');
    if (existing != null) return existing;
    final rnd = Random.secure();
    final id =
        'cihaz-${List.generate(8, (_) => rnd.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}';
    setSetting('deviceId', id);
    return id;
  }

  DateTime? get lastSync => _date(setting('lastSync'));
  set lastSync(DateTime? t) => setSetting('lastSync', t?.toIso8601String());

  SyncPath? get lastSyncPath {
    final v = setting('lastSyncPath');
    return v == null ? null : SyncPath.values.asNameMap()[v];
  }

  /// Cihazın Ed25519 imza anahtarının tohumu (QR ve dosya aktarımı,
  /// ADR-016). Veritabanı şifreli olduğu için burada durur (ADR-015).
  List<int>? get deviceSignerSeed {
    final v = setting('deviceSignerSeed');
    return v == null ? null : base64Decode(v);
  }

  set deviceSignerSeed(List<int>? seed) =>
      setSetting('deviceSignerSeed', seed == null ? null : base64Encode(seed));

  /// Hesabın hub imzalı cihaz sertifikası; her LAN eşitlemesinde yenilenir.
  SignedDeviceCertificate? deviceCertificate(String accountId) {
    final v = setting('deviceCert:$accountId');
    return v == null
        ? null
        : SignedDeviceCertificate.fromJson(
            jsonDecode(v) as Map<String, Object?>,
          );
  }

  void saveDeviceCertificate(String accountId, SignedDeviceCertificate c) =>
      setSetting('deviceCert:$accountId', jsonEncode(c.toJson()));

  /// Öğretmenin sınıf adı (hub `/classes`); bilinmiyorsa `null`.
  String? className(String classId) => setting('className:$classId');

  void saveClassName(String classId, String name) =>
      setSetting('className:$classId', name);

  /// Bir eşitleme tamamlandı.
  void markSynced(DateTime at, SyncPath path) {
    lastSync = at;
    setSetting('lastSyncPath', path.name);
  }

  /// Başka bir hub'a geçilince eski hub'ın son eşitleme bilgisi silinir.
  void clearSyncInfo() {
    lastSync = null;
    setSetting('lastSyncPath', null);
  }

  // ------------------------------------------------------- hub eşleşmesi

  HubPairing? get pairing {
    final rows = _db.db.select('select json from hub_pairing where id = 1');
    return rows.isEmpty
        ? null
        : HubPairing.fromJson(
            jsonDecode(rows.first['json'] as String) as Map<String, Object?>,
          );
  }

  void savePairing(HubPairing p) => _db.db.execute(
    'insert into hub_pairing(id, json) values (1, ?) '
    'on conflict(id) do update set json = excluded.json',
    [jsonEncode(p.toJson())],
  );

  // ------------------------------------------------------------ roster'lar

  SignedRoster? roster(String classId) {
    final rows = _db.db.select('select json from rosters where class_id = ?', [
      classId,
    ]);
    return rows.isEmpty
        ? null
        : SignedRoster.fromJson(
            jsonDecode(rows.first['json'] as String) as Map<String, Object?>,
          );
  }

  void saveRoster(SignedRoster r) => _db.db.execute(
    'insert into rosters(class_id, json) values (?, ?) '
    'on conflict(class_id) do update set json = excluded.json',
    [r.roster.classId, jsonEncode(r.toJson())],
  );

  void deleteRoster(String classId) =>
      _db.db.execute('delete from rosters where class_id = ?', [classId]);

  // ------------------------------------------------------- yerel hesaplar

  List<LocalAccount> accounts() => [
    for (final row in _db.db.select('select json from local_accounts'))
      LocalAccount.fromJson(
        jsonDecode(row['json'] as String) as Map<String, Object?>,
      ),
  ];

  LocalAccount? account(String id) {
    final rows = _db.db.select('select json from local_accounts where id = ?', [
      id,
    ]);
    return rows.isEmpty
        ? null
        : LocalAccount.fromJson(
            jsonDecode(rows.first['json'] as String) as Map<String, Object?>,
          );
  }

  void saveAccount(LocalAccount a) => _db.db.execute(
    'insert into local_accounts(id, json) values (?, ?) '
    'on conflict(id) do update set json = excluded.json',
    [a.id, jsonEncode(a.toJson())],
  );

  // -------------------------------------------------------------- kesitler

  SignedSlice? slice(String personId) {
    final rows = _db.db.select('select json from slices where person_id = ?', [
      personId,
    ]);
    return rows.isEmpty
        ? null
        : SignedSlice.fromJson(
            jsonDecode(rows.first['json'] as String) as Map<String, Object?>,
          );
  }

  void saveSlice(String personId, SignedSlice s) => _db.db.execute(
    'insert into slices(person_id, json) values (?, ?) '
    'on conflict(person_id) do update set json = excluded.json',
    [personId, jsonEncode(s.toJson())],
  );

  // ---------------------------------------------------------------- olaylar

  /// Sınıfın bu cihazdaki olay günlüğü.
  EventLog eventLog(String classId) => EventLog([
    for (final row in _db.db.select(
      'select json from events where class_id = ?',
      [classId],
    ))
      _event(row['json'] as String),
  ]);

  /// Hub'a henüz iletilmemiş olaylar, yazılış sırasıyla.
  List<Event> pendingEvents(String classId) => [
    for (final row in _db.db.select(
      'select json from events where class_id = ? and pending = 1',
      [classId],
    ))
      _event(row['json'] as String),
  ]..sort((a, b) => a.compareOrder(b));

  int pendingCount() =>
      _db.db
              .select('select count(*) c from events where pending = 1')
              .first['c']
          as int;

  /// Bu cihazda yazılan veya QR/dosyayla gelen olaylar: hub'a gönderilecek.
  /// Aynı id farklı içerikle zaten varsa [EventConflictError] (sessizce
  /// ezilmez); aynısı varsa yok sayılır.
  void addLocalEvents(String classId, Iterable<Event> events) {
    for (final e in events) {
      final existing = _eventById(classId, e.id);
      if (existing != null) {
        if (existing.canonical != e.canonical) {
          throw EventConflictError(existing, e);
        }
        continue;
      }
      _db.db.execute(
        'insert into events(class_id, id, json, pending) values (?, ?, ?, 1)',
        [classId, e.id, jsonEncode(e.toJson())],
      );
    }
  }

  /// Hub'dan gelen olaylar. Hub sınıfın asıl kaydıdır: aynı id yerelde farklı
  /// içerikle varsa (hub onu reddetmiştir) hub'ınki yazılır.
  void applyHubEvents(String classId, Iterable<Event> events) {
    for (final e in events) {
      _db.db.execute(
        'insert into events(class_id, id, json, pending) values (?, ?, ?, 0) '
        'on conflict(class_id, id) do update set json = excluded.json, '
        'pending = 0',
        [classId, e.id, jsonEncode(e.toJson())],
      );
    }
  }

  void markSent(String classId, Iterable<String> ids) {
    for (final id in ids) {
      _db.db.execute(
        'update events set pending = 0 where class_id = ? and id = ?',
        [classId, id],
      );
    }
  }

  /// Hub'ın reddettiği olaylar yerel günlükten çıkarılır.
  void deleteEvents(String classId, Iterable<String> ids) {
    for (final id in ids) {
      _db.db.execute(
        'delete from events where class_id = ? and id = ? and pending = 1',
        [classId, id],
      );
    }
  }

  /// Hub'dan alınan son sıra numarası (sınıf başına).
  int hubSeq(String classId) {
    final rows = _db.db.select(
      'select hub_seq from sync_state where class_id = ?',
      [classId],
    );
    return rows.isEmpty ? 0 : rows.first['hub_seq'] as int;
  }

  void setHubSeq(String classId, int seq) => _db.db.execute(
    'insert into sync_state(class_id, hub_seq) values (?, ?) '
    'on conflict(class_id) do update set hub_seq = excluded.hub_seq',
    [classId, seq],
  );

  Event? _eventById(String classId, String id) {
    final rows = _db.db.select(
      'select json from events where class_id = ? and id = ?',
      [classId, id],
    );
    return rows.isEmpty ? null : _event(rows.first['json'] as String);
  }

  static Event _event(String json) =>
      Event.fromJson(jsonDecode(json) as Map<String, Object?>);

  /// Sınıfın roster'ı, olayları ve eşitleme konumu silinir.
  void _deleteClass(String classId) {
    deleteRoster(classId);
    _db.db
      ..execute('delete from events where class_id = ?', [classId])
      ..execute('delete from sync_state where class_id = ?', [classId]);
  }

  /// Hiçbir yerel hesabın artık kullanmadığı sınıfların verisini siler
  /// (öğretmen sınıftan çıkarıldı, ADR-010).
  void dropUnusedClasses(Iterable<String> classIds) {
    final stillUsed = {for (final a in accounts()) ...a.classIds};
    for (final c in classIds) {
      if (!stillUsed.contains(c)) _deleteClass(c);
    }
  }

  /// Kişinin bu cihazdaki tüm verisini siler (roster'dan çıkarılınca, §3.2).
  /// Başka hesabın kullanmadığı sınıfların roster'ı ve olayları da silinir.
  void wipeAccount(String id) {
    _db.db.execute('begin');
    try {
      final gone = account(id);
      _db.db
        ..execute('delete from local_accounts where id = ?', [id])
        ..execute('delete from slices where person_id = ?', [id])
        ..execute('delete from settings where key = ?', ['deviceCert:$id']);
      if (gone != null) dropUnusedClasses(gone.classIds);
      _db.db.execute('commit');
    } catch (_) {
      _db.db.execute('rollback');
      rethrow;
    }
  }

  /// Çoklu yazmayı tek işlemde yapar.
  T transaction<T>(T Function() body) {
    _db.db.execute('begin');
    try {
      final r = body();
      _db.db.execute('commit');
      return r;
    } catch (_) {
      _db.db.execute('rollback');
      rethrow;
    }
  }
}
