import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_mobile/src/storage/db_key_store.dart';
import 'package:lumen_mobile/src/storage/local_db.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  late Directory dir;
  late String path;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('lumen-db-');
    path = '${dir.path}/lumen.db';
  });

  tearDown(() => dir.delete(recursive: true));

  test('dosya şifreli: düz SQLite başlığı ve düz metin görünmez', () {
    final key = randomKey();
    LocalDb.open(path, key)
      ..db.execute(
        "insert into settings values ('gizli', 'Ayşe Yılmaz devamsızlık')",
      )
      ..close();
    final bytes = File(path).readAsBytesSync();
    expect(
      ascii.decode(bytes.sublist(0, 15), allowInvalid: true),
      isNot('SQLite format 3'),
    );
    expect(_indexOf(bytes, utf8.encode('Yılmaz devamsızlık')), -1);
    expect(_indexOf(bytes, utf8.encode('gizli')), -1);

    final again = LocalDb.open(path, key);
    expect(
      again.db
          .select("select value from settings where key = 'gizli'")
          .single['value'],
      'Ayşe Yılmaz devamsızlık',
    );
    expect(again.schemaVersion, 2);
    again.close();
  });

  test('Adım 4 veritabanı (sürüm 1) veri kaybetmeden sürüm 2\'ye geçer', () {
    final key = randomKey();
    final hex = key.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    // Adım 4 şeması elle kurulur.
    sqlite3.open(path)
      ..execute("pragma hexkey = '$hex'")
      ..execute('create table settings (key text primary key, value text)')
      ..execute('create table hub_pairing (id integer primary key, json text)')
      ..execute('create table rosters (class_id text primary key, json text)')
      ..execute('create table local_accounts (id text primary key, json text)')
      ..execute('create table slices (person_id text primary key, json text)')
      ..execute("insert into settings values ('lastSync', 'x')")
      ..execute('pragma user_version = 1')
      ..close();

    final db = LocalDb.open(path, key);
    expect(db.schemaVersion, 2);
    expect(db.db.select('select value from settings').single['value'], 'x');
    db.db.execute(
      "insert into events(class_id, id, json, pending) values ('c', 'e', '{}', 1)",
    );
    expect(db.db.select('select * from sync_state'), isEmpty);
    db.close();
  });

  test('yanlış anahtarla açılmaz', () {
    LocalDb.open(path, randomKey()).close();
    expect(() => LocalDb.open(path, randomKey()), throwsA(isA<LocalDbError>()));
  });

  test('şifreleme destekli derleme yüklü (pragma cipher)', () {
    final db = LocalDb.open(path, randomKey());
    final cipher = db.db.select('pragma cipher').single.values.first;
    expect(cipher, isA<String>());
    expect((cipher! as String).isNotEmpty, isTrue);
    db.close();
  });

  test('anahtar kaybolmuşsa eski dosya silinir, yenisi açılır', () async {
    final keys = MemoryDbKeyStore();
    (await LocalDb.openWith(path, keys))
      ..db.execute("insert into settings values ('a', 'b')")
      ..close();
    keys.key = null;
    final fresh = await LocalDb.openWith(path, keys);
    expect(fresh.db.select('select * from settings'), isEmpty);
    fresh.close();
  });
}

int _indexOf(List<int> haystack, List<int> needle) {
  outer:
  for (var i = 0; i + needle.length <= haystack.length; i++) {
    for (var j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) continue outer;
    }
    return i;
  }
  return -1;
}
