import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_hub/src/crypto/keystore.dart';
import 'package:lumen_hub/src/store/encrypted_log.dart';
import 'package:test/test.dart';

HubSecrets sampleSecrets() => HubSecrets(
      rosterSeed: randomBytes(32),
      caKey: randomBytes(32),
      tlsKey: randomBytes(32),
      dataKey: randomBytes(32),
      syncKey: randomBytes(32),
    );

void main() {
  late Directory dir;
  setUp(() async => dir = await Directory.systemTemp.createTemp('lumen-hub-'));
  tearDown(() => dir.delete(recursive: true));

  group('anahtar deposu', () {
    test('eski depo: eşitleme anahtarı üretilir ve kalıcı olur', () async {
      final file = File('${dir.path}/keystore.json');
      final old = sampleSecrets().toJson()..remove('syncKey');
      await Keystore.write(
        file,
        'uzun-bir-parola',
        HubSecrets.fromJson(old),
        params: KdfParams.testing,
      );
      final first = await Keystore.open(file, 'uzun-bir-parola');
      expect(first.syncKey, hasLength(32));
      final second = await Keystore.open(file, 'uzun-bir-parola');
      expect(second.syncKey, first.syncKey);
      expect(base64.encode(second.rosterSeed), old['rosterSeed']);
    });

    test('doğru parolayla açılır, sırlar aynen geri gelir', () async {
      final file = File('${dir.path}/keystore.json');
      final secrets = sampleSecrets();
      await Keystore.write(file, 'uzun-bir-parola', secrets,
          params: KdfParams.testing);
      final opened = await Keystore.open(file, 'uzun-bir-parola');
      expect(opened.toJson(), secrets.toJson());
      expect(
        file.readAsStringSync(),
        isNot(contains(base64.encode(secrets.dataKey))),
        reason: 'sırlar diskte düz yazılmaz',
      );
    });

    test('yanlış parola reddedilir', () async {
      final file = File('${dir.path}/keystore.json');
      await Keystore.write(file, 'dogru', sampleSecrets(),
          params: KdfParams.testing);
      expect(
          () => Keystore.open(file, 'yanlis'), throwsA(isA<KeystoreError>()));
    });

    test('bozulmuş dosya reddedilir', () async {
      final file = File('${dir.path}/keystore.json');
      await Keystore.write(file, 'p', sampleSecrets(),
          params: KdfParams.testing);
      final json = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
      final cipher = json['cipher']! as Map<String, Object?>;
      final ct = base64.decode(cipher['ct']! as String);
      ct[0] ^= 0xff;
      cipher['ct'] = base64.encode(ct);
      file.writeAsStringSync(jsonEncode(json));
      expect(() => Keystore.open(file, 'p'), throwsA(isA<KeystoreError>()));
      expect(
        () => Keystore.open(File('${dir.path}/yok.json'), 'p'),
        throwsA(isA<KeystoreError>()),
      );
    });
  });

  group('şifreli olay günlüğü', () {
    final key = SecretKey(List<int>.generate(32, (i) => i));
    late EventWriter writer;
    setUp(() => writer = EventWriter(deviceId: 'ogretmen', now: () => 1000));

    Event attendance(String student) => writer.create(EventTypes.attendance, {
          'studentId': student,
          'date': '2026-12-19',
          'status': 'absent',
        });

    Future<File> logWith(int n) async {
      final store = await EncryptedEventStore.open(dir, '5A', key);
      for (var i = 0; i < n; i++) {
        await store.append(attendance('s$i'));
      }
      return File('${dir.path}/5A.log');
    }

    test('yeniden açılışta olaylar ve sıra korunur', () async {
      final store = await EncryptedEventStore.open(dir, '5A', key);
      // Kimliklerde '-' var: base64 ve hex alfabesinde olmadığından şifreli
      // satırda rastlantıyla geçemez ("s1" gibi kısa bir metin geçebilirdi).
      final e1 = attendance('ogr-gizli-1');
      final e2 = attendance('ogr-gizli-2');
      expect(await store.append(e1), AppendOutcome.added);
      expect(await store.append(e2), AppendOutcome.added);
      expect(await store.append(e1), AppendOutcome.duplicate);

      final reopened = await EncryptedEventStore.open(dir, '5A', key);
      expect(reopened.lastSeq, 2);
      expect(reopened.since(1).single.event.id, e2.id);
      expect(reopened.log.contains(e1.id), isTrue);
      final onDisk = File('${dir.path}/5A.log').readAsStringSync();
      for (final plain in ['ogr-gizli', '2026-12-19', 'absent']) {
        expect(onDisk, isNot(contains(plain)),
            reason: 'öğrenci verisi diskte düz yazılmaz: $plain');
      }
    });

    test('aynı id farklı içerik reddedilir', () async {
      final store = await EncryptedEventStore.open(dir, '5A', key);
      final e = attendance('s1');
      await store.append(e);
      expect(
        () => store.append(e.withData({'studentId': 's9'})),
        throwsA(isA<EventConflictError>()),
      );
    });

    test('eşzamanlı eklemeler sırayı bozmaz', () async {
      final store = await EncryptedEventStore.open(dir, '5A', key);
      await Future.wait(
          [for (var i = 0; i < 20; i++) store.append(attendance('s$i'))]);
      final reopened = await EncryptedEventStore.open(dir, '5A', key);
      expect(reopened.lastSeq, 20);
    });

    test('değiştirilmiş satır tespit edilir', () async {
      final file = await logWith(3);
      final lines = file.readAsLinesSync();
      final json = jsonDecode(lines[1]) as Map<String, Object?>;
      final data = base64.decode(json['data']! as String);
      data[20] ^= 0x01;
      json['data'] = base64.encode(data);
      lines[1] = jsonEncode(json);
      file.writeAsStringSync('${lines.join('\n')}\n');
      expect(
        () => EncryptedEventStore.open(dir, '5A', key),
        throwsA(isA<LogIntegrityError>()),
      );
    });

    test('aradan silinen satır tespit edilir', () async {
      final file = await logWith(3);
      final lines = file.readAsLinesSync()..removeAt(1);
      file.writeAsStringSync('${lines.join('\n')}\n');
      expect(
        () => EncryptedEventStore.open(dir, '5A', key),
        throwsA(isA<LogIntegrityError>()),
      );
    });

    test('sondan silinen satır (kısaltma) tespit edilir', () async {
      final file = await logWith(3);
      final lines = file.readAsLinesSync()..removeLast();
      file.writeAsStringSync('${lines.join('\n')}\n');
      expect(
        () => EncryptedEventStore.open(dir, '5A', key),
        throwsA(isA<LogIntegrityError>()),
      );
    });

    test('yanlış anahtarla açılmaz', () async {
      await logWith(1);
      expect(
        () => EncryptedEventStore.open(
          dir,
          '5A',
          SecretKey(List<int>.filled(32, 7)),
        ),
        throwsA(isA<LogIntegrityError>()),
      );
    });

    test('.head yazılmadan önce yarım kalan son satır atılır', () async {
      final file = await logWith(2);
      file.writeAsStringSync('{"seq":3,"prev":"yarım', mode: FileMode.append);
      final store = await EncryptedEventStore.open(dir, '5A', key);
      expect(store.lastSeq, 2);
      expect(file.readAsLinesSync(), hasLength(2));
    });

    test('geçersiz sınıf id\'si reddedilir', () {
      expect(
        () => EncryptedEventStore.open(dir, '../kacis', key),
        throwsArgumentError,
      );
    });
  });
}
