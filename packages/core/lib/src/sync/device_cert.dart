/// Cihaz sertifikası (ADR-016, QR ve dosya bölümü).
///
/// Hub olmadan yapılan aktarımda (QR, `.lumen`) alıcı, paketi **kimin**
/// gönderdiğini bilmelidir. Hub, öğretmen cihazının Ed25519 açık anahtarını
/// roster anahtarıyla imzalar: "bu anahtar, şu sınıfların öğretmeni şu kişinin
/// cihazına aittir, şu tarihe kadar". Gönderen paketi kendi anahtarıyla
/// imzalar; alıcı hub'ın sabitlenmiş açık anahtarıyla zinciri doğrular.
library;

import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:meta/meta.dart';

import '../roster/roster_signer.dart';
import '../util/canonical_json.dart';

const deviceCertKind = 'lumen.device-cert.v1';

final _ed25519 = Ed25519();

/// Aktarım doğrulanamadı.
class TransferError implements Exception {
  TransferError(this.problem, [this.detail]);

  final TransferProblem problem;
  final String? detail;

  @override
  String toString() => 'TransferError($problem${detail == null ? '' : ': '
      '$detail'})';
}

enum TransferProblem {
  /// Biçim bozuk ya da sürüm tanınmıyor.
  invalid,

  /// Sertifika bu okulun hub'ı tarafından imzalanmamış.
  untrustedSender,

  /// Sertifikanın süresi dolmuş.
  expired,

  /// Paket imzası sertifikadaki anahtarla doğrulanmıyor.
  badSignature,

  /// Gönderen, ortak sınıfların hiçbirinin öğretmeni değil.
  senderNotTeacher,

  /// Alıcıyla ortak sınıf yok.
  noCommonClass,
}

@immutable
class DeviceCertificate {
  DeviceCertificate({
    required this.deviceId,
    required this.accountId,
    required this.displayName,
    required Iterable<String> classIds,
    required this.publicKey,
    required this.issuedAt,
    required this.expiresAt,
  }) : classIds = List.unmodifiable(classIds.toList()..sort());

  factory DeviceCertificate.fromJson(Map<String, Object?> j) {
    if (j['kind'] != deviceCertKind) {
      throw TransferError(TransferProblem.invalid, 'sertifika türü');
    }
    return DeviceCertificate(
      deviceId: j['deviceId']! as String,
      accountId: j['accountId']! as String,
      displayName: j['displayName']! as String,
      classIds: [for (final c in j['classIds']! as List<Object?>) c! as String],
      publicKey: j['publicKey']! as String,
      issuedAt: DateTime.parse(j['issuedAt']! as String),
      expiresAt: DateTime.parse(j['expiresAt']! as String),
    );
  }

  final String deviceId;

  /// Hub hesabının kimliği (öğretmen).
  final String accountId;
  final String displayName;

  /// Sertifika verildiğinde öğretmenin sınıfları. Alıcı ayrıca güncel
  /// roster'a bakar: sınıftan çıkarılmış öğretmen reddedilir.
  final List<String> classIds;

  /// Base64 Ed25519 açık anahtarı.
  final String publicKey;
  final DateTime issuedAt;
  final DateTime expiresAt;

  Map<String, Object?> toJson() => {
        'kind': deviceCertKind,
        'deviceId': deviceId,
        'accountId': accountId,
        'displayName': displayName,
        'classIds': classIds,
        'publicKey': publicKey,
        'issuedAt': issuedAt.toUtc().toIso8601String(),
        'expiresAt': expiresAt.toUtc().toIso8601String(),
      };

  /// İmzalanan baytlar. `kind` alanı imzanın başka türde (roster, kesit)
  /// yeniden kullanılmasını engeller.
  List<int> get canonicalBytes => utf8.encode(canonicalJson(toJson()));

  SimplePublicKey get _key =>
      SimplePublicKey(base64.decode(publicKey), type: KeyPairType.ed25519);
}

@immutable
class SignedDeviceCertificate {
  const SignedDeviceCertificate({
    required this.certificate,
    required this.signature,
    required this.keyId,
  });

  factory SignedDeviceCertificate.fromJson(Map<String, Object?> j) {
    try {
      return SignedDeviceCertificate(
        certificate: DeviceCertificate.fromJson(
          j['certificate']! as Map<String, Object?>,
        ),
        signature: base64.decode(j['signature']! as String),
        keyId: j['keyId']! as String,
      );
    } on TransferError {
      rethrow;
    } on Object {
      throw TransferError(TransferProblem.invalid, 'sertifika biçimi');
    }
  }

  final DeviceCertificate certificate;
  final List<int> signature;
  final String keyId;

  Map<String, Object?> toJson() => {
        'certificate': certificate.toJson(),
        'signature': base64.encode(signature),
        'keyId': keyId,
      };

  /// Hub imzasını ve süreyi denetler.
  Future<DeviceCertificate> verify(
    SimplePublicKey hubKey, {
    required DateTime now,
  }) async {
    if (keyId != await keyIdOf(hubKey)) {
      throw TransferError(TransferProblem.untrustedSender, 'başka hub');
    }
    final ok = await _ed25519.verify(
      certificate.canonicalBytes,
      signature: Signature(signature, publicKey: hubKey),
    );
    if (!ok) throw TransferError(TransferProblem.untrustedSender, 'imza');
    if (!now.isBefore(certificate.expiresAt)) {
      throw TransferError(TransferProblem.expired);
    }
    return certificate;
  }
}

/// Hub tarafı: sertifikayı roster anahtarıyla imzalar.
Future<SignedDeviceCertificate> signDeviceCertificate(
  RosterSigner signer,
  DeviceCertificate cert,
) async =>
    SignedDeviceCertificate(
      certificate: cert,
      signature: await signer.signBytes(cert.canonicalBytes),
      keyId: signer.keyId,
    );

/// Cihazın Ed25519 imza anahtarı. Tohum cihazın şifreli veritabanında durur.
class DeviceSigner {
  DeviceSigner._(this._keyPair, this.publicKey, this.seed);

  static Future<DeviceSigner> generate() async =>
      _from(await _ed25519.newKeyPair());

  static Future<DeviceSigner> fromSeed(List<int> seed) async =>
      _from(await _ed25519.newKeyPairFromSeed(seed));

  static Future<DeviceSigner> _from(SimpleKeyPair kp) async => DeviceSigner._(
        kp,
        await kp.extractPublicKey(),
        await kp.extractPrivateKeyBytes(),
      );

  final SimpleKeyPair _keyPair;
  final SimplePublicKey publicKey;

  /// Saklanacak 32 baytlık tohum.
  final List<int> seed;

  String get publicKeyBase64 => base64.encode(publicKey.bytes);

  Future<List<int>> sign(List<int> bytes) async =>
      (await _ed25519.sign(bytes, keyPair: _keyPair)).bytes;
}

/// Gönderen imzasını sertifikadaki anahtarla doğrular.
Future<bool> verifyDeviceSignature(
  DeviceCertificate cert,
  List<int> bytes,
  List<int> signature,
) =>
    _ed25519.verify(
      bytes,
      signature: Signature(signature, publicKey: cert._key),
    );
