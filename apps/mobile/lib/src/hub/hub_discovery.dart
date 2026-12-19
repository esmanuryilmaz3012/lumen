/// Yerel ağda hub arama: `_lumen._tcp.local` (ADR-016).
///
/// Sorgu mDNS grubuna **5353 dışı** bir porttan gönderilir. RFC 6762 §6.7'ye
/// göre yanıtlayıcı bu "eski tip" sorguya doğrudan bu porta (tek noktaya)
/// yanıt verir. Böylece Android'de çok noktaya yayın kilidi ve yerel eklenti
/// gerekmez; yalnızca gönderim çok noktaya yayındır.
///
/// Güven: buradan gelen her şey ipucudur. Adres yalnızca eşleşmede
/// sabitlenen CA ile TLS kurulup `/hub-info` aynı hub'ı söylerse kullanılır;
/// ilk eşleşmede kullanıcı parmak izini hub ekranıyla karşılaştırır.
library;

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:lumen_core/lumen_core.dart';

const lumenServiceType = '_lumen._tcp.local';

class DiscoveredHub {
  const DiscoveredHub({
    required this.hubId,
    required this.schoolName,
    required this.fingerprintPrefix,
    required this.port,
    required this.addresses,
  });

  final String hubId;
  final String schoolName;

  /// CA parmak izinin ilk 16 onaltılık hanesi (yalnızca listede ayırt etmek
  /// için; doğrulama tam parmak iziyle yapılır).
  final String fingerprintPrefix;
  final int port;
  final List<String> addresses;

  Uri urlFor(String address) => Uri(scheme: 'https', host: address, port: port);

  @override
  String toString() => 'DiscoveredHub($hubId, $addresses:$port)';
}

typedef HubDiscovery = Future<List<DiscoveredHub>> Function();

/// [wait] süresince gelen yanıtları toplar. [target] ve [port] yalnızca
/// testlerde değişir (yerel yanıtlayıcıya doğrudan sorgu).
Future<List<DiscoveredHub>> discoverHubs({
  Duration wait = const Duration(seconds: 2),
  InternetAddress? target,
  int port = 5353,
}) async {
  final RawDatagramSocket socket;
  try {
    socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
  } on SocketException {
    return const [];
  }
  final records = <DnsRecord>[];
  final id = Random().nextInt(0xffff);
  final sub = socket.listen((event) {
    if (event != RawSocketEvent.read) return;
    final dg = socket.receive();
    if (dg == null) return;
    try {
      final m = DnsMessage.decode(dg.data);
      if (m.isResponse) records.addAll([...m.answers, ...m.additionals]);
    } on FormatException {
      // bozuk paket: yok sayılır
    }
  });
  final query = DnsMessage(
    id: id,
    questions: const [DnsQuestion(lumenServiceType, DnsType.ptr)],
  ).encode();
  final to = target ?? InternetAddress('224.0.0.251');
  void send() {
    try {
      socket.send(query, to, port);
    } on SocketException {
      // ağ yok
    }
  }

  // UDP kaybına karşı iki kez sorulur.
  send();
  final again = Timer(wait ~/ 3, send);
  await Future<void>.delayed(wait);
  again.cancel();
  await sub.cancel();
  socket.close();
  return hubsFromRecords(records);
}

/// Toplanan kayıtlardan hub listesi. Ayrı fonksiyon: ağsız test edilir.
List<DiscoveredHub> hubsFromRecords(List<DnsRecord> records) {
  final instances = {
    for (final r in records)
      if (r.type == DnsType.ptr &&
          r.name.toLowerCase() == lumenServiceType &&
          r.ttl > 0)
        r.data as String,
  };
  final hubs = <String, DiscoveredHub>{};
  for (final instance in instances) {
    final key = instance.toLowerCase();
    SrvData? srv;
    Map<String, String>? txt;
    for (final r in records) {
      if (r.name.toLowerCase() != key) continue;
      if (r.data is SrvData) srv = r.data as SrvData;
      if (r.type == DnsType.txt) txt = r.data as Map<String, String>;
    }
    final hubId = txt?['id'];
    if (srv == null || txt == null || hubId == null) continue;
    final host = srv.target.toLowerCase();
    final addresses = {
      for (final r in records)
        if (r.type == DnsType.a && r.name.toLowerCase() == host)
          if (r.data case final Ipv4Address a when !a.isLoopback) a.toString(),
    };
    if (addresses.isEmpty) continue;
    hubs[hubId] = DiscoveredHub(
      hubId: hubId,
      schoolName: txt['school'] ?? '',
      fingerprintPrefix: txt['fp'] ?? '',
      port: srv.port,
      addresses: addresses.toList(),
    );
  }
  return hubs.values.toList();
}
