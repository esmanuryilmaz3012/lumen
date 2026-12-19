/// Hub olmadan öğretmen cihazları arası aktarım: animasyonlu QR ve `.lumen`
/// dosyası (§2.2, ADR-016). Kuralların hepsi `packages/core` içindedir; burası
/// yalnızca yerel depoyla bağlar.
///
/// Yalnızca öğretmen cihazları arasında çalışır (ADR-010): paket sınıfın tam
/// günlüğünü taşır.
library;

import 'dart:convert';
import 'dart:isolate';

import 'package:cryptography/cryptography.dart';
import 'package:lumen_core/lumen_core.dart';

import '../storage/local_store.dart';

/// Aktarım bu cihazda yapılamıyor.
enum TransferSetupProblem {
  /// Hub'a hiç bağlanılmamış: roster anahtarı yok.
  notPaired,

  /// Gönderebilmek için önce hub ile (yerel ağda) eşitlenmeli: cihaz
  /// sertifikası yok ya da süresi dolmuş.
  needsHubSync,

  /// QR alıcı anahtarı değil.
  notReceiverCode,
}

class TransferSetupError implements Exception {
  TransferSetupError(this.problem);
  final TransferSetupProblem problem;
  @override
  String toString() => 'TransferSetupError($problem)';
}

/// Cihazın imza anahtarı; yoksa üretilip saklanır.
Future<DeviceSigner> loadDeviceSigner(LocalStore store) async {
  final seed = store.deviceSignerSeed;
  if (seed != null) return DeviceSigner.fromSeed(seed);
  final signer = await DeviceSigner.generate();
  store.deviceSignerSeed = signer.seed;
  return signer;
}

/// Alıcının açık tuttuğu QR oturumu. Anahtar yalnızca bellekte durur.
class QrReceiveSession {
  QrReceiveSession._(this._key, this.code);

  final SyncKeyPair _key;

  /// Ekranda QR olarak gösterilecek metin.
  final String code;
}

/// İçe aktarmanın sonucu.
class TransferApplied {
  TransferApplied(this.added, this.rostersUpdated, this.lostClasses);

  final int added;
  final int rostersUpdated;

  /// Gelen yeni roster'a göre öğretmenin artık bulunmadığı sınıflar; bu
  /// sınıfların verisi silindi.
  final List<String> lostClasses;
}

class TransferService {
  TransferService(
    this.store, {
    DateTime Function()? clock,
    this.kdfParams = PasswordKdfParams.production,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  final LocalStore store;
  final PasswordKdfParams kdfParams;
  final DateTime Function() _clock;

  SimplePublicKey get _hubKey {
    final p = store.pairing;
    if (p == null) throw TransferSetupError(TransferSetupProblem.notPaired);
    return SimplePublicKey(
      base64Decode(p.rosterPublicKey),
      type: KeyPairType.ed25519,
    );
  }

  /// Gönderebilir mi? Geçerli sertifika gerekir.
  bool canSend(LocalAccount teacher) {
    final c = store.deviceCertificate(teacher.id);
    return c != null && _clock().isBefore(c.certificate.expiresAt);
  }

  // ----------------------------------------------------------------- QR al

  /// Alıcı: tek kullanımlık anahtar ve sınıf özetleri.
  Future<QrReceiveSession> startQrReceive(LocalAccount teacher) async {
    _hubKey; // eşleşme yoksa hemen söyle
    final key = await SyncKeyPair.generate();
    final code = ReceiverKeyCode(
      publicKey: key.publicKeyBase64,
      vectors: {
        for (final c in teacher.classIds)
          c: versionVectorOf(store.eventLog(c).events),
      },
    ).encode();
    return QrReceiveSession._(key, code);
  }

  /// Alıcı: karelerden kurulan baytları açar ve doğrular.
  Future<TransferImport> openQr(
    LocalAccount teacher,
    QrReceiveSession session,
    List<int> bytes,
  ) async {
    final SealedBox box;
    try {
      box = SealedBox.fromJson(
        jsonDecode(utf8.decode(bytes)) as Map<String, Object?>,
      );
    } on Object {
      throw TransferError(TransferProblem.invalid, 'QR verisi');
    }
    final opened = await session._key.openRequest(box);
    return _open(teacher, opened.plaintext);
  }

  // ------------------------------------------------------------ QR gönder

  /// Gönderen: alıcının QR'ındaki anahtara şifreli kareler. Alıcının özeti
  /// varsa yalnızca eksik olaylar gider.
  Future<List<String>> qrFrames(
    LocalAccount teacher,
    String receiverCode,
  ) async {
    final ReceiverKeyCode code;
    final SimplePublicKey key;
    try {
      code = ReceiverKeyCode.parse(receiverCode);
      key = syncPublicKeyFrom(code.publicKey);
    } on Object {
      throw TransferSetupError(TransferSetupProblem.notReceiverCode);
    }
    final transfer = await _build(teacher, code.vectors);
    final sealed = await sealRequest(key, transfer);
    return encodeQrFrames(utf8.encode(jsonEncode(sealed.box.toJson())));
  }

  // ----------------------------------------------------------------- dosya

  /// `.lumen` dosyası: sınıfların tam günlüğü, parolayla şifreli. Argon2id
  /// birkaç saniye sürebilir; ekran donmasın diye ayrı isolate'te çalışır.
  Future<List<int>> exportFile(LocalAccount teacher, String password) async {
    final transfer = await _build(teacher, const {});
    final params = kdfParams;
    return Isolate.run(
      () => encodeLumenFile(transfer, password, params: params),
    );
  }

  /// Yanlış parola ya da bozuk dosya: [SealError].
  Future<TransferImport> openFile(
    LocalAccount teacher,
    List<int> file,
    String password,
  ) async {
    final bytes = await Isolate.run(() => decodeLumenFile(file, password));
    return _open(teacher, bytes);
  }

  // ----------------------------------------------------------------- ortak

  Future<List<int>> _build(
    LocalAccount teacher,
    Map<String, VersionVector> known,
  ) async {
    final cert = store.deviceCertificate(teacher.id);
    if (cert == null || !canSend(teacher)) {
      throw TransferSetupError(TransferSetupProblem.needsHubSync);
    }
    return buildTransfer(
      signer: await loadDeviceSigner(store),
      certificate: cert,
      classes: [
        for (final c in teacher.classIds)
          if (store.roster(c) case final roster?)
            ClassBundle(
              classId: c,
              roster: roster,
              events: eventsAfter(store.eventLog(c).events, known[c] ?? {}),
            ),
      ],
      now: _clock(),
    );
  }

  Future<TransferImport> _open(LocalAccount teacher, List<int> bytes) =>
      openTransfer(
        bytes,
        hubKey: _hubKey,
        now: _clock(),
        localRosters: {for (final c in teacher.classIds) c: ?store.roster(c)},
        localLog: store.eventLog,
      );

  /// Onaydan sonra uygular: yeni roster'lar kaydedilir, olaylar "bekliyor"
  /// olarak eklenir ve ilk LAN eşitlemesinde hub'a iletilir.
  TransferApplied apply(
    LocalAccount teacher,
    TransferImport imp,
    SyncPath path,
  ) {
    var added = 0;
    var rosters = 0;
    final lost = <String>[];
    store.transaction(() {
      for (final c in imp.classes) {
        if (c.rosterUpdated) {
          store.saveRoster(c.roster.signed);
          rosters++;
          if (c.roster.canSignIn(teacher.id, MemberRole.teacher) !=
              SignInDecision.allowed) {
            // Yeni roster'da bu öğretmen yok: sınıfın verisi silinir (§3.2).
            lost.add(c.classId);
            continue;
          }
        }
        store.addLocalEvents(c.classId, c.events);
        added += c.events.length;
      }
      if (lost.isNotEmpty) {
        teacher.classIds = [
          for (final id in teacher.classIds)
            if (!lost.contains(id)) id,
        ];
        store
          ..saveAccount(teacher)
          ..dropUnusedClasses(lost);
      }
      store.markSynced(_clock(), path);
    });
    return TransferApplied(added, rosters, lost);
  }
}
