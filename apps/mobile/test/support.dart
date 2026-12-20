/// Mobil testleri için gerçek hub (Adım 3 kodu) ve geçici şifreli veritabanı.
library;

import 'dart:convert';
import 'dart:io';

import 'package:lumen_hub/hub.dart';
import 'package:lumen_mobile/src/auth/local_auth.dart';
import 'package:lumen_mobile/src/auth/sign_in.dart';
import 'package:lumen_mobile/src/hub/hub_discovery.dart';
import 'package:lumen_mobile/src/hub/pairing.dart';
import 'package:lumen_mobile/src/storage/db_key_store.dart';
import 'package:lumen_mobile/src/storage/local_db.dart';
import 'package:lumen_mobile/src/storage/local_store.dart';

const _passphrase = 'test-anahtar-deposu-parolasi';

class HubFixture {
  HubFixture._(this.dir, this.runtime, this.servers);

  static Future<HubFixture> start({
    DateTime Function()? clock,
    Directory? backupDir,
  }) async {
    final dir = await Directory.systemTemp.createTemp('lumen-mhub-');
    final paths = HubPaths(Directory('${dir.path}/hub-data'));
    await setupHub(
      paths: paths,
      schoolName: 'Deneme Okulu',
      adminUsername: 'mudur',
      adminDisplayName: 'Müdür',
      adminPassword: 'admin-sifresi',
      adminPin: '9876',
      passphrase: _passphrase,
      kdfParams: KdfParams.testing,
    );
    return _open(dir, paths, clock: clock, backupDir: backupDir);
  }

  /// Yedeği yeni bir klasöre geri yükleyip başlatır (yedek hub, ADR-044).
  /// Aynı hub kimliğiyle ama yeni bir portta açılır.
  static Future<HubFixture> restoreFrom(Directory backup) async {
    final dir = await Directory.systemTemp.createTemp('lumen-mhub-yedek-');
    final paths = HubPaths(Directory('${dir.path}/hub-data'));
    await restoreHub(
      from: backup,
      paths: paths,
      passphrase: _passphrase,
      kdfParams: KdfParams.testing,
    );
    return _open(dir, paths);
  }

  static Future<HubFixture> _open(
    Directory dir,
    HubPaths paths, {
    DateTime Function()? clock,
    Directory? backupDir,
  }) async {
    final runtime = await HubRuntime.open(
      paths,
      _passphrase,
      kdfParams: KdfParams.testing,
      clock: clock,
      backupDir: backupDir,
      backupDebounce: const Duration(milliseconds: 20),
    );
    final servers = await startHub(
      runtime,
      address: InternetAddress.loopbackIPv4,
      httpsPort: 0,
      httpPort: 0,
      certificateAddresses: [InternetAddress.loopbackIPv4],
    );
    return HubFixture._(dir, runtime, servers);
  }

  final Directory dir;
  final HubRuntime runtime;
  final HubServers servers;

  /// Hub ekranındaki QR'ın içeriği (gerçek `pairingPayload`).
  String get qrText => jsonEncode(
    runtime.info.pairingPayload(
      addresses: const [],
      httpsPort: servers.https.port,
      httpPort: servers.http.port,
    ),
  );

  PairingCode get code => PairingCode.parse(qrText);

  /// Öğretmen "ayse" (şifre ogretmen-sifre, PIN 1234) ve sınıfı "3-A".
  Future<String> classWithTeacher() async {
    final t = await runtime.service.createTeacher(
      username: 'ayse',
      displayName: 'Ayşe Öğretmen',
      password: 'ogretmen-sifre',
      pin: '1234',
    );
    return (await runtime.service.createClass('3-A', [t.id])).id;
  }

  /// Üye ekler, davet kodunu döndürür (SMS velisinde `null`).
  Future<String?> addMember(String classId, Map<String, Object?> body) async =>
      (await runtime.service.addMember(classId, body)).inviteCode;

  Future<void> dispose() async {
    await servers.close();
    // Bekleyen veya süren sürekli yedek bitmeden klasör silinirse Windows
    // dosyayı kilitli bulur (errno 32).
    await runtime.close();
    await dir.delete(recursive: true);
  }
}

/// Geçici klasörde şifreli veritabanı + depo + erişim servisi.
class DeviceFixture {
  DeviceFixture._(this.dir, this.db, this.store, this.access);

  /// Testler gerçek ağda hub aramaz: [discovery] verilmezse boş liste.
  static Future<DeviceFixture> create({
    DateTime Function()? clock,
    HubDiscovery? discovery,
  }) async {
    final dir = await Directory.systemTemp.createTemp('lumen-dev-');
    final db = LocalDb.open('${dir.path}/lumen.db', randomKey());
    final store = LocalStore(db);
    return DeviceFixture._(
      dir,
      db,
      store,
      AccessService(
        store,
        clock: clock,
        pinParams: PinParams.testing,
        discovery: discovery ?? () async => const [],
      ),
    );
  }

  final Directory dir;
  final LocalDb db;
  final LocalStore store;
  final AccessService access;

  Future<void> dispose() async {
    db.close();
    await dir.delete(recursive: true);
  }
}
