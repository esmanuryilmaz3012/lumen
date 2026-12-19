/// Uçtan uca: kurulum → gerçek HTTPS sunucu → admin/öğretmen akışı →
/// imzalı roster'ın core ile doğrulanması → olaylar → yeniden başlatma.
library;

import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_hub/hub.dart';
import 'package:test/test.dart';

const passphrase = 'test-anahtar-deposu-parolasi';

class Api {
  Api(this.client, this.base);

  final HttpClient client;
  final Uri base;

  Future<(int, Map<String, Object?>)> call(
    String method,
    String path, {
    Object? body,
    String? token,
  }) async {
    final req = await client.openUrl(method, base.resolve(path));
    if (token != null) req.headers.set('authorization', 'Bearer $token');
    if (body != null) {
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(body));
    }
    final res = await req.close();
    final text = await res.transform(utf8.decoder).join();
    return (
      res.statusCode,
      text.isEmpty
          ? <String, Object?>{}
          : jsonDecode(text) as Map<String, Object?>,
    );
  }

  Future<String> login(String user, String password, String pin) async {
    final (status, body) = await call(
      'POST',
      '/api/v1/auth/login',
      body: {'username': user, 'password': password, 'pin': pin},
    );
    expect(status, 200, reason: '$body');
    return body['token']! as String;
  }
}

void main() {
  late Directory dir;
  late HubPaths paths;
  late HubRuntime hub;
  late HubServers servers;
  late Api api;
  late HttpClient client;

  Future<void> start() async {
    hub =
        await HubRuntime.open(paths, passphrase, kdfParams: KdfParams.testing);
    servers = await startHub(
      hub,
      address: InternetAddress.loopbackIPv4,
      httpsPort: 0,
      httpPort: 0,
      certificateAddresses: [InternetAddress.loopbackIPv4],
    );
    client = HttpClient(
      context: SecurityContext(withTrustedRoots: false)
        ..setTrustedCertificatesBytes(await paths.caPem.readAsBytes()),
    );
    api = Api(client, Uri.parse('https://127.0.0.1:${servers.https.port}'));
  }

  Future<void> stop() async {
    client.close(force: true);
    await servers.close();
  }

  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('lumen-api-');
    paths = HubPaths(Directory('${dir.path}/hub-data'));
    await setupHub(
      paths: paths,
      schoolName: 'Deneme İlkokulu',
      adminUsername: 'mudur',
      adminDisplayName: 'Müdür',
      adminPassword: 'admin-sifresi',
      adminPin: '9876',
      passphrase: passphrase,
      kdfParams: KdfParams.testing,
    );
    await start();
  });

  tearDownAll(() async {
    await stop();
    await dir.delete(recursive: true);
  });

  test('kurulum ikinci kez çalıştırılamaz; yanlış parolayla açılmaz', () async {
    expect(
      () => setupHub(
        paths: paths,
        schoolName: 'X',
        adminUsername: 'x',
        adminDisplayName: 'X',
        adminPassword: '12345678',
        adminPin: '1234',
        passphrase: passphrase,
        kdfParams: KdfParams.testing,
      ),
      throwsA(isA<HubSetupError>()),
    );
    expect(
      () => HubRuntime.open(paths, 'yanlis-parola-yanlis'),
      throwsA(isA<HubSetupError>()),
    );
  });

  test('düz HTTP yalnızca CA ve parmak izi sunar, API sunmaz', () async {
    final plain = HttpClient();
    final base = Uri.parse('http://127.0.0.1:${servers.http.port}');
    Future<(int, String)> get(String path) async {
      final res = await (await plain.getUrl(base.resolve(path))).close();
      return (res.statusCode, await res.transform(utf8.decoder).join());
    }

    final (s1, page) = await get('/');
    expect(s1, 200);
    expect(page, contains(hub.info.caFingerprint));
    final (s2, pem) = await get('/ca.pem');
    expect(s2, 200);
    expect(pem, await paths.caPem.readAsString());
    expect((await get('/api/v1/hub-info')).$1, 404);
    expect((await get('/api/v1/auth/login')).$1, 404);
    plain.close();
  });

  test('tam akış', () async {
    // hub-info: herkese açık, roster açık anahtarı içerir
    final (_, info) = await api.call('GET', '/api/v1/hub-info');
    expect(info['schoolName'], 'Deneme İlkokulu');
    expect(info['caFingerprint'], hub.info.caFingerprint);
    final verifier = RosterVerifier(
      SimplePublicKey(
        base64.decode(info['rosterPublicKey']! as String),
        type: KeyPairType.ed25519,
      ),
    );

    // kimlik doğrulama
    expect((await api.call('GET', '/api/v1/me')).$1, 401);
    expect((await api.call('GET', '/api/v1/me', token: 'uydurma')).$1, 401);
    final (badStatus, bad) = await api.call(
      'POST',
      '/api/v1/auth/login',
      body: {'username': 'mudur', 'password': 'admin-sifresi', 'pin': '0000'},
    );
    expect(badStatus, 401);
    expect((bad['error']! as Map)['code'], 'invalid_credentials');
    final admin = await api.login('mudur', 'admin-sifresi', '9876');

    // admin öğretmen açar; öğretmen admin işi yapamaz
    final (tStatus, teacher) = await api.call(
      'POST',
      '/api/v1/admin/teachers',
      token: admin,
      body: {
        'username': 'ayse',
        'displayName': 'Ayşe Öğretmen',
        'password': 'ogretmen-sifre',
        'pin': '1234',
      },
    );
    expect(tStatus, 201, reason: '$teacher');
    final t = await api.login('ayse', 'ogretmen-sifre', '1234');
    expect(
      (await api.call('POST', '/api/v1/admin/teachers', token: t, body: {})).$1,
      403,
    );

    // sınıf
    final (cStatus, cls) = await api.call(
      'POST',
      '/api/v1/classes',
      token: admin,
      body: {
        'name': '3-A',
        'teacherIds': [teacher['id']],
      },
    );
    expect(cStatus, 201, reason: '$cls');
    final classId = cls['id']! as String;
    final (_, list) = await api.call('GET', '/api/v1/classes', token: t);
    expect((list['classes']! as List).single, containsPair('id', classId));
    expect(
      (await api.call('GET', '/api/v1/classes/$classId/roster', token: admin))
          .$1,
      403,
      reason: 'admin öğrenci verisini görmez; yalnızca sınıfın öğretmeni',
    );

    // üyeler
    Future<Map<String, Object?>> add(Map<String, Object?> body) async {
      final (s, b) = await api.call(
        'POST',
        '/api/v1/classes/$classId/members',
        token: t,
        body: body,
      );
      expect(s, 201, reason: '$b');
      return b;
    }

    final s1 =
        await add({'id': 'ogr-1', 'role': 'student', 'displayName': 'Ali'});
    expect(s1['inviteCode'], matches(RegExp(r'^\d{6}$')));
    await add({
      'id': 'ogr-2',
      'role': 'student',
      'displayName': 'Zeynep',
      'language': 'ar'
    });
    final g = await add({
      'id': 'veli-1',
      'role': 'guardian',
      'displayName': 'Fatma',
      'linkedStudentIds': ['ogr-1'],
    });
    expect(g['inviteCode'], isNotNull);
    final sms = await add({
      'id': 'veli-2',
      'role': 'guardian',
      'displayName': 'Hasan',
      'contactMode': 'sms',
      'linkedStudentIds': ['ogr-2'],
    });
    expect(sms.containsKey('inviteCode'), isFalse,
        reason: 'SMS velisi giriş yapmaz');
    expect(sms['rosterVersion'], 5);

    final (badMember, _) = await api.call(
      'POST',
      '/api/v1/classes/$classId/members',
      token: t,
      body: {
        'role': 'guardian',
        'displayName': 'X',
        'linkedStudentIds': ['yok']
      },
    );
    expect(badMember, 400);

    // roster: core ile imza doğrulaması ve giriş kararı
    Future<SignedRoster> roster() async {
      final (s, b) =
          await api.call('GET', '/api/v1/classes/$classId/roster', token: t);
      expect(s, 200);
      return SignedRoster.fromJson(b);
    }

    final v5 = await verifier.verify(await roster());
    expect(v5.version, 5);
    expect(v5.canSignIn('ogr-2', MemberRole.student), SignInDecision.allowed);
    expect(v5.canSignIn('veli-2', MemberRole.guardian), SignInDecision.smsOnly);

    // öğrenci çıkarılır → yeni sürüm → giriş yok; eski sürüm reddedilir
    final (delStatus, del) = await api.call(
      'DELETE',
      '/api/v1/classes/$classId/members/ogr-2',
      token: t,
    );
    expect(delStatus, 200);
    expect(del['rosterVersion'], 6);
    final signed6 = await roster();
    final v6 = await verifier.verify(signed6, current: v5);
    expect(
        v6.canSignIn('ogr-2', MemberRole.student), SignInDecision.notInRoster);
    expect(
      v6.roster.member('veli-2')!.linkedStudentIds,
      isEmpty,
      reason: 'çıkarılan öğrenci velinin bağlantılarından da düşer',
    );
    expect(
      () => verifier.verify(signed6, current: v6),
      throwsA(isA<RosterVerificationError>()),
    );

    // olaylar
    final tablet = EventWriter(deviceId: 'tablet-1');
    final e1 = tablet.create(EventTypes.attendance, {
      'studentId': 'ogr-1',
      'date': '2026-12-18',
      'status': 'absent',
    });
    final e2 = tablet.create(EventTypes.examResult, {
      'studentId': 'ogr-1',
      'examId': 'mat-1',
      'date': '2026-12-18',
      'score': 72,
    });
    Future<(int, Map<String, Object?>)> post(List<Event> events) => api.call(
          'POST',
          '/api/v1/classes/$classId/events',
          token: t,
          body: {
            'events': [for (final e in events) e.toJson()],
          },
        );

    final (p1, r1) = await post([e1, e2]);
    expect(p1, 200, reason: '$r1');
    expect(r1['added'], 2);
    final (_, r2) = await post([e1]);
    expect(r2, containsPair('duplicates', 1));

    final ghost = tablet.create(EventTypes.attendance, {
      'studentId': 'ogr-2',
      'date': '2026-12-18',
      'status': 'absent',
    });
    expect((await post([ghost])).$1, 400, reason: 'roster dışı öğrenci');
    expect(
      (await post([tablet.create(EventTypes.rosterChange, {})])).$1,
      400,
      reason: 'roster_change yalnızca hub üretir',
    );
    final (conflict, cb) = await post([
      e1.withData({...e1.data, 'status': 'present'})
    ]);
    expect(conflict, 409);
    expect((cb['error']! as Map)['eventId'], e1.id);

    final (_, pulled) = await api.call(
      'GET',
      '/api/v1/classes/$classId/events?since=0',
      token: t,
    );
    final rows = (pulled['events']! as List).cast<Map<String, Object?>>();
    final types = [for (final r in rows) (r['event']! as Map)['type']];
    expect(types.where((t) => t == EventTypes.rosterChange), hasLength(6));
    expect(types.sublist(types.length - 2),
        [EventTypes.attendance, EventTypes.examResult]);
    final lastSeq = pulled['lastSeq']! as int;
    final (_, empty) = await api.call(
      'GET',
      '/api/v1/classes/$classId/events?since=$lastSeq',
      token: t,
    );
    expect(empty['events'], isEmpty);

    // yeniden başlatma: her şey korunur, sertifika aynı CA'ya bağlı kalır
    await stop();
    await start();
    final t2 = await api.login('ayse', 'ogretmen-sifre', '1234');
    final (_, again) = await api.call(
      'GET',
      '/api/v1/classes/$classId/events?since=0',
      token: t2,
    );
    expect(again['lastSeq'], lastSeq);
    expect((await verifier.verify(await roster(), current: v5)).version, 6);
    final (_, oldToken) = await api.call('GET', '/api/v1/me', token: t);
    expect(oldToken['username'], 'ayse',
        reason: 'oturum yeniden başlatmada korunur');

    // diskte öğrenci adı düz yazılmaz
    for (final f in paths.root.listSync(recursive: true).whereType<File>()) {
      final text = latin1.decode(f.readAsBytesSync());
      expect(text, isNot(contains('Zeynep')), reason: f.path);
    }
  });
}
