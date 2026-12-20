/// Hub kurulumu (`setup`) ve açılışı (`serve`).
library;

import 'dart:convert';
import 'dart:io';

import 'package:lumen_core/lumen_core.dart';

import 'ai/ai_service.dart';
import 'ai/local_model.dart';
import 'auth/activation_limiter.dart';
import 'backup/hub_backup.dart';
import 'auth/auth_service.dart';
import 'config/hub_paths.dart';
import 'crypto/keystore.dart';
import 'hub_service.dart';
import 'pki/der.dart';
import 'pki/local_ca.dart';
import 'pki/x509_builder.dart';
import 'sms/sms_service.dart';
import 'store/encrypted_log.dart';
import 'store/hub_state.dart';

/// Kurulum veya açılış başarısız olduğunda; mesaj kullanıcıya gösterilir.
class HubSetupError implements Exception {
  HubSetupError(this.message);

  final String message;

  @override
  String toString() => message;
}

/// `hub.json`: şifresiz, gizli olmayan hub bilgileri.
class HubInfo {
  HubInfo({
    required this.hubId,
    required this.schoolName,
    required this.createdAt,
    required this.caFingerprint,
    required this.caNotBefore,
    required this.caNotAfter,
    required this.rosterPublicKey,
    required this.rosterKeyId,
    this.syncPublicKey,
  });

  factory HubInfo.fromJson(Map<String, Object?> j) => HubInfo(
        hubId: j['hubId'] as String,
        schoolName: j['schoolName'] as String,
        createdAt: DateTime.parse(j['createdAt'] as String),
        caFingerprint: j['caFingerprint'] as String,
        caNotBefore: DateTime.parse(j['caNotBefore'] as String),
        caNotAfter: DateTime.parse(j['caNotAfter'] as String),
        rosterPublicKey: j['rosterPublicKey'] as String,
        rosterKeyId: j['rosterKeyId'] as String,
        syncPublicKey: j['syncPublicKey'] as String?,
      );

  static HubInfo read(HubPaths paths) {
    try {
      return HubInfo.fromJson(
        jsonDecode(paths.hubInfo.readAsStringSync()) as Map<String, Object?>,
      );
    } on FileSystemException {
      throw HubSetupError('hub kurulmamış: önce "lumen_hub setup" çalıştırın');
    }
  }

  final String hubId;
  final String schoolName;
  final DateTime createdAt;
  final String caFingerprint;
  final DateTime caNotBefore;
  final DateTime caNotAfter;

  /// Ed25519 roster açık anahtarı, base64. Cihazlar roster imzasını bununla doğrular.
  final String rosterPublicKey;
  final String rosterKeyId;

  /// X25519 eşitleme açık anahtarı, base64 (ADR-016). Cihazlar eşitleme
  /// yüklerini buna şifreler. Adım 4 ve öncesi kurulumlarda `hub.json`'da
  /// yoktur; açılışta eklenir.
  final String? syncPublicKey;

  HubInfo withSyncPublicKey(String key) => HubInfo(
        hubId: hubId,
        schoolName: schoolName,
        createdAt: createdAt,
        caFingerprint: caFingerprint,
        caNotBefore: caNotBefore,
        caNotAfter: caNotAfter,
        rosterPublicKey: rosterPublicKey,
        rosterKeyId: rosterKeyId,
        syncPublicKey: key,
      );

  Map<String, Object?> toJson() => {
        'hubId': hubId,
        'schoolName': schoolName,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'caFingerprint': caFingerprint,
        'caNotBefore': caNotBefore.toUtc().toIso8601String(),
        'caNotAfter': caNotAfter.toUtc().toIso8601String(),
        'rosterPublicKey': rosterPublicKey,
        'rosterKeyId': rosterKeyId,
        if (syncPublicKey != null) 'syncPublicKey': syncPublicKey,
      };

  /// Herkese açık `/hub-info` yanıtı.
  Map<String, Object?> toPublicJson() => {
        'hubId': hubId,
        'schoolName': schoolName,
        'coreVersion': lumenCoreVersion,
        'caFingerprint': caFingerprint,
        'rosterPublicKey': rosterPublicKey,
        'rosterKeyId': rosterKeyId,
        'syncPublicKey': syncPublicKey,
        'supportedLocales': [for (final l in supportedLocales) l.code],
      };

  /// Eşleşme QR'ının içeriği. Terminalde `renderQr` ile çizilir.
  Map<String, Object?> pairingPayload({
    required List<InternetAddress> addresses,
    required int httpsPort,
    required int httpPort,
    String? advertise,
  }) {
    final lan = [
      for (final a in addresses)
        if (!a.isLoopback) a.address,
    ];
    if (advertise != null) {
      lan
        ..remove(advertise)
        ..insert(0, advertise);
    }
    final primary = lan.isNotEmpty ? lan.first : '127.0.0.1';
    return {
      'v': 1,
      'hubId': hubId,
      'school': schoolName,
      'url': 'https://$primary:$httpsPort',
      'addresses': lan,
      'caUrl': 'http://$primary:$httpPort/ca.pem',
      'caFingerprint': caFingerprint,
    };
  }
}

String? schoolNameProblem(String name) =>
    name.trim().isEmpty ? 'okul adı boş olamaz' : null;

/// Anahtar deposu parolası (ADR-014).
String? passphraseProblem(String passphrase) => passphrase.length < 12
    ? 'anahtar deposu parolası en az 12 karakter olmalı'
    : null;

/// İlk kurulum. Anahtar deposu en son yazılır: yarıda kalan kurulum tekrar
/// çalıştırılabilir, tamamlanmış kurulumun üzerine yazılmaz.
/// `backup`: hub **kapalıyken** tek seferlik yedek (ADR-044). Önce parolayla
/// açılarak yedeklenen verinin sağlam olduğu denetlenir.
Future<BackupManifest> backupHub({
  required HubPaths paths,
  required String passphrase,
  required Directory target,
  KdfParams kdfParams = KdfParams.production,
}) async {
  await HubRuntime.open(paths, passphrase, kdfParams: kdfParams);
  return writeBackup(paths, target);
}

/// `restore`: yedeği bu bilgisayarın boş veri klasörüne kurar ve bir kurtarma
/// dönemi açar (ADR-044). Hub aynı kimlik, CA ve anahtarlarla açılır.
/// Parola yanlışsa veya veri açılamazsa kopyalanan dosyalar silinir.
Future<({BackupManifest manifest, RecoveryInfo recovery})> restoreHub({
  required Directory from,
  required HubPaths paths,
  required String passphrase,
  KdfParams kdfParams = KdfParams.production,
  DateTime Function()? clock,
}) async {
  final existed = paths.root.existsSync();
  final BackupManifest manifest;
  try {
    manifest = await copyBackupInto(from, paths);
  } on BackupError catch (e) {
    throw HubSetupError(e.message);
  }
  try {
    final hub = await HubRuntime.open(paths, passphrase,
        kdfParams: kdfParams, clock: clock);
    if (hub.info.hubId != manifest.hubId) {
      throw HubSetupError('yedek manifesti ile hub.json uyuşmuyor');
    }
    final recovery = await hub.service.startRecovery();
    return (manifest: manifest, recovery: recovery);
  } on Object {
    if (existed) {
      for (final e in paths.root.listSync()) {
        e.deleteSync(recursive: true);
      }
    } else if (paths.root.existsSync()) {
      paths.root.deleteSync(recursive: true);
    }
    rethrow;
  }
}

Future<HubInfo> setupHub({
  required HubPaths paths,
  required String schoolName,
  required String adminUsername,
  required String adminDisplayName,
  required String adminPassword,
  required String adminPin,
  required String passphrase,
  KdfParams kdfParams = KdfParams.production,
  DateTime? now,
}) async {
  if (paths.isSetUp) {
    throw HubSetupError(
        'bu klasörde zaten kurulu bir hub var: ${paths.root.path}');
  }
  final problem =
      schoolNameProblem(schoolName) ?? passphraseProblem(passphrase);
  if (problem != null) throw HubSetupError(problem);
  final t = (now ?? DateTime.now()).toUtc();

  final secrets = HubSecrets.generate(
    caKey: EcKeyPair.generate().privateBytes,
    tlsKey: EcKeyPair.generate().privateBytes,
  );
  final ca = _caFrom(
    secrets,
    schoolName.trim(),
    buildCertificate(
      subject: LocalCa.caNameFor(schoolName.trim()),
      subjectKey: EcKeyPair.fromPrivateBytes(secrets.caKey),
      issuer: LocalCa.caNameFor(schoolName.trim()),
      issuerKey: EcKeyPair.fromPrivateBytes(secrets.caKey),
      notBefore: t.subtract(const Duration(hours: 1)),
      notAfter: t.add(caValidity),
      isCa: true,
    ),
  );
  final signer = await RosterSigner.fromSeed(secrets.rosterSeed);
  final syncKeys = await SyncKeyPair.fromSeed(secrets.syncKey);

  final info = HubInfo(
    hubId: 'hub-${_hex(randomBytes(6))}',
    schoolName: schoolName.trim(),
    createdAt: t,
    caFingerprint: ca.fingerprint,
    caNotBefore: ca.cert.notBefore,
    caNotAfter: ca.cert.notAfter,
    rosterPublicKey: base64.encode(signer.publicKey.bytes),
    rosterKeyId: signer.keyId,
    syncPublicKey: syncKeys.publicKeyBase64,
  );

  await paths.root.create(recursive: true);
  await writeAtomic(paths.caPem, utf8.encode(ca.cert.pem));
  await writeAtomic(paths.hubInfo, utf8.encode(jsonEncode(info.toJson())));
  if (paths.serverPem.existsSync()) await paths.serverPem.delete();
  if (paths.serverMeta.existsSync()) await paths.serverMeta.delete();
  if (paths.events.existsSync()) await paths.events.delete(recursive: true);

  final store = await HubStateStore.create(
    paths.state,
    secrets.dataSecretKey,
    HubState(hubId: info.hubId, schoolName: info.schoolName),
  );
  final auth = AuthService(store, secrets.dataSecretKey, kdfParams: kdfParams);
  try {
    await auth.createAccount(
      username: adminUsername,
      displayName: adminDisplayName,
      role: AccountRole.admin,
      password: adminPassword,
      pin: adminPin,
    );
  } on AccountValidationError catch (e) {
    throw HubSetupError('admin hesabı: ${e.message}');
  }

  await Keystore.write(paths.keystore, passphrase, secrets, params: kdfParams);
  return info;
}

LocalCa _caFrom(HubSecrets secrets, String schoolName, Certificate cert) =>
    LocalCa(
      key: EcKeyPair.fromPrivateBytes(secrets.caKey),
      name: LocalCa.caNameFor(schoolName),
      cert: cert,
    );

/// Açılmış, çalışmaya hazır hub.
class HubRuntime {
  HubRuntime._({
    required this.paths,
    required this.info,
    required this.service,
    required this.ca,
    required this.ai,
    required EcKeyPair tlsKey,
    required DateTime Function() clock,
    this.backup,
  })  : _tlsKey = tlsKey,
        _clock = clock;

  final HubPaths paths;
  final HubInfo info;
  final HubService service;

  /// SMS kuyruğu ve gateway eşleşmesi (Adım 8).
  late final SmsService sms = SmsService(service);
  final LocalCa ca;

  /// Yapay zeka (Katman 1 her zaman; Katman 2a yalnızca model verilirse).
  final AiService ai;

  /// Sürekli yedek (`serve --backup-dir`, ADR-044); kapalıysa `null`.
  final BackupScheduler? backup;
  final EcKeyPair _tlsKey;
  final DateTime Function() _clock;

  /// Anahtar deposunu parolayla açar ve tüm durumu yükler.
  static Future<HubRuntime> open(
    HubPaths paths,
    String passphrase, {
    KdfParams kdfParams = KdfParams.production,
    DateTime Function()? clock,
    void Function(String message)? warn,
    LocalModel? aiModel,
    Directory? backupDir,
    Duration backupDebounce = const Duration(seconds: 30),
  }) async {
    final now = clock ?? (() => DateTime.now().toUtc());
    if (!paths.isSetUp) {
      throw HubSetupError('hub kurulmamış: önce "lumen_hub setup" çalıştırın');
    }
    final HubSecrets secrets;
    try {
      secrets = await Keystore.open(paths.keystore, passphrase);
    } on KeystoreError catch (e) {
      throw HubSetupError(e.message);
    }
    var info = HubInfo.read(paths);

    final signer = await RosterSigner.fromSeed(secrets.rosterSeed);
    final syncKeys = await SyncKeyPair.fromSeed(secrets.syncKey);
    if (base64.encode(signer.publicKey.bytes) != info.rosterPublicKey) {
      throw HubSetupError('hub.json ile anahtar deposu uyuşmuyor');
    }
    final caDer = fromPem(await paths.caPem.readAsString());
    final ca = _caFrom(
      secrets,
      info.schoolName,
      Certificate(
        der: caDer,
        notBefore: info.caNotBefore,
        notAfter: info.caNotAfter,
      ),
    );
    if (ca.fingerprint != info.caFingerprint) {
      throw HubSetupError('ca.pem değiştirilmiş (parmak izi uyuşmuyor)');
    }
    if (info.syncPublicKey != syncKeys.publicKeyBase64) {
      // Eski kurulum (eşitleme anahtarı yeni üretildi) veya elle silinmiş alan.
      info = info.withSyncPublicKey(syncKeys.publicKeyBase64);
      await writeAtomic(paths.hubInfo, utf8.encode(jsonEncode(info.toJson())));
    }

    final key = secrets.dataSecretKey;
    final HubStateStore stateStore;
    try {
      stateStore = await HubStateStore.load(paths.state, key);
    } on Exception {
      throw HubSetupError('hub durumu okunamadı (state.enc)');
    }
    final writer = EventWriter(
      deviceId: info.hubId,
      now: () => now().millisecondsSinceEpoch,
    );
    final stores = <String, EncryptedEventStore>{};
    final backup = backupDir == null
        ? null
        : BackupScheduler(
            paths: paths,
            target: backupDir,
            stateStore: stateStore,
            eventStores: stores,
            debounce: backupDebounce,
            warn: warn,
            clock: now,
          );
    stateStore.onWrite = backup?.notify;
    Future<EncryptedEventStore> openStore(String classId) async =>
        (await EncryptedEventStore.open(paths.events, classId, key))
          ..onWrite = backup?.notify;
    for (final c in stateStore.state.classes) {
      final store = await openStore(c.id);
      stores[c.id] = store;
      writer.observe(store.log.events);
    }

    final service = HubService(
      stateStore: stateStore,
      auth: AuthService(stateStore, key, clock: now, kdfParams: kdfParams),
      signer: signer,
      syncKeys: syncKeys,
      dataKey: key,
      eventStores: stores,
      openStore: openStore,
      writer: writer,
      clock: now,
      limiter: ActivationLimiter(
        clock: now,
        onGlobalLimit: () => warn?.call(
          'Uyarı: son 24 saatte $activationGlobalFailuresPerDay hatalı davet '
          'kodu denemesi yapıldı; aktivasyon geçici olarak kapatıldı. Biri kod '
          'tahmin etmeye çalışıyor olabilir.',
        ),
      ),
    );
    return HubRuntime._(
      paths: paths,
      info: info,
      service: service,
      ca: ca,
      ai: AiService(service, model: aiModel, clock: now),
      tlsKey: EcKeyPair.fromPrivateBytes(secrets.tlsKey),
      clock: now,
      backup: backup,
    );
  }

  /// Kapanış: bekleyen yedeği yazar.
  Future<void> close() async => backup?.flush();

  /// HTTPS için güvenlik bağlamı. Sunucu sertifikası yoksa, süresi
  /// azaldıysa veya hub'ın IP adresleri değiştiyse yeniden düzenlenir.
  Future<SecurityContext> securityContext({
    List<InternetAddress>? addresses,
  }) async {
    final ips = addresses ?? await hubIpAddresses();
    final now = _clock();
    var renew = !paths.serverPem.existsSync() || !paths.serverMeta.existsSync();
    if (!renew) {
      try {
        final meta = ServerCertMeta.fromJson(
          jsonDecode(await paths.serverMeta.readAsString())
              as Map<String, Object?>,
        );
        renew = meta.needsRenewal(ips, now);
      } on FormatException {
        renew = true;
      }
    }
    if (renew) {
      final cert = ca.issueServerCert(
        serverKey: _tlsKey,
        ipAddresses: ips,
        now: now,
      );
      await writeAtomic(paths.serverPem, utf8.encode(cert.pem));
      await writeAtomic(
        paths.serverMeta,
        utf8.encode(
          ServerCertMeta(
            notAfter: cert.notAfter,
            ipAddresses: [for (final ip in ips) ip.address],
          ).encode(),
        ),
      );
    }
    final serverPem = await paths.serverPem.readAsString();
    return SecurityContext(withTrustedRoots: false)
      ..useCertificateChainBytes(utf8.encode(serverPem + ca.cert.pem))
      ..usePrivateKeyBytes(utf8.encode(_tlsKey.privateKeyPem()));
  }
}

String _hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
