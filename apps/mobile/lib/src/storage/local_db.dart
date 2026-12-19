/// Şifreli yerel veritabanı: SQLite3MultipleCiphers (ADR-015).
///
/// `sqlite3` paketi, kök `pubspec.yaml`'daki `hooks.user_defines` ayarıyla
/// şifreleme destekli SQLite derlemesini paketler. Açılışta bu derlemenin
/// gerçekten yüklendiği denetlenir: Dart, yerel kütüphane yüklenemezse sessizce
/// sistemin şifresiz SQLite'ına düşebilir. O durumda veritabanı açılmaz.
library;

import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

import 'db_key_store.dart';

class LocalDbError implements Exception {
  LocalDbError(this.message);
  final String message;
  @override
  String toString() => 'LocalDbError: $message';
}

/// Şema sürümleri. Yeni sürüm yalnızca sona eklenir; eskiler değişmez.
const _migrations = <List<String>>[
  // 1: Adım 4
  [
    'create table settings (key text primary key, value text not null)',
    'create table hub_pairing (id integer primary key check (id = 1), '
        'json text not null)',
    'create table rosters (class_id text primary key, json text not null)',
    'create table local_accounts (id text primary key, json text not null)',
    'create table slices (person_id text primary key, json text not null)',
  ],
  // 2: Adım 5 — olay günlüğü ve hub eşitleme konumu
  [
    // pending = 1: hub'a henüz iletilmedi.
    'create table events (class_id text not null, id text not null, '
        'json text not null, pending integer not null default 0, '
        'primary key (class_id, id))',
    'create index events_pending on events(class_id) where pending = 1',
    'create table sync_state (class_id text primary key, '
        'hub_seq integer not null)',
  ],
];

class LocalDb {
  LocalDb._(this.db);

  final Database db;

  /// [key] ile açar (dosya yoksa oluşturur) ve şemayı günceller.
  /// Anahtar yanlışsa veya şifreleme desteği yoksa [LocalDbError].
  static LocalDb open(String path, List<int> key) {
    if (key.length != 32) {
      throw LocalDbError('anahtar 32 bayt olmalı');
    }
    final db = sqlite3.open(path);
    try {
      // Şifreleme desteği olan derlemede bu pragma şifre adını döndürür;
      // sıradan SQLite bilinmeyen pragmayı sessizce yok sayar.
      final cipher = db.select('pragma cipher');
      if (cipher.isEmpty) {
        throw LocalDbError(
          'şifreleme desteği olan SQLite yüklenemedi; veritabanı açılmadı',
        );
      }
      final hex = key.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
      db.execute("pragma hexkey = '$hex'");
      try {
        db.select('select count(*) from sqlite_master');
      } on SqliteException {
        throw LocalDbError('veritabanı anahtarı yanlış veya dosya bozuk');
      }
      db
        ..execute('pragma foreign_keys = on')
        ..execute('pragma journal_mode = wal');
      _migrate(db);
      return LocalDb._(db);
    } catch (_) {
      db.close();
      rethrow;
    }
  }

  /// Uygulamanın kullandığı açılış: anahtar güvenli depoda yoksa üretilir.
  ///
  /// Anahtar kaybolmuş ama dosya duruyorsa (ör. uygulama verisi kısmen
  /// silinmiş), eski dosya okunamaz: silinir ve boş veritabanı açılır. Veriler
  /// hub'dan yeniden eşitlenir.
  static Future<LocalDb> openWith(String path, DbKeyStore keys) async {
    var key = await keys.read();
    if (key == null) {
      for (final suffix in ['', '-wal', '-shm']) {
        final f = File('$path$suffix');
        if (f.existsSync()) f.deleteSync();
      }
      key = await keys.create();
    }
    return open(path, key);
  }

  int get schemaVersion =>
      db.select('pragma user_version').first.values.first! as int;

  void close() => db.close();

  static void _migrate(Database db) {
    final current = db.select('pragma user_version').first.values.first! as int;
    for (var v = current; v < _migrations.length; v++) {
      db.execute('begin');
      try {
        for (final sql in _migrations[v]) {
          db.execute(sql);
        }
        db
          ..execute('pragma user_version = ${v + 1}')
          ..execute('commit');
      } catch (_) {
        db.execute('rollback');
        rethrow;
      }
    }
  }
}
