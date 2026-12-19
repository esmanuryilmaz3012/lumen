/// Hub testleri için ortak yardımcılar: gerçek HTTPS sunucu ve JSON istemci.
library;

import 'dart:convert';
import 'dart:io';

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

/// Geçici klasörde kurulmuş ve HTTPS ile çalışan bir hub.
class TestHub {
  TestHub._(this.dir, this.paths);

  static Future<TestHub> create({DateTime Function()? clock}) async {
    final dir = await Directory.systemTemp.createTemp('lumen-hub-');
    final hub = TestHub._(dir, HubPaths(Directory('${dir.path}/hub-data')));
    await setupHub(
      paths: hub.paths,
      schoolName: 'Deneme Okulu',
      adminUsername: 'mudur',
      adminDisplayName: 'Müdür',
      adminPassword: 'admin-sifresi',
      adminPin: '9876',
      passphrase: passphrase,
      kdfParams: KdfParams.testing,
    );
    await hub.start(clock: clock);
    return hub;
  }

  final Directory dir;
  final HubPaths paths;
  late HubRuntime runtime;
  late HubServers servers;
  late Api api;
  late HttpClient _client;

  Future<void> start({DateTime Function()? clock}) async {
    runtime = await HubRuntime.open(
      paths,
      passphrase,
      kdfParams: KdfParams.testing,
      clock: clock,
    );
    servers = await startHub(
      runtime,
      address: InternetAddress.loopbackIPv4,
      httpsPort: 0,
      httpPort: 0,
      certificateAddresses: [InternetAddress.loopbackIPv4],
    );
    _client = HttpClient(
      context: SecurityContext(withTrustedRoots: false)
        ..setTrustedCertificatesBytes(await paths.caPem.readAsBytes()),
    );
    api = Api(_client, Uri.parse('https://127.0.0.1:${servers.https.port}'));
  }

  Future<void> stop() async {
    _client.close(force: true);
    await servers.close();
  }

  Future<void> dispose() async {
    await stop();
    await dir.delete(recursive: true);
  }

  /// Admin + öğretmen + sınıf kurar; öğretmen belirtecini ve sınıf id'sini döndürür.
  Future<({String teacher, String classId})> classWithTeacher() async {
    final admin = await api.login('mudur', 'admin-sifresi', '9876');
    final (_, t) = await api.call(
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
    final (_, cls) = await api.call(
      'POST',
      '/api/v1/classes',
      token: admin,
      body: {
        'name': '3-A',
        'teacherIds': [t['id']],
      },
    );
    return (
      teacher: await api.login('ayse', 'ogretmen-sifre', '1234'),
      classId: cls['id']! as String,
    );
  }
}
