/// Hub olmadan öğretmen cihazları arası aktarım paketi: QR ve `.lumen`
/// (§2.2, ADR-016). İki yol aynı paketi taşır; yalnızca dış kabuk farklıdır.
///
/// Biçim (dıştan içe):
/// 1. `{v, cert, sig, data}`: `cert` hub imzalı cihaz sertifikası, `sig`
///    gönderen cihazın `data` baytları üzerindeki Ed25519 imzası.
/// 2. `data` = zlib(kanonik JSON gövde). İmza sıkıştırılmış baytlar
///    üzerindedir: alıcı açmadan önce göndereni doğrular, sertifikasız bir
///    paket sıkıştırma bombası olarak kullanılamaz.
/// 3. Gövde: `{kind, fromDevice, createdAt, classes: [{classId, roster,
///    events}]}`.
library;

import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:cryptography/cryptography.dart';
import 'package:meta/meta.dart';

import '../events/event.dart';
import '../events/event_log.dart';
import '../events/hlc.dart';
import '../roster/roster.dart';
import '../roster/roster_signer.dart';
import '../util/canonical_json.dart';
import 'device_cert.dart';
import 'event_rules.dart';

const transferKind = 'lumen.transfer.v1';
const _outerVersion = 1;

/// Açılmış paketin en büyük boyutu (sıkıştırılmamış). 1000 olaylık bir sınıf
/// yaklaşık 250 KB eder; sınır bolca pay bırakır.
const maxTransferBytes = 32 * 1024 * 1024;

// ------------------------------------------------------------ sürüm vektörü

/// Sınıf günlüğünün özeti: her cihazın bu günlükte görülen en büyük HLC'si.
///
/// Bir cihazın olayları artan HLC ile üretilir; alıcıda D cihazının en büyük
/// HLC'si h ise, D'nin h'ye kadarki olayları alıcıda vardır. Gönderen yalnızca
/// bundan sonrakileri yollar. (Kural hub'dan gelen sırayla korunur; özet
/// yanlışsa en kötü ihtimalle bir olay bir sonraki LAN eşitlemesinde gelir.)
typedef VersionVector = Map<String, Hlc>;

VersionVector versionVectorOf(Iterable<Event> events) {
  final v = <String, Hlc>{};
  for (final e in events) {
    final cur = v[e.deviceId];
    if (cur == null || e.hlc.compareTo(cur) > 0) v[e.deviceId] = e.hlc;
  }
  return v;
}

/// Alıcının özetinden sonra gelen olaylar.
List<Event> eventsAfter(Iterable<Event> events, VersionVector known) => [
      for (final e in events)
        if (known[e.deviceId] == null ||
            e.hlc.compareTo(known[e.deviceId]!) > 0)
          e,
    ];

Map<String, String> versionVectorToJson(VersionVector v) => {
      for (final MapEntry(:key, :value) in v.entries) key: value.toString(),
    };

VersionVector versionVectorFromJson(Map<String, Object?> j) => {
      for (final MapEntry(:key, :value) in j.entries)
        key: Hlc.parse(value! as String),
    };

// ------------------------------------------------------------------- paket

@immutable
class ClassBundle {
  const ClassBundle({
    required this.classId,
    required this.roster,
    required this.events,
  });

  factory ClassBundle.fromJson(Map<String, Object?> j) => ClassBundle(
        classId: j['classId']! as String,
        roster: SignedRoster.fromJson(j['roster']! as Map<String, Object?>),
        events: [
          for (final e in j['events']! as List<Object?>)
            Event.fromJson(e! as Map<String, Object?>),
        ],
      );

  final String classId;
  final SignedRoster roster;
  final List<Event> events;

  Map<String, Object?> toJson() => {
        'classId': classId,
        'roster': roster.toJson(),
        'events': [for (final e in events) e.toJson()],
      };
}

/// Gönderen tarafı: paketi imzalar ve aktarılacak baytları döndürür.
///
/// Yalnızca istemci olay türleri gider; hub'ın kendi olayları
/// (`roster_change`) alıcıya hub'dan gelir.
Future<List<int>> buildTransfer({
  required DeviceSigner signer,
  required SignedDeviceCertificate certificate,
  required List<ClassBundle> classes,
  required DateTime now,
}) async {
  final body = {
    'kind': transferKind,
    'fromDevice': certificate.certificate.deviceId,
    'createdAt': now.toUtc().toIso8601String(),
    'classes': [
      for (final c in classes)
        ClassBundle(
          classId: c.classId,
          roster: c.roster,
          events: [
            for (final e in c.events)
              if (clientEventTypes.contains(e.type)) e,
          ],
        ).toJson(),
    ],
  };
  final data =
      const ZLibEncoder().encodeBytes(utf8.encode(canonicalJson(body)));
  return utf8.encode(jsonEncode({
    'v': _outerVersion,
    'cert': certificate.toJson(),
    'sig': base64.encode(await signer.sign(data)),
    'data': base64.encode(data),
  }));
}

/// Bir sınıf için içe aktarma planı.
class ClassImport {
  ClassImport({
    required this.classId,
    required this.roster,
    required this.rosterUpdated,
  });

  final String classId;

  /// Kullanılacak (yerel ya da gelen, hangisi yeniyse) doğrulanmış roster.
  final VerifiedRoster roster;

  /// Gelen roster yereldekinden yeni: kaydedilmeli.
  final bool rosterUpdated;

  /// Yeni olaylar (alıcıda olmayan).
  final List<Event> events = [];

  /// Alıcıda zaten olan olay sayısı.
  int duplicates = 0;

  /// Kurala uymayan ya da aynı id ile farklı içerikli olaylar.
  final List<RejectedImport> rejected = [];
}

class RejectedImport {
  RejectedImport(this.eventId, this.reason);
  final String eventId;
  final String reason;
}

/// Doğrulanmış paket: alıcı ekranda göndereni gösterir, onay alınca uygular.
class TransferImport {
  TransferImport(this.sender, this.createdAt, this.classes, this.skipped);

  final DeviceCertificate sender;
  final DateTime createdAt;
  final List<ClassImport> classes;

  /// Alıcının sınıfı olmadığı ya da göndereni öğretmen olmadığı için
  /// atlanan sınıflar.
  final List<String> skipped;

  int get newEvents => classes.fold(0, (n, c) => n + c.events.length);
}

/// Alıcı tarafı: paketi doğrular ve neyin alınacağını hesaplar. Hiçbir şey
/// yazmaz.
///
/// - [hubKey]: eşleşmede sabitlenen roster anahtarı.
/// - [localRosters]: alıcının sınıflarının yereldeki imzalı roster'ları.
///   Yalnızca bu sınıflar alınır.
/// - [localLog]: sınıfın yereldeki günlüğü.
Future<TransferImport> openTransfer(
  List<int> bytes, {
  required SimplePublicKey hubKey,
  required DateTime now,
  required Map<String, SignedRoster> localRosters,
  required EventLog Function(String classId) localLog,
}) async {
  final Map<String, Object?> outer;
  final List<int> data;
  final List<int> sig;
  try {
    outer = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
    if (outer['v'] != _outerVersion) throw const FormatException('sürüm');
    data = base64.decode(outer['data']! as String);
    sig = base64.decode(outer['sig']! as String);
  } on Object {
    throw TransferError(TransferProblem.invalid, 'paket biçimi');
  }
  final signed = SignedDeviceCertificate.fromJson(
    outer['cert']! as Map<String, Object?>,
  );
  final cert = await signed.verify(hubKey, now: now);
  if (!await verifyDeviceSignature(cert, data, sig)) {
    throw TransferError(TransferProblem.badSignature);
  }

  final Map<String, Object?> body;
  final List<ClassBundle> bundles;
  try {
    final plain = const ZLibDecoder().decodeBytes(data);
    if (plain.length > maxTransferBytes) throw const FormatException('boyut');
    body = jsonDecode(utf8.decode(plain)) as Map<String, Object?>;
    if (body['kind'] != transferKind) throw const FormatException('tür');
    bundles = [
      for (final c in body['classes']! as List<Object?>)
        ClassBundle.fromJson(c! as Map<String, Object?>),
    ];
  } on Object {
    throw TransferError(TransferProblem.invalid, 'paket içeriği');
  }
  if (body['fromDevice'] != cert.deviceId) {
    throw TransferError(TransferProblem.badSignature, 'cihaz uyuşmuyor');
  }

  final verifier = RosterVerifier(hubKey);
  final classes = <ClassImport>[];
  final skipped = <String>[];
  var common = 0;
  for (final b in bundles) {
    final local = localRosters[b.classId];
    if (local == null || b.roster.roster.classId != b.classId) {
      skipped.add(b.classId);
      continue;
    }
    common++;
    final localVerified = await verifier.verify(local);
    var roster = localVerified;
    var updated = false;
    if (b.roster.roster.version > local.roster.version) {
      try {
        roster = await verifier.verify(b.roster, current: localVerified);
        updated = true;
      } on RosterVerificationError {
        throw TransferError(TransferProblem.untrustedSender, 'roster imzası');
      }
    }
    // Gönderen güncel roster'da bu sınıfın öğretmeni olmalı; sınıftan
    // çıkarılmış öğretmenin sertifikası o sınıf için geçmez.
    if (!cert.classIds.contains(b.classId) ||
        roster.canSignIn(cert.accountId, MemberRole.teacher) !=
            SignInDecision.allowed) {
      skipped.add(b.classId);
      continue;
    }
    final plan = ClassImport(
      classId: b.classId,
      roster: roster,
      rosterUpdated: updated,
    );
    final log = localLog(b.classId);
    final batchIds = {for (final e in b.events) e.id};
    bool exists(String id) => log.contains(id) || batchIds.contains(id);
    final seen = <String, Event>{};
    for (final e in b.events) {
      final mine = log[e.id] ?? seen[e.id];
      seen[e.id] = mine ?? e;
      if (mine != null) {
        if (mine.canonical == e.canonical) {
          plan.duplicates++;
        } else {
          plan.rejected.add(RejectedImport(e.id, 'aynı id, farklı içerik'));
        }
        continue;
      }
      final problem = clientEventProblem(roster.roster, e, exists: exists);
      if (problem != null) {
        plan.rejected.add(RejectedImport(e.id, problem));
      } else {
        plan.events.add(e);
      }
    }
    classes.add(plan);
  }
  if (common == 0) throw TransferError(TransferProblem.noCommonClass);
  if (classes.isEmpty) throw TransferError(TransferProblem.senderNotTeacher);
  return TransferImport(
    cert,
    DateTime.tryParse(body['createdAt'] as String? ?? '') ?? now,
    classes,
    skipped,
  );
}
