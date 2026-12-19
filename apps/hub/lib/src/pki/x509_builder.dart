/// ECDSA P-256 anahtarları ve X.509 v3 sertifika üretimi (RFC 5280).
///
/// `basic_utils` gibi hazır paketler SAN'daki IP adreslerini DNS adı olarak
/// kodladığı için kendi üreticimizi yazdık (ADR-009). Telefonlar hub'a LAN
/// IP'siyle bağlandığından IP SAN'ın doğru (`[7]` etiketiyle) kodlanması şarttır.
library;

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:meta/meta.dart';
import 'package:pointycastle/export.dart';

import 'der.dart';

// Nesne tanımlayıcıları
const _oidEcPublicKey = '1.2.840.10045.2.1';
const _oidPrime256v1 = '1.2.840.10045.3.1.7';
const _oidEcdsaWithSha256 = '1.2.840.10045.4.3.2';
const _oidCommonName = '2.5.4.3';
const _oidOrganization = '2.5.4.10';
const _oidBasicConstraints = '2.5.29.19';
const _oidKeyUsage = '2.5.29.15';
const _oidExtKeyUsage = '2.5.29.37';
const _oidSubjectAltName = '2.5.29.17';
const _oidSubjectKeyId = '2.5.29.14';
const _oidAuthorityKeyId = '2.5.29.35';
const _oidServerAuth = '1.3.6.1.5.5.7.3.1';

final _curve = ECCurve_secp256r1();

SecureRandom _secureRandom() {
  final rnd = Random.secure();
  return FortunaRandom()
    ..seed(KeyParameter(
      Uint8List.fromList(List<int>.generate(32, (_) => rnd.nextInt(256))),
    ));
}

/// ECDSA P-256 anahtar çifti.
@immutable
class EcKeyPair {
  const EcKeyPair._(this.privateKey, this.publicKey);

  factory EcKeyPair.generate() {
    final gen = ECKeyGenerator()
      ..init(ParametersWithRandom(
        ECKeyGeneratorParameters(_curve),
        _secureRandom(),
      ));
    final pair = gen.generateKeyPair();
    return EcKeyPair._(pair.privateKey, pair.publicKey);
  }

  /// 32 baytlık özel skalerden (anahtar deposundan yükleme).
  factory EcKeyPair.fromPrivateBytes(List<int> d) {
    final scalar = bytesToBigInt(d);
    final q = _curve.G * scalar;
    return EcKeyPair._(ECPrivateKey(scalar, _curve), ECPublicKey(q, _curve));
  }

  final ECPrivateKey privateKey;
  final ECPublicKey publicKey;

  /// Özel skaler, 32 bayt.
  Uint8List get privateBytes => bigIntToBytes(privateKey.d!, length: 32);

  /// Sıkıştırılmamış açık nokta (0x04 || X || Y), 65 bayt.
  Uint8List get publicBytes => publicKey.Q!.getEncoded(false);

  /// SubjectPublicKeyInfo (RFC 5480).
  Uint8List get subjectPublicKeyInfo => derSequence([
        derSequence([derOid(_oidEcPublicKey), derOid(_oidPrime256v1)]),
        derBitString(publicBytes),
      ]);

  /// SEC1 "EC PRIVATE KEY" PEM (RFC 5915); Dart'ın SecurityContext'i okur.
  String privateKeyPem() => toPem(
        'EC PRIVATE KEY',
        derSequence([
          derSmallInteger(1),
          derOctetString(privateBytes),
          derExplicit(0, derOid(_oidPrime256v1)),
          derExplicit(1, derBitString(publicBytes)),
        ]),
      );

  /// SHA-256 ile deterministik ECDSA (RFC 6979); DER SEQUENCE{r, s}.
  Uint8List sign(List<int> message) {
    final signer = ECDSASigner(SHA256Digest(), HMac(SHA256Digest(), 64))
      ..init(true, PrivateKeyParameter<ECPrivateKey>(privateKey));
    final sig =
        signer.generateSignature(Uint8List.fromList(message)) as ECSignature;
    return derSequence([derInteger(sig.r), derInteger(sig.s)]);
  }
}

/// Sertifika konusu (Distinguished Name).
@immutable
class CertName {
  const CertName({required this.commonName, this.organization});

  final String commonName;
  final String? organization;

  Uint8List encode() => derSequence([
        if (organization != null)
          derSet([
            derSequence(
                [derOid(_oidOrganization), derUtf8String(organization!)]),
          ]),
        derSet([
          derSequence([derOid(_oidCommonName), derUtf8String(commonName)]),
        ]),
      ]);
}

/// Anahtar tanımlayıcı: açık anahtarın SHA-1 özeti (RFC 5280 §4.2.1.2, yöntem 1).
Uint8List keyIdentifier(EcKeyPair key) {
  final d = SHA1Digest();
  return d.process(key.publicBytes);
}

Uint8List _extension(String oid, List<int> value, {bool critical = false}) =>
    derSequence([
      derOid(oid),
      if (critical) derBoolean(true),
      derOctetString(value),
    ]);

/// Pozitif, 16 baytlık rastgele seri numarası.
BigInt _randomSerial() {
  final rnd = Random.secure();
  final bytes = List<int>.generate(16, (_) => rnd.nextInt(256));
  bytes[0] &= 0x7f;
  bytes[0] |= 0x01; // baştaki sıfırlar olmasın
  return bytesToBigInt(bytes);
}

/// Üretilen bir sertifika.
@immutable
class Certificate {
  const Certificate({
    required this.der,
    required this.notBefore,
    required this.notAfter,
  });

  final Uint8List der;
  final DateTime notBefore;
  final DateTime notAfter;

  String get pem => toPem('CERTIFICATE', der);
}

/// X.509 v3 sertifikası üretir ve [issuerKey] ile imzalar.
Certificate buildCertificate({
  required CertName subject,
  required EcKeyPair subjectKey,
  required CertName issuer,
  required EcKeyPair issuerKey,
  required DateTime notBefore,
  required DateTime notAfter,
  required bool isCa,
  List<String> dnsNames = const [],
  List<InternetAddress> ipAddresses = const [],
}) {
  final algorithm = derSequence([derOid(_oidEcdsaWithSha256)]);

  final extensions = <Uint8List>[
    _extension(
      _oidBasicConstraints,
      isCa
          ? derSequence([derBoolean(true), derSmallInteger(0)])
          : derSequence(const []),
      critical: true,
    ),
    _extension(
      _oidKeyUsage,
      // CA: keyCertSign (bit 5) + cRLSign (bit 6); sunucu: digitalSignature (bit 0)
      derNamedBits(isCa ? 0x06 : 0x80),
      critical: true,
    ),
    _extension(_oidSubjectKeyId, derOctetString(keyIdentifier(subjectKey))),
    _extension(
      _oidAuthorityKeyId,
      derSequence([derImplicit(0, keyIdentifier(issuerKey))]),
    ),
    if (!isCa)
      _extension(_oidExtKeyUsage, derSequence([derOid(_oidServerAuth)])),
    if (dnsNames.isNotEmpty || ipAddresses.isNotEmpty)
      _extension(
        _oidSubjectAltName,
        derSequence([
          for (final dns in dnsNames) derImplicit(2, dns.codeUnits),
          for (final ip in ipAddresses) derImplicit(7, ip.rawAddress),
        ]),
      ),
  ];

  final tbs = derSequence([
    derExplicit(0, derSmallInteger(2)), // v3
    derInteger(_randomSerial()),
    algorithm,
    issuer.encode(),
    derSequence([derTime(notBefore), derTime(notAfter)]),
    subject.encode(),
    subjectKey.subjectPublicKeyInfo,
    derExplicit(3, derSequence(extensions)),
  ]);

  final der = derSequence([
    tbs,
    algorithm,
    derBitString(issuerKey.sign(tbs)),
  ]);
  return Certificate(der: der, notBefore: notBefore, notAfter: notAfter);
}
