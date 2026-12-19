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
  });

  factory HubPairing.fromJson(Map<String, Object?> j) => HubPairing(
    hubId: j['hubId']! as String,
    schoolName: j['schoolName']! as String,
    url: Uri.parse(j['url']! as String),
    caPem: j['caPem']! as String,
    caFingerprint: j['caFingerprint']! as String,
    rosterPublicKey: j['rosterPublicKey']! as String,
    rosterKeyId: j['rosterKeyId']! as String,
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

  HubPairing withUrl(Uri newUrl) => HubPairing(
    hubId: hubId,
    schoolName: schoolName,
    url: newUrl,
    caPem: caPem,
    caFingerprint: caFingerprint,
    rosterPublicKey: rosterPublicKey,
    rosterKeyId: rosterKeyId,
  );

  Map<String, Object?> toJson() => {
    'hubId': hubId,
    'schoolName': schoolName,
    'url': url.toString(),
    'caPem': caPem,
    'caFingerprint': caFingerprint,
    'rosterPublicKey': rosterPublicKey,
    'rosterKeyId': rosterKeyId,
  };
}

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

  /// Kişinin bu cihazdaki tüm verisini siler (roster'dan çıkarılınca, §3.2).
  /// Başka hesabın kullanmadığı roster'lar da silinir.
  void wipeAccount(String id) {
    _db.db.execute('begin');
    try {
      final gone = account(id);
      _db.db
        ..execute('delete from local_accounts where id = ?', [id])
        ..execute('delete from slices where person_id = ?', [id]);
      if (gone != null) {
        final stillUsed = {for (final a in accounts()) ...a.classIds};
        for (final c in gone.classIds) {
          if (!stillUsed.contains(c)) deleteRoster(c);
        }
      }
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
