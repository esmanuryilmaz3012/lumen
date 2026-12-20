/// Web testleri için gerçek hub (süreç içinde, ağsız) ve şifreli bellek deposu.
library;

import 'dart:io';

import 'package:lumen_hub/hub.dart';
import 'package:lumen_web/src/auth/pin.dart';
import 'package:lumen_web/src/auth/web_access.dart';
import 'package:lumen_web/src/hub/web_hub_client.dart';
import 'package:lumen_web/src/storage/kv_store.dart';
import 'package:lumen_web/src/storage/local_data.dart';
import 'package:shelf/shelf.dart';

const _passphrase = 'test-anahtar-deposu-parolasi';

/// Öğretmen "ayse"nin test bilgileri (yalnızca bu geçici hub'da).
const teacherUser = 'ayse';
const teacherPassword = 'ogretmen-sifre';
const teacherPin = '1234';

/// Müdürün test bilgileri (yalnızca bu geçici hub'da).
const adminUser = 'mudur';
const adminPassword = 'admin-sifresi';
const adminPin = '9876';

class HubFixture {
  HubFixture._(this.dir, this.runtime) : handler = createApiHandler(runtime);

  static Future<HubFixture> start({String school = 'Deneme Okulu'}) async {
    final dir = await Directory.systemTemp.createTemp('lumen-whub-');
    final paths = HubPaths(Directory('${dir.path}/hub-data'));
    await setupHub(
      paths: paths,
      schoolName: school,
      adminUsername: adminUser,
      adminDisplayName: 'Müdür',
      adminPassword: adminPassword,
      adminPin: adminPin,
      passphrase: _passphrase,
      kdfParams: KdfParams.testing,
    );
    final runtime = await HubRuntime.open(
      paths,
      _passphrase,
      kdfParams: KdfParams.testing,
    );
    return HubFixture._(dir, runtime);
  }

  final Directory dir;
  final HubRuntime runtime;
  final Handler handler;

  /// `false` yapılınca hub "kapalı": istekler [HubUnreachable] fırlatır.
  bool online = true;

  Transport get transport => (method, path, {headers = const {}, body}) async {
    if (!online) throw HubUnreachable(StateError('hub kapalı'));
    final res = await handler(
      Request(
        method,
        Uri.parse('https://hub.test$path'),
        headers: headers,
        body: body,
      ),
    );
    return TransportResponse(res.statusCode, await res.readAsString());
  };

  /// Öğretmen "ayse" ve sınıfı "3-A"; sınıf id'si döner.
  Future<String> classWithTeacher() async {
    final t = await runtime.service.createTeacher(
      username: teacherUser,
      displayName: 'Ayşe Öğretmen',
      password: teacherPassword,
      pin: teacherPin,
    );
    return (await runtime.service.createClass('3-A', [t.id])).id;
  }

  /// Öğrenci ekler, id'sini döndürür.
  Future<String> addStudent(String classId, String name) async =>
      (await runtime.service.addMember(classId, {
        'role': 'student',
        'displayName': name,
      })).member.id;

  Future<void> dispose() async {
    await dir.delete(recursive: true);
  }
}

/// Bir tarayıcı: şifreli bellek deposu + erişim servisi. Aynı [raw] ve
/// [cipher] ile yeniden açılarak "sayfa yenilendi" durumu denenir.
class Browser {
  Browser._(this.raw, this.cipher, this.data, this.access);

  static Future<Browser> open(
    HubFixture hub, {
    MemoryStore? raw,
    RecordCipher? cipher,
    DateTime Function()? clock,
  }) async {
    final r = raw ?? MemoryStore();
    final c = cipher ?? await DartAesCipher.random();
    final data = await LocalData.open(EncryptedStore(r, c));
    return Browser._(
      r,
      c,
      data,
      WebAccess(
        data,
        WebHubClient(hub.transport),
        clock: clock,
        pinParams: PinParams.testing,
      ),
    );
  }

  final MemoryStore raw;
  final RecordCipher cipher;
  final LocalData data;
  final WebAccess access;

  /// Aynı depo ile yeniden aç (sayfa yenileme).
  Future<Browser> reopen(HubFixture hub, {DateTime Function()? clock}) =>
      Browser.open(hub, raw: raw, cipher: cipher, clock: clock);
}
