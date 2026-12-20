/// Hub olmadan aktarım: `.lumen` dosyası (ADR-016, ADR-032).
///
/// Web bir öğretmen cihazıdır: telefonlarla aynı paket, aynı kurallar. Gönderen
/// hub'ın verdiği cihaz sertifikası ve imzasıyla doğrulanır; alıcı yalnızca
/// kendi sınıflarının, geçerli roster'daki öğretmenden gelen olaylarını alır.
/// Şifreleme (Argon2id) tarayıcıda ayrı bir Web Worker'da çalışır.
library;

import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:lumen_core/lumen_core.dart';

import '../auth/web_access.dart';
import '../platform/platform.dart';
import '../storage/local_data.dart';

/// Gönderilemiyor: cihaz sertifikası yok ya da süresi dolmuş. Önce hub ile
/// eşitlemek gerekir.
class NeedsHubSync implements Exception {}

/// Uygulanan aktarımın özeti.
class TransferApplied {
  const TransferApplied(this.added, this.rosters, this.lostClasses);
  final int added;
  final int rosters;

  /// Gelen yeni roster'da bu öğretmen artık yok: sınıfın verisi silindi.
  final List<String> lostClasses;
}

class LumenTransfer {
  LumenTransfer(this._access, this._files);

  final WebAccess _access;
  final FileIo _files;

  LocalData get _data => _access.data;

  /// Gönderebilir mi? Geçerli cihaz sertifikası gerekir.
  bool canSend(WebAccount a) {
    final c = a.certificate;
    return c != null && _access.now().isBefore(c.certificate.expiresAt);
  }

  /// Öğretmenin bütün sınıflarının tam günlüğü, parolayla şifreli `.lumen`.
  Future<List<int>> export(WebAccount a, String password) async {
    final cert = a.certificate;
    if (cert == null || !canSend(a)) throw NeedsHubSync();
    final transfer = await buildTransfer(
      signer: await _data.deviceSigner(),
      certificate: cert,
      classes: [
        for (final id in a.classIds)
          if (_data.classData(id) case final cd? when cd.roster != null)
            ClassBundle(classId: id, roster: cd.roster!, events: cd.log.events),
      ],
      now: _access.now(),
    );
    return _files.encodeLumen(transfer, password);
  }

  /// Dosyayı açar ve doğrular; hiçbir şey yazmaz. Yanlış parola ya da bozuk
  /// dosya: [LumenCodecError]; imza, sertifika ya da biçim hatası:
  /// [TransferError].
  Future<TransferImport> open(
    WebAccount a,
    List<int> file,
    String password,
  ) async {
    final hub = _data.hub;
    if (hub == null) throw SignInError(SignInProblem.rosterInvalid);
    final bytes = await _files.decodeLumen(file, password);
    return openTransfer(
      bytes,
      hubKey: SimplePublicKey(
        base64.decode(hub.rosterPublicKey),
        type: KeyPairType.ed25519,
      ),
      now: _access.now(),
      localRosters: {
        for (final id in a.classIds) id: ?_data.classData(id)?.roster,
      },
      localLog: (id) => _data.classData(id)?.log ?? EventLog(),
    );
  }

  /// Onaydan sonra uygular: yeni roster'lar saklanır, olaylar bekleyen olarak
  /// eklenir ve sonraki eşitlemede hub'a gider.
  Future<TransferApplied> apply(WebAccount a, TransferImport imp) async {
    var added = 0;
    var rosters = 0;
    final lost = <String>[];
    for (final c in imp.classes) {
      final cd = _data.classData(c.classId);
      if (cd == null) continue;
      if (c.rosterUpdated) {
        cd.roster = c.roster.signed;
        rosters++;
        if (c.roster.canSignIn(a.id, MemberRole.teacher) !=
            SignInDecision.allowed) {
          // Yeni roster'da bu öğretmen yok: sınıfın verisi silinir (§3.2).
          lost.add(c.classId);
          await _data.saveClass(cd);
          continue;
        }
      }
      final fresh = cd.log.addAll(c.events);
      cd.pending.addAll([for (final e in c.events) e.id]);
      added += fresh;
      await _data.saveClass(cd);
    }
    if (lost.isNotEmpty) {
      a.classIds = [
        for (final id in a.classIds)
          if (!lost.contains(id)) id,
      ];
      await _data.saveAccount(a);
      await _data.dropUnusedClasses(lost);
    }
    await _data.markSynced(_access.now(), SyncPath.file);
    return TransferApplied(added, rosters, lost);
  }
}
