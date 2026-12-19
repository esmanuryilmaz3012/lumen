import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:meta/meta.dart';
import 'package:pointycastle/export.dart' show SHA256Digest;

import 'x509_builder.dart';

/// Sunucu sertifikasının geçerlilik süresi. Apple, kullanıcının eklediği
/// CA'lardan çıkan sertifikalar için 825 günü aşmayı kabul etmez; tarayıcıların
/// genel 398 gün sınırının da altında kalıyoruz (ADR-009).
const serverCertValidity = Duration(days: 397);

/// Bu kadar süre kaldığında sertifika açılışta yenilenir.
const serverCertRenewBefore = Duration(days: 30);

const caValidity = Duration(days: 3650);

/// Sertifikadaki sabit DNS adları.
const serverDnsNames = ['lumen-hub.local', 'localhost'];

/// Okulun yerel sertifika yetkilisi.
@immutable
class LocalCa {
  const LocalCa({required this.key, required this.name, required this.cert});

  /// Yeni CA (hub ilk kurulumu).
  factory LocalCa.create({required String schoolName, DateTime? now}) {
    final t = (now ?? DateTime.now()).toUtc();
    final key = EcKeyPair.generate();
    final name = caNameFor(schoolName);
    final cert = buildCertificate(
      subject: name,
      subjectKey: key,
      issuer: name,
      issuerKey: key,
      notBefore: t.subtract(const Duration(hours: 1)),
      notAfter: t.add(caValidity),
      isCa: true,
    );
    return LocalCa(key: key, name: name, cert: cert);
  }

  final EcKeyPair key;
  final CertName name;
  final Certificate cert;

  static CertName caNameFor(String schoolName) =>
      CertName(commonName: 'Lumen Yerel CA', organization: schoolName);

  /// Sunucu (TLS) sertifikası düzenler.
  Certificate issueServerCert({
    required EcKeyPair serverKey,
    required List<InternetAddress> ipAddresses,
    List<String> dnsNames = serverDnsNames,
    DateTime? now,
  }) {
    final t = (now ?? DateTime.now()).toUtc();
    return buildCertificate(
      subject: CertName(
        commonName: 'lumen-hub.local',
        organization: name.organization,
      ),
      subjectKey: serverKey,
      issuer: name,
      issuerKey: key,
      notBefore: t.subtract(const Duration(hours: 1)),
      notAfter: t.add(serverCertValidity),
      isCa: false,
      dnsNames: dnsNames,
      ipAddresses: ipAddresses,
    );
  }

  /// CA sertifikasının SHA-256 parmak izi; QR ile eşleşmede doğrulanır.
  String get fingerprint => certificateFingerprint(cert.der);
}

/// "sha256:AB:CD:..." biçiminde parmak izi.
String certificateFingerprint(List<int> der) {
  final hash = SHA256Digest().process(Uint8List.fromList(der));
  final hex = [
    for (final b in hash) b.toRadixString(16).padLeft(2, '0').toUpperCase(),
  ];
  return 'sha256:${hex.join(':')}';
}

/// Sunucu sertifikasının yenileme kararı için tutulan bilgi.
@immutable
class ServerCertMeta {
  const ServerCertMeta({required this.notAfter, required this.ipAddresses});

  factory ServerCertMeta.fromJson(Map<String, Object?> json) => ServerCertMeta(
        notAfter: DateTime.parse(json['notAfter'] as String),
        ipAddresses: [
          for (final ip in json['ipAddresses'] as List<Object?>) ip as String
        ],
      );

  final DateTime notAfter;
  final List<String> ipAddresses;

  Map<String, Object?> toJson() => {
        'notAfter': notAfter.toUtc().toIso8601String(),
        'ipAddresses': ipAddresses,
      };

  String encode() => jsonEncode(toJson());

  /// Süre azaldıysa veya hub'ın IP adresleri değiştiyse yenilenmeli.
  bool needsRenewal(List<InternetAddress> currentIps, DateTime now) {
    if (now.toUtc().add(serverCertRenewBefore).isAfter(notAfter)) return true;
    final current = {for (final ip in currentIps) ip.address};
    return !current.every(ipAddresses.toSet().contains);
  }
}

/// Sanal makine, WSL, Docker ve VPN bağdaştırıcıları: telefonlar bunlara
/// ulaşamaz, bu yüzden eşleşme QR'ında birincil adres olmamalılar.
final _virtualAdapter = RegExp(
  r'virtual|vbox|vmware|vethernet|wsl|docker|hyper-v|tailscale|zerotier|vpn',
  caseSensitive: false,
);

/// Hub'ın sertifikaya yazılacak adresleri: 127.0.0.1 + LAN IPv4'leri.
///
/// Sıra: loopback, gerçek bağdaştırıcılar, sanal bağdaştırıcılar. Hepsi
/// sertifikaya girer; eşleşme QR'ı ilk loopback olmayanı birincil seçer.
Future<List<InternetAddress>> hubIpAddresses() async {
  final real = <InternetAddress>[];
  final virtual = <InternetAddress>[];
  try {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
    );
    for (final i in interfaces) {
      for (final a in i.addresses) {
        // Windows, VirtualBox bağdaştırıcısını "Ethernet 3" gibi adlandırır;
        // varsayılan host-only alt ağından (192.168.56.0/24) tanınır.
        final isVirtual = _virtualAdapter.hasMatch(i.name) ||
            a.address.startsWith('192.168.56.');
        (isVirtual ? virtual : real).add(a);
      }
    }
  } on SocketException {
    // Ağ arayüzü yoksa yalnızca loopback ile devam edilir.
  }
  final result = <InternetAddress>[InternetAddress.loopbackIPv4];
  for (final a in [...real, ...virtual]) {
    if (!result.any((r) => r.address == a.address)) result.add(a);
  }
  return result;
}
