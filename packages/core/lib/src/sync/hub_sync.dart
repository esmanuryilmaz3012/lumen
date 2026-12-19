/// Öğretmen cihazı ile hub arasındaki LAN eşitleme mesajları (ADR-016).
///
/// Tek bir istek-yanıt çifti hem gönderir hem alır:
/// - İstek: her sınıf için cihazın hub'a iletmediği olaylar (`events`) ve
///   hub'dan en son aldığı sıra numarası (`sinceSeq`).
/// - Yanıt: öğretmenin **şu anki** tüm sınıfları için imzalı roster, o sıradan
///   sonraki olaylar, reddedilen olaylar ve yeni sıra numarası.
///
/// Mesajlar [SealedBox] içinde taşınır; biçim burada olduğundan hub ve cihaz
/// aynı kodu kullanır.
library;

import 'package:meta/meta.dart';

import '../events/event.dart';
import '../roster/roster_signer.dart';
import 'device_cert.dart';

/// Hub bir yanıtta sınıf başına en fazla bu kadar olay döner; fazlası için
/// cihaz isteği tekrarlar ([ClassPull.hasMore]).
const int hubSyncPageSize = 1000;

@immutable
class ClassPush {
  const ClassPush({
    required this.classId,
    required this.sinceSeq,
    this.events = const [],
  });

  factory ClassPush.fromJson(Map<String, Object?> j) => ClassPush(
        classId: j['classId']! as String,
        sinceSeq: (j['sinceSeq'] as int?) ?? 0,
        events: [
          for (final e in (j['events'] as List<Object?>?) ?? const [])
            Event.fromJson(e! as Map<String, Object?>),
        ],
      );

  final String classId;
  final int sinceSeq;
  final List<Event> events;

  Map<String, Object?> toJson() => {
        'classId': classId,
        'sinceSeq': sinceSeq,
        'events': [for (final e in events) e.toJson()],
      };
}

@immutable
class HubSyncRequest {
  const HubSyncRequest({
    required this.deviceId,
    required this.classes,
    this.devicePublicKey,
  });

  factory HubSyncRequest.fromJson(Map<String, Object?> j) {
    if (j['kind'] != kind) throw const FormatException('eşitleme isteği değil');
    return HubSyncRequest(
      deviceId: j['deviceId']! as String,
      classes: [
        for (final c in j['classes']! as List<Object?>)
          ClassPush.fromJson(c! as Map<String, Object?>),
      ],
      devicePublicKey: j['devicePublicKey'] as String?,
    );
  }

  static const kind = 'lumen.hub-sync.req.v1';

  final String deviceId;
  final List<ClassPush> classes;

  /// Cihazın Ed25519 açık anahtarı (base64). Verilirse hub yanıtta imzalı
  /// cihaz sertifikası döner (QR ve dosya aktarımı için, ADR-016).
  final String? devicePublicKey;

  Map<String, Object?> toJson() => {
        'kind': kind,
        'deviceId': deviceId,
        'classes': [for (final c in classes) c.toJson()],
        if (devicePublicKey != null) 'devicePublicKey': devicePublicKey,
      };
}

/// Hub'ın kabul etmediği olay; cihaz onu yerel günlükten çıkarır.
@immutable
class RejectedEvent {
  const RejectedEvent(this.id, this.reason);

  factory RejectedEvent.fromJson(Map<String, Object?> j) =>
      RejectedEvent(j['id']! as String, j['reason']! as String);

  final String id;
  final String reason;

  Map<String, Object?> toJson() => {'id': id, 'reason': reason};
}

@immutable
class ClassPull {
  const ClassPull({
    required this.classId,
    required this.roster,
    required this.events,
    required this.lastSeq,
    required this.hasMore,
    this.accepted = const [],
    this.rejected = const [],
  });

  factory ClassPull.fromJson(Map<String, Object?> j) => ClassPull(
        classId: j['classId']! as String,
        roster: SignedRoster.fromJson(j['roster']! as Map<String, Object?>),
        events: [
          for (final e in j['events']! as List<Object?>)
            Event.fromJson(e! as Map<String, Object?>),
        ],
        lastSeq: j['lastSeq']! as int,
        hasMore: j['hasMore']! as bool,
        accepted: [
          for (final id in (j['accepted'] as List<Object?>?) ?? const [])
            id! as String,
        ],
        rejected: [
          for (final r in (j['rejected'] as List<Object?>?) ?? const [])
            RejectedEvent.fromJson(r! as Map<String, Object?>),
        ],
      );

  final String classId;
  final SignedRoster roster;

  /// `sinceSeq`'ten sonraki olaylar (cihazın az önce gönderdikleri dahil).
  final List<Event> events;

  /// Yanıttaki son olayın sıra numarası; bir sonraki istekte `sinceSeq` olur.
  final int lastSeq;
  final bool hasMore;

  /// Gönderilen olaylardan hub'da kalıcı olanlar (yeni veya zaten vardı).
  final List<String> accepted;
  final List<RejectedEvent> rejected;

  Map<String, Object?> toJson() => {
        'classId': classId,
        'roster': roster.toJson(),
        'events': [for (final e in events) e.toJson()],
        'lastSeq': lastSeq,
        'hasMore': hasMore,
        'accepted': accepted,
        'rejected': [for (final r in rejected) r.toJson()],
      };
}

@immutable
class HubSyncResponse {
  const HubSyncResponse({
    required this.classes,
    this.dropped = const [],
    this.certificate,
  });

  factory HubSyncResponse.fromJson(Map<String, Object?> j) {
    if (j['kind'] != kind) {
      throw const FormatException('eşitleme yanıtı değil');
    }
    return HubSyncResponse(
      classes: [
        for (final c in j['classes']! as List<Object?>)
          ClassPull.fromJson(c! as Map<String, Object?>),
      ],
      dropped: [
        for (final id in (j['dropped'] as List<Object?>?) ?? const [])
          id! as String,
      ],
      certificate: j['certificate'] == null
          ? null
          : SignedDeviceCertificate.fromJson(
              j['certificate']! as Map<String, Object?>,
            ),
    );
  }

  static const kind = 'lumen.hub-sync.res.v1';

  /// Öğretmenin şu an öğretmeni olduğu sınıfların hepsi.
  final List<ClassPull> classes;

  /// İstekte gelen ama öğretmenin artık öğretmeni olmadığı sınıflar: cihaz
  /// bunların verisini siler; gönderilen olayları da kabul edilmemiştir.
  final List<String> dropped;

  /// İstekte cihaz anahtarı varsa: hub imzalı cihaz sertifikası.
  final SignedDeviceCertificate? certificate;

  Map<String, Object?> toJson() => {
        'kind': kind,
        'classes': [for (final c in classes) c.toJson()],
        'dropped': dropped,
        if (certificate != null) 'certificate': certificate!.toJson(),
      };
}
