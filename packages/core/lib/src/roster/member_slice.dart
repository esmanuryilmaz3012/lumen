import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:meta/meta.dart';

import '../events/event.dart';
import '../events/event_log.dart';
import '../events/projection.dart';
import '../util/canonical_json.dart';
import 'roster.dart';
import 'roster_signer.dart';

/// Öğrenci veya velinin cihazına giden olay kesiti (ADR-010).
///
/// Hub, [projectForMember] ile süzülmüş olayları roster imza anahtarıyla
/// imzalar. Cihaz kesiti, aynı sınıfın doğrulanmış roster'ına bağlı olarak
/// doğrular: kesit hangi roster sürümüne göre hesaplandıysa onu taşır.
@immutable
class MemberSlice {
  MemberSlice({
    required this.classId,
    required this.personId,
    required this.rosterVersion,
    required this.issuedAt,
    required List<Event> events,
  }) : events = List.unmodifiable(events);

  /// Hub tarafı: tam günlükten kişinin kesitini üretir.
  factory MemberSlice.project({
    required EventLog log,
    required Roster roster,
    required String personId,
    required String issuedAt,
  }) =>
      MemberSlice(
        classId: roster.classId,
        personId: personId,
        rosterVersion: roster.version,
        issuedAt: issuedAt,
        events: projectForMember(log, roster, personId).events,
      );

  factory MemberSlice.fromJson(Map<String, Object?> json) {
    if (json['kind'] != _kind) {
      throw const FormatException('kesit biçimi tanınmadı');
    }
    return MemberSlice(
      classId: json['classId'] as String,
      personId: json['personId'] as String,
      rosterVersion: json['rosterVersion'] as int,
      issuedAt: json['issuedAt'] as String,
      events: [
        for (final e in json['events'] as List<Object?>)
          Event.fromJson(e as Map<String, Object?>),
      ],
    );
  }

  /// İmzalı baytlarda tür etiketi: imzalı bir roster kesit yerine
  /// (ya da tersi) kabul edilemez.
  static const _kind = 'lumen.member-slice.v1';

  final String classId;
  final String personId;
  final int rosterVersion;

  /// ISO-8601 UTC; cihaz "son eşitleme" olarak gösterir.
  final String issuedAt;
  final List<Event> events;

  EventLog toLog() => EventLog(events);

  Map<String, Object?> toJson() => {
        'kind': _kind,
        'classId': classId,
        'personId': personId,
        'rosterVersion': rosterVersion,
        'issuedAt': issuedAt,
        'events': [for (final e in events) e.toJson()],
      };

  List<int> get canonicalBytes => utf8.encode(canonicalJson(toJson()));
}

@immutable
class SignedSlice {
  const SignedSlice({
    required this.slice,
    required this.signature,
    required this.keyId,
  });

  factory SignedSlice.fromJson(Map<String, Object?> json) => SignedSlice(
        slice: MemberSlice.fromJson(json['slice'] as Map<String, Object?>),
        signature: base64Decode(json['signature'] as String),
        keyId: json['keyId'] as String,
      );

  final MemberSlice slice;
  final List<int> signature;
  final String keyId;

  Map<String, Object?> toJson() => {
        'slice': slice.toJson(),
        'signature': base64Encode(signature),
        'keyId': keyId,
      };
}

/// Doğrulanmış kesit; yalnızca [verifySlice] üretir.
@immutable
class VerifiedSlice {
  const VerifiedSlice._(this.signed);

  final SignedSlice signed;

  MemberSlice get slice => signed.slice;
  EventLog get log => slice.toLog();
}

final _ed25519 = Ed25519();

extension SliceSigning on RosterSigner {
  Future<SignedSlice> signSlice(MemberSlice slice) async => SignedSlice(
        slice: slice,
        signature: await signBytes(slice.canonicalBytes),
        keyId: keyId,
      );
}

extension SliceVerification on RosterVerifier {
  /// Kesitin imzasını ve [roster] ile tutarlılığını doğrular: aynı sınıf,
  /// aynı roster sürümü ve kişi bu roster'da.
  Future<VerifiedSlice> verifySlice(
    SignedSlice signed, {
    required VerifiedRoster roster,
  }) async {
    if (signed.keyId != await keyIdOf(hubPublicKey)) {
      throw RosterVerificationError('bilinmeyen imza anahtarı');
    }
    final ok = await _ed25519.verify(
      signed.slice.canonicalBytes,
      signature: Signature(signed.signature, publicKey: hubPublicKey),
    );
    if (!ok) throw RosterVerificationError('kesit imzası geçersiz');
    final s = signed.slice;
    if (s.classId != roster.roster.classId) {
      throw RosterVerificationError('kesit başka sınıfa ait');
    }
    if (s.rosterVersion != roster.version) {
      throw RosterVerificationError(
        'kesit roster sürümü uyuşmuyor (${s.rosterVersion} ≠ ${roster.version})',
      );
    }
    if (roster.roster.member(s.personId) == null) {
      throw RosterVerificationError('kesitin sahibi roster\'da yok');
    }
    return VerifiedSlice._(signed);
  }
}
