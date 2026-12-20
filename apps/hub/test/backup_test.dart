/// Yedek hub (§16, ADR-044): sürekli şifreli yedek, başka bilgisayarda geri
/// yükleme ve cihazlardan geri toplama ile "veri kaybolmaz".
library;

import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_hub/hub.dart';
import 'package:test/test.dart';

import 'support.dart';

/// Yedeğin o anki hâlini dondurmak için klasör kopyası.
Future<void> copyDir(Directory from, Directory to) async {
  await to.create(recursive: true);
  await for (final e in from.list(recursive: true)) {
    final rel = e.path.substring(from.path.length + 1);
    if (e is Directory) {
      await Directory('${to.path}/$rel').create(recursive: true);
    } else if (e is File) {
      await File('${to.path}/$rel').parent.create(recursive: true);
      await e.copy('${to.path}/$rel');
    }
  }
}

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('lumen-yedek-test-');
  });
  tearDown(() => tmp.delete(recursive: true));

  Future<(int, Map<String, Object?>)> addStudent(
          TestHub hub, String token, String classId, String id, String name) =>
      hub.api.call('POST', '/api/v1/classes/$classId/members',
          token: token,
          body: {'id': id, 'role': 'student', 'displayName': name});

  Future<void> postEvents(
      TestHub hub, String token, String classId, List<Event> events) async {
    final (s, b) = await hub.api
        .call('POST', '/api/v1/classes/$classId/events', token: token, body: {
      'events': [for (final e in events) e.toJson()],
    });
    expect(s, 200, reason: '$b');
  }

  Future<List<Map<String, Object?>>> allEvents(
      TestHub hub, String token, String classId) async {
    final (s, b) = await hub.api
        .call('GET', '/api/v1/classes/$classId/events', token: token);
    expect(s, 200, reason: '$b');
    // Yanıt geliş sırasıyla `{seq, event}` kayıtlarıdır.
    return [
      for (final e in b['events']! as List)
        (e as Map<String, Object?>)['event']! as Map<String, Object?>,
    ];
  }

  Event absent(EventWriter w, String sid, String day) => w.create(
      EventTypes.attendance,
      {'studentId': sid, 'date': day, 'status': 'absent'});

  group('sürekli yedek', () {
    test('değişiklikten sonra yedek oluşur; manifest ve özetler doğru',
        () async {
      final backupDir = Directory('${tmp.path}/usb');
      final hub = await TestHub.create(backupDir: backupDir);
      addTearDown(hub.dispose);
      final c = await hub.classWithTeacher();
      await addStudent(hub, c.teacher, c.classId, 'ogr-1', 'Ali Kaya');
      await hub.runtime.backup!.flush();

      final (root, m) = await verifyBackup(backupDir);
      expect(root.path, endsWith(backupDirName));
      expect(m.hubId, hub.runtime.info.hubId);
      expect(
          m.files.keys,
          containsAll([
            'keystore.json',
            'hub.json',
            'state.enc',
            'pki/ca.pem',
            'events/${c.classId}.log',
            'events/${c.classId}.head',
          ]));
      expect(m.files.keys.where((f) => f.contains('server')), isEmpty,
          reason: 'sunucu sertifikası yedeklenmez');
      // Yedekte öğrenci adı düz metin olarak bulunmaz.
      for (final f in m.files.keys) {
        final text = latin1.decode(await File('${root.path}/$f').readAsBytes());
        expect(text, isNot(contains('Ali Kaya')), reason: f);
      }

      // İkinci yedekte bir öncekisi saklanır.
      await addStudent(hub, c.teacher, c.classId, 'ogr-2', 'Zeynep Ak');
      await hub.runtime.backup!.flush();
      expect(Directory('${backupDir.path}/lumen-hub-backup-prev').existsSync(),
          isTrue);
    });

    test('yazılamayan yedek klasörü hub\'ı durdurmaz', () async {
      final file = File('${tmp.path}/dosya')..writeAsStringSync('x');
      final hub =
          await TestHub.create(backupDir: Directory('${file.path}/alt'));
      addTearDown(hub.dispose);
      final c = await hub.classWithTeacher();
      final (s, _) =
          await addStudent(hub, c.teacher, c.classId, 'ogr-1', 'Ali Kaya');
      expect(s, 201);
      await hub.runtime.backup!.flush();
      expect(hub.runtime.backup!.lastBackupAt, isNull);
    });

    test('hub kapalıyken elle yedek; yanlış parola reddedilir', () async {
      final hub = await TestHub.create();
      await hub.classWithTeacher();
      await hub.stop();
      final target = Directory('${tmp.path}/elle');
      await expectLater(
        backupHub(
            paths: hub.paths,
            passphrase: 'yanlis-parola-1234',
            target: target,
            kdfParams: KdfParams.testing),
        throwsA(isA<HubSetupError>()),
      );
      expect(target.existsSync(), isFalse);
      final m = await backupHub(
          paths: hub.paths,
          passphrase: passphrase,
          target: target,
          kdfParams: KdfParams.testing);
      expect((await verifyBackup(target)).$2.hubId, m.hubId);
      await hub.dir.delete(recursive: true);
    });
  });

  group('geri yükleme', () {
    late Directory backupDir;
    late String hubId;

    setUp(() async {
      backupDir = Directory('${tmp.path}/usb');
      final hub = await TestHub.create(backupDir: backupDir);
      hubId = hub.runtime.info.hubId;
      await hub.classWithTeacher();
      await hub.dispose();
    });

    Future<HubPaths> target() async =>
        HubPaths(Directory('${tmp.path}/yeni-bilgisayar'));

    test('yanlış parola: kopyalananlar silinir', () async {
      final paths = await target();
      await expectLater(
        restoreHub(
            from: backupDir,
            paths: paths,
            passphrase: 'yanlis-parola-1234',
            kdfParams: KdfParams.testing),
        throwsA(isA<HubSetupError>()),
      );
      expect(paths.root.existsSync(), isFalse);
    });

    test('dolu hedef klasöre geri yüklenmez', () async {
      final paths = await target();
      await paths.root.create(recursive: true);
      File('${paths.root.path}/keystore.json').writeAsStringSync('eski');
      await expectLater(
        restoreHub(
            from: backupDir,
            paths: paths,
            passphrase: passphrase,
            kdfParams: KdfParams.testing),
        throwsA(isA<HubSetupError>()),
      );
      expect(
          File('${paths.root.path}/keystore.json').readAsStringSync(), 'eski');
    });

    test('değiştirilmiş, eksik dosya ve geçersiz yol reddedilir', () async {
      final root = Directory('${backupDir.path}/$backupDirName');
      final state = File('${root.path}/state.enc');
      final original = await state.readAsBytes();
      await state.writeAsBytes([...original, 0]);
      await expectLater(
          verifyBackup(backupDir),
          throwsA(isA<BackupError>()
              .having((e) => e.message, 'message', contains('değiştirilmiş'))));
      await state.delete();
      await expectLater(
          verifyBackup(backupDir),
          throwsA(isA<BackupError>()
              .having((e) => e.message, 'message', contains('eksik'))));
      await state.writeAsBytes(original);
      final manifest = File('${root.path}/backup.json');
      final m = jsonDecode(manifest.readAsStringSync()) as Map<String, Object?>;
      (m['files']! as Map<String, Object?>)['../../kaçak'] = 'x';
      manifest.writeAsStringSync(jsonEncode(m));
      await expectLater(
          verifyBackup(backupDir),
          throwsA(isA<BackupError>()
              .having((e) => e.message, 'message', contains('geçersiz yol'))));
    });

    test('aynı kimlikle açılır ve kurtarma dönemi başlar', () async {
      final restored = await TestHub.restoreFrom(backupDir);
      addTearDown(restored.dispose);
      expect(restored.runtime.info.hubId, hubId);
      final (_, info) = await restored.api.call('GET', '/api/v1/hub-info');
      expect(info['hubId'], hubId);
      expect(info['restoreEpoch'], isA<String>());
    });
  });

  test('uçtan uca: yedekten sonraki veri cihazlardan geri toplanır', () async {
    // --- Hub A ve yedek
    final live = Directory('${tmp.path}/usb');
    final a = await TestHub.create(backupDir: live);
    final c = await a.classWithTeacher();
    final (_, infoA) = await a.api.call('GET', '/api/v1/hub-info');
    expect(infoA['restoreEpoch'], isNull);
    await addStudent(a, c.teacher, c.classId, 'ogr-1', 'Ali Kaya');
    final tablet = EventWriter(deviceId: 'tablet-1');
    await postEvents(a, c.teacher, c.classId, [
      absent(tablet, 'ogr-1', '2026-12-01'),
    ]);
    await a.runtime.backup!.flush();
    final frozen = Directory('${tmp.path}/yedek-T');
    await copyDir(live, frozen);
    final (_, rosterAtBackup) = await a.api
        .call('GET', '/api/v1/classes/${c.classId}/roster', token: c.teacher);

    // --- Yedekten sonra: yeni öğrenci (roster +1) ve yeni olaylar
    await addStudent(a, c.teacher, c.classId, 'ogr-2', 'Zeynep Ak');
    await postEvents(a, c.teacher, c.classId, [
      absent(tablet, 'ogr-2', '2026-12-02'),
      tablet.create(EventTypes.examResult, {
        'studentId': 'ogr-1',
        'examId': 'mat-1',
        'date': '2026-12-03',
        'score': 64,
      }),
    ]);
    // Cihazın elindekiler: son imzalı roster ve tam olay günlüğü.
    final (_, deviceRosterJson) = await a.api
        .call('GET', '/api/v1/classes/${c.classId}/roster', token: c.teacher);
    final deviceEvents = await allEvents(a, c.teacher, c.classId);
    final deviceIds = {for (final e in deviceEvents) e['id']};
    final deviceRoster = SignedRoster.fromJson(deviceRosterJson);
    await a.dispose(); // hub A bozuldu

    // --- Yedek hub B
    final b = await TestHub.restoreFrom(frozen);
    addTearDown(b.dispose);
    final (_, infoB) = await b.api.call('GET', '/api/v1/hub-info');
    expect(infoB['hubId'], infoA['hubId']);
    expect(infoB['caFingerprint'], infoA['caFingerprint']);
    expect(infoB['rosterPublicKey'], infoA['rosterPublicKey']);
    expect(infoB['restoreEpoch'], isA<String>());

    final teacher = await b.api.login('ayse', 'ogretmen-sifre', '1234');
    final before = await allEvents(b, teacher, c.classId);
    expect(before.length, lessThan(deviceEvents.length),
        reason: 'yedek, sonraki olayları içermez');

    // Cihaz: önce roster, sonra tüm günlük.
    final (rs, rr) = await b.api.call(
        'POST', '/api/v1/classes/${c.classId}/recovery/roster',
        token: teacher, body: deviceRosterJson);
    expect(rs, 200, reason: '$rr');
    expect(rr, {'rosterVersion': deviceRoster.roster.version, 'adopted': true});

    final (es, er) = await b.api.call(
        'POST', '/api/v1/classes/${c.classId}/recovery/events',
        token: teacher, body: {'events': deviceEvents});
    expect(es, 200, reason: '$er');
    expect(er['rejected'], isEmpty);
    expect(er['added'], deviceEvents.length - before.length);
    expect(er['duplicates'], before.length);

    // Veri kaybolmadı: B, A'daki bütün olayları içerir.
    final after = await allEvents(b, teacher, c.classId);
    expect({for (final e in after) e['id']}, containsAll(deviceIds));

    // Sonraki roster değişikliği cihazın sürümünden büyüktür ve cihaz kabul eder.
    final (ns, nb) =
        await addStudent(b, teacher, c.classId, 'ogr-3', 'Can Demir');
    expect(ns, 201, reason: '$nb');
    expect(nb['rosterVersion'], deviceRoster.roster.version + 1);
    final verifier = RosterVerifier(SimplePublicKey(
        base64.decode(infoB['rosterPublicKey']! as String),
        type: KeyPairType.ed25519));
    final current = await verifier.verify(deviceRoster);
    final (_, newRoster) = await b.api
        .call('GET', '/api/v1/classes/${c.classId}/roster', token: teacher);
    await verifier.verify(SignedRoster.fromJson(newRoster), current: current);

    // Eski roster benimsenmez.
    final (_, old) = await b.api.call(
        'POST', '/api/v1/classes/${c.classId}/recovery/roster',
        token: teacher, body: rosterAtBackup);
    expect(old['adopted'], isFalse);
  });

  group('kurtarma güvenliği', () {
    late TestHub hub;
    late ({String teacher, String classId}) c;

    setUp(() async {
      final backupDir = Directory('${tmp.path}/usb');
      final a = await TestHub.create(backupDir: backupDir);
      c = await a.classWithTeacher();
      await addStudent(a, c.teacher, c.classId, 'ogr-1', 'Ali Kaya');
      await a.dispose();
      hub = await TestHub.restoreFrom(backupDir);
      c = (
        teacher: await hub.api.login('ayse', 'ogretmen-sifre', '1234'),
        classId: c.classId,
      );
    });
    tearDown(() => hub.dispose());

    Future<(int, Map<String, Object?>)> recoverEvents(List<Event> events,
            {String? token}) =>
        hub.api.call('POST', '/api/v1/classes/${c.classId}/recovery/events',
            token: token ?? c.teacher,
            body: {
              'events': [for (final e in events) e.toJson()],
            });

    test('başka anahtarla imzalanmış roster 400', () async {
      final fake = await RosterSigner.generate();
      final forged = await fake.sign(Roster(
        classId: c.classId,
        version: 99,
        issuedAt: DateTime.now().toUtc().toIso8601String(),
        members: const [],
      ));
      final (s, _) = await hub.api.call(
          'POST', '/api/v1/classes/${c.classId}/recovery/roster',
          token: c.teacher, body: forged.toJson());
      expect(s, 400);
    });

    test('hub kimliği taklidi yalnızca hub türlerinde geçer', () async {
      final asHub = EventWriter(deviceId: hub.runtime.info.hubId);
      final (s, r) = await recoverEvents([
        absent(asHub, 'ogr-1', '2026-12-01'),
        asHub.create(EventTypes.rosterChange, {'rosterVersion': 1}),
        absent(EventWriter(deviceId: 't'), 'yok', '2026-12-01'),
      ]);
      expect(s, 200);
      final rejected = r['rejected']! as List;
      expect(rejected, hasLength(2));
      expect(r['added'], 1);
      expect((rejected.first as Map)['reason'], contains('hub kimliğiyle'));
    });

    test('yetki: admin ve başka öğretmen 403', () async {
      final admin = await hub.api.login('mudur', 'admin-sifresi', '9876');
      expect((await recoverEvents(const [], token: admin)).$1, 403);
      await hub.api.call('POST', '/api/v1/admin/teachers', token: admin, body: {
        'username': 'mehmet',
        'displayName': 'Mehmet Öğretmen',
        'password': 'ogretmen-sifre',
        'pin': '1234',
      });
      final other = await hub.api.login('mehmet', 'ogretmen-sifre', '1234');
      expect((await recoverEvents(const [], token: other)).$1, 403);
      expect(
          (await hub.api
                  .call('POST', '/api/v1/admin/recovery/end', token: c.teacher))
              .$1,
          403);
    });

    test('kurtarma bitince 409; hub-info dönemi göstermez', () async {
      final admin = await hub.api.login('mudur', 'admin-sifresi', '9876');
      final (_, st) =
          await hub.api.call('GET', '/api/v1/admin/recovery', token: admin);
      expect(st['active'], isTrue);
      expect(st['expiresAt'], isA<String>());
      final (es, _) = await hub.api
          .call('POST', '/api/v1/admin/recovery/end', token: admin);
      expect(es, 200);
      final (s, b) = await recoverEvents(const []);
      expect(s, 409);
      expect((b['error']! as Map)['code'], 'not_in_recovery');
      final (_, info) = await hub.api.call('GET', '/api/v1/hub-info');
      expect(info['restoreEpoch'], isNull);
    });
  });

  test('geri yüklenmemiş hubda kurtarma uç noktaları 409', () async {
    final hub = await TestHub.create();
    addTearDown(hub.dispose);
    final c = await hub.classWithTeacher();
    final (s, _) = await hub.api.call(
        'POST', '/api/v1/classes/${c.classId}/recovery/events',
        token: c.teacher, body: {'events': <Object>[]});
    expect(s, 409);
  });
}
