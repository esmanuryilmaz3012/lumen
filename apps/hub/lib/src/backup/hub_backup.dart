/// Yedek hub (§16, ADR-044): sürekli şifreli yedek ve başka bilgisayarda geri
/// yükleme.
///
/// Yedek, hub veri klasörünün kopyasıdır. Oradaki dosyaların hepsi zaten
/// şifrelidir ya da gizli değildir (`hub.json`, `ca.pem`); yedek hub parolası
/// olmadan açılamaz. Sunucu sertifikası (`pki/server.*`) yedeklenmez: yeni
/// bilgisayarın IP adresleri için yeniden üretilir.
///
/// ```
/// <yedek klasörü>/lumen-hub-backup/       son yedek
///                 lumen-hub-backup-prev/  bir önceki
///                 .lumen-hub-backup.tmp/  yazılırken
/// ```
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:pointycastle/export.dart' show SHA256Digest;

import '../config/hub_paths.dart';
import '../store/encrypted_log.dart';
import '../store/hub_state.dart';
import '../util/fs_retry.dart';

const backupDirName = 'lumen-hub-backup';
const _prevDirName = 'lumen-hub-backup-prev';
const _tmpDirName = '.lumen-hub-backup.tmp';
const _manifestName = 'backup.json';

/// Yedek geçersiz, eksik veya değiştirilmiş.
class BackupError implements Exception {
  BackupError(this.message);

  final String message;

  @override
  String toString() => message;
}

/// `backup.json`: yedeğin içeriği ve dosya özetleri.
class BackupManifest {
  BackupManifest({
    required this.hubId,
    required this.schoolName,
    required this.createdAt,
    required this.files,
  });

  factory BackupManifest.fromJson(Map<String, Object?> j) {
    if (j['format'] != 1) throw BackupError('desteklenmeyen yedek biçimi');
    return BackupManifest(
      hubId: j['hubId']! as String,
      schoolName: j['schoolName']! as String,
      createdAt: DateTime.parse(j['createdAt']! as String),
      files: {
        for (final e in (j['files']! as Map<String, Object?>).entries)
          e.key: e.value! as String,
      },
    );
  }

  final String hubId;
  final String schoolName;
  final DateTime createdAt;

  /// Göreli yol (`/` ayraçlı) → SHA-256 (hex).
  final Map<String, String> files;

  Map<String, Object?> toJson() => {
        'format': 1,
        'hubId': hubId,
        'schoolName': schoolName,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'files': files,
      };
}

/// Her yedekte bulunması gereken dosyalar.
const _required = ['keystore.json', 'hub.json', 'state.enc', 'pki/ca.pem'];

String _join(Directory dir, String relative) =>
    '${dir.path}${Platform.pathSeparator}'
    '${relative.replaceAll('/', Platform.pathSeparator)}';

Future<String> _sha256File(File f) async => [
      for (final b in SHA256Digest().process(await f.readAsBytes()))
        b.toRadixString(16).padLeft(2, '0'),
    ].join();

/// Manifestteki yol güvenli mi? Yalnızca bilinen dosyalar ve
/// `events/<sınıf>.log|head`; mutlak yol ve `..` yasak.
bool _safePath(String p) =>
    _required.contains(p) ||
    RegExp(r'^events/[A-Za-z0-9_-]+\.(log|head)$').hasMatch(p);

/// [target] klasörüne yedek yazar ve manifesti döner.
///
/// Hub çalışırken [stateStore] ve [eventStores] verilir: dosyalar yazma
/// kuyruklarında beklenerek tutarlı kopyalanır. Hub kapalıyken (`backup`
/// komutu) dosyalar doğrudan kopyalanır.
Future<BackupManifest> writeBackup(
  HubPaths paths,
  Directory target, {
  HubStateStore? stateStore,
  Map<String, EncryptedEventStore>? eventStores,
  DateTime Function()? clock,
}) async {
  final info =
      jsonDecode(await paths.hubInfo.readAsString()) as Map<String, Object?>;
  await target.create(recursive: true);
  final tmp = Directory(_join(target, _tmpDirName));
  if (tmp.existsSync()) await tmp.delete(recursive: true);
  await Directory(_join(tmp, 'pki')).create(recursive: true);
  final eventsDir = Directory(_join(tmp, 'events'));
  await eventsDir.create();

  await paths.keystore.copy(_join(tmp, 'keystore.json'));
  await paths.hubInfo.copy(_join(tmp, 'hub.json'));
  await paths.caPem.copy(_join(tmp, 'pki/ca.pem'));
  if (stateStore != null) {
    await stateStore.snapshotTo(File(_join(tmp, 'state.enc')));
  } else {
    await paths.state.copy(_join(tmp, 'state.enc'));
  }
  if (eventStores != null) {
    for (final s in eventStores.values) {
      await s.snapshotTo(eventsDir);
    }
  } else if (paths.events.existsSync()) {
    await for (final f in paths.events.list()) {
      final name = f.uri.pathSegments.last;
      if (f is File && _safePath('events/$name')) {
        await f.copy(_join(eventsDir, name));
      }
    }
  }

  final files = <String, String>{};
  await for (final f in tmp.list(recursive: true)) {
    if (f is! File) continue;
    final rel = f.path
        .substring(tmp.path.length + 1)
        .replaceAll(Platform.pathSeparator, '/');
    files[rel] = await _sha256File(f);
  }
  final manifest = BackupManifest(
    hubId: info['hubId']! as String,
    schoolName: info['schoolName']! as String,
    createdAt: (clock ?? DateTime.now)().toUtc(),
    files: files,
  );
  await File(_join(tmp, _manifestName)).writeAsString(
    const JsonEncoder.withIndent('  ').convert(manifest.toJson()),
    flush: true,
  );

  final current = Directory(_join(target, backupDirName));
  final prev = Directory(_join(target, _prevDirName));
  if (current.existsSync()) {
    if (prev.existsSync()) await prev.delete(recursive: true);
    await renameWithRetry(current, prev.path);
  }
  await renameWithRetry(tmp, current.path);
  return manifest;
}

/// Yedeği doğrular: manifest, zorunlu dosyalar, yol güvenliği ve özetler.
/// [dir] ya yedeğin kendisi ya da onu içeren klasör olabilir.
Future<(Directory, BackupManifest)> verifyBackup(Directory dir) async {
  var root = dir;
  if (!File(_join(root, _manifestName)).existsSync()) {
    root = Directory(_join(dir, backupDirName));
  }
  final manifestFile = File(_join(root, _manifestName));
  if (!manifestFile.existsSync()) {
    throw BackupError('yedek bulunamadı: $_manifestName yok (${dir.path})');
  }
  final BackupManifest manifest;
  try {
    manifest = BackupManifest.fromJson(
      jsonDecode(await manifestFile.readAsString()) as Map<String, Object?>,
    );
  } on BackupError {
    rethrow;
  } on Object {
    throw BackupError('$_manifestName okunamadı');
  }
  for (final r in _required) {
    if (!manifest.files.containsKey(r)) throw BackupError('yedekte $r yok');
  }
  for (final e in manifest.files.entries) {
    if (!_safePath(e.key)) throw BackupError('yedekte geçersiz yol: ${e.key}');
    final f = File(_join(root, e.key));
    if (!f.existsSync()) throw BackupError('yedekte ${e.key} eksik');
    if (await _sha256File(f) != e.value) {
      throw BackupError('yedekte ${e.key} değiştirilmiş');
    }
  }
  return (root, manifest);
}

/// Doğrulanmış yedeği boş bir veri klasörüne kopyalar. Klasör doluysa
/// (kurulu bir hub varsa) hiçbir şeye dokunmaz.
Future<BackupManifest> copyBackupInto(Directory backup, HubPaths paths) async {
  if (paths.root.existsSync() && paths.root.listSync().isNotEmpty) {
    throw BackupError(
        'hedef veri klasörü boş değil: ${paths.root.path}. Kurulu bir hub '
        'üzerine geri yükleme yapılmaz.');
  }
  final (root, manifest) = await verifyBackup(backup);
  await paths.root.create(recursive: true);
  // Anahtar deposu en son kopyalanır: `isSetUp` yarım kopyada yanlış olur.
  final ordered = [
    for (final f in manifest.files.keys)
      if (f != 'keystore.json') f,
    'keystore.json',
  ];
  for (final rel in ordered) {
    final dest = File(_join(paths.root, rel));
    await dest.parent.create(recursive: true);
    await File(_join(root, rel)).copy(dest.path);
  }
  return manifest;
}

/// Hub çalışırken sürekli yedek: her yazımdan [debounce] sonra yedek alır.
/// Yedek alınamazsa (ör. USB çıkarıldı) hub çalışmaya devam eder; uyarı
/// yazılır ve bir sonraki değişiklikte yeniden denenir.
class BackupScheduler {
  BackupScheduler({
    required this.paths,
    required this.target,
    required this.stateStore,
    required this.eventStores,
    this.debounce = const Duration(seconds: 30),
    this.warn,
    this.clock,
  });

  final HubPaths paths;
  final Directory target;
  final HubStateStore stateStore;
  final Map<String, EncryptedEventStore> eventStores;
  final Duration debounce;
  final void Function(String message)? warn;
  final DateTime Function()? clock;

  Timer? _timer;
  Future<void> _running = Future.value();
  bool _dirty = false;

  /// Son başarılı yedeğin zamanı.
  DateTime? lastBackupAt;

  /// Bir yazım oldu; yedek [debounce] sonra alınır.
  void notify() {
    _dirty = true;
    _timer?.cancel();
    _timer = Timer(debounce, () => unawaited(flush()));
  }

  /// Bekleyen değişiklik varsa (veya [force]) yedeği şimdi alır.
  Future<void> flush({bool force = false}) {
    _timer?.cancel();
    if (!_dirty && !force) return _running;
    _dirty = false;
    return _running = _running.then((_) async {
      try {
        await writeBackup(
          paths,
          target,
          stateStore: stateStore,
          eventStores: eventStores,
          clock: clock,
        );
        lastBackupAt = (clock ?? DateTime.now)().toUtc();
      } on Object catch (e) {
        _dirty = true;
        warn?.call('Uyarı: yedek alınamadı (${target.path}): $e');
      }
    });
  }

  void cancel() => _timer?.cancel();
}
