import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_mobile/src/storage/db_key_store.dart';
import 'package:lumen_mobile/src/storage/local_db.dart';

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
    expect(again.schemaVersion, 1);
    again.close();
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
