import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:meta/meta.dart';

import 'roster.dart';

/// İmzalı roster: hub'dan cihaza giden biçim.
@immutable
class SignedRoster {
  const SignedRoster({
    required this.roster,
    required this.signature,
    required this.keyId,
  });

  factory SignedRoster.fromJson(Map<String, Object?> json) => SignedRoster(
        roster: Roster.fromJson(json['roster'] as Map<String, Object?>),
        signature: base64Decode(json['signature'] as String),
        keyId: json['keyId'] as String,
      );

  final Roster roster;
  final List<int> signature;

  /// İmzalayan hub anahtarının kimliği (açık anahtarın SHA-256 özetinin başı).
  final String keyId;

  Map<String, Object?> toJson() => {
        'roster': roster.toJson(),
        'signature': base64Encode(signature),
        'keyId': keyId,
      };
}

final _ed25519 = Ed25519();

/// Açık anahtarın kısa kimliği.
Future<String> keyIdOf(SimplePublicKey publicKey) async {
  final hash = await Sha256().hash(publicKey.bytes);
  return base64Url.encode(hash.bytes.sublist(0, 9));
}

/// Hub tarafı: roster'ı Ed25519 ile imzalar (ADR-007).
class RosterSigner {
  RosterSigner._(this._keyPair, this.publicKey, this.keyId);

  /// Yeni anahtar çifti üretir (hub ilk kurulumu).
  static Future<RosterSigner> generate() async =>
      fromKeyPair(await _ed25519.newKeyPair());

  /// 32 baytlık tohumdan anahtar çifti (hub anahtar deposundan yükleme).
  static Future<RosterSigner> fromSeed(List<int> seed) async =>
      fromKeyPair(await _ed25519.newKeyPairFromSeed(seed));

  static Future<RosterSigner> fromKeyPair(KeyPair keyPair) async {
    final publicKey = await keyPair.extractPublicKey() as SimplePublicKey;
    return RosterSigner._(keyPair, publicKey, await keyIdOf(publicKey));
  }

  final KeyPair _keyPair;
  final SimplePublicKey publicKey;
  final String keyId;

  Future<SignedRoster> sign(Roster roster) async => SignedRoster(
        roster: roster,
        signature: await signBytes(roster.canonicalBytes),
        keyId: keyId,
      );

  /// Ham imza. Yalnızca tür etiketi taşıyan kanonik baytlar için kullanılır
  /// (roster, üye kesiti); böylece bir imza başka türde yeniden kullanılamaz.
  Future<List<int>> signBytes(List<int> bytes) async =>
      (await _ed25519.sign(bytes, keyPair: _keyPair)).bytes;
}

/// Roster doğrulanamadığında fırlatılır.
class RosterVerificationError implements Exception {
  RosterVerificationError(this.reason);

  final String reason;

  @override
  String toString() => 'RosterVerificationError: $reason';
}

/// Giriş denemesinin sonucu.
enum SignInDecision {
  allowed,

  /// Roster'da yok: giriş yapılamaz (§3.2).
  notInRoster,

  /// Roster'da var ama başka rolle.
  roleMismatch,

  /// SMS ile bilgilendirilen veli: giriş yapamaz, yalnızca SMS alır (§3.3).
  smsOnly,
}

/// İmzası doğrulanmış roster.
///
/// Kurucusu gizlidir: bu nesne **yalnızca** [RosterVerifier.verify] ile
/// üretilebilir. Giriş kontrolü ([canSignIn]) yalnızca burada olduğundan,
/// doğrulanmamış bir roster'la giriş yapmak tür düzeyinde imkânsızdır (ADR-007).
@immutable
class VerifiedRoster {
  const VerifiedRoster._(this.signed);

  final SignedRoster signed;

  Roster get roster => signed.roster;
  int get version => roster.version;

  SignInDecision canSignIn(String personId, MemberRole role) {
    final m = roster.member(personId);
    if (m == null) return SignInDecision.notInRoster;
    if (m.role != role) return SignInDecision.roleMismatch;
    if (m.role == MemberRole.guardian && m.contactMode == ContactMode.sms) {
      return SignInDecision.smsOnly;
    }
    return SignInDecision.allowed;
  }
}

/// Cihaz tarafı: hub'ın açık anahtarıyla roster'ı doğrular.
class RosterVerifier {
  RosterVerifier(this.hubPublicKey);

  final SimplePublicKey hubPublicKey;

  /// İmzayı doğrular. [current] verilirse sınıf aynı olmalı ve sürüm büyük olmalıdır.
  Future<VerifiedRoster> verify(
    SignedRoster signed, {
    VerifiedRoster? current,
  }) async {
    if (signed.keyId != await keyIdOf(hubPublicKey)) {
      throw RosterVerificationError('bilinmeyen imza anahtarı');
    }
    final ok = await _ed25519.verify(
      signed.roster.canonicalBytes,
      signature: Signature(signed.signature, publicKey: hubPublicKey),
    );
    if (!ok) throw RosterVerificationError('imza geçersiz');

    if (current != null) {
      if (current.roster.classId != signed.roster.classId) {
        throw RosterVerificationError('farklı sınıfın roster\'ı');
      }
      if (signed.roster.version <= current.version) {
        throw RosterVerificationError(
          'eski sürüm (${signed.roster.version} ≤ ${current.version})',
        );
      }
    }
    return VerifiedRoster._(signed);
  }
}
