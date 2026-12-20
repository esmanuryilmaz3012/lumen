/// Hub'ı yerel ağda `_lumen._tcp.local` olarak duyurur (DNS-SD, RFC 6763).
///
/// Güven modeli (ADR-016): mDNS yalnızca **adres** verir, kimlik vermez.
/// Ağdaki herkes aynı adla yanıt verebilir. Cihaz bulduğu adrese yalnızca
/// eşleşmede sabitlediği CA ile doğrulanan TLS üzerinden bağlanır; ilk
/// eşleşmede de kullanıcı parmak izini hub ekranıyla karşılaştırır.
///
/// Port 5353 açılamazsa (Windows'ta işletim sisteminin kendi mDNS hizmeti
/// tutuyor olabilir) uyarı verilir ve hub mDNS olmadan çalışır: eşleşme QR
/// ile yapılır (§2.2).
library;

import 'dart:async';
import 'dart:io';

import 'package:lumen_core/lumen_core.dart';
import 'package:meta/meta.dart';

import '../hub_runtime.dart' show HubInfo;

const lumenServiceType = '_lumen._tcp.local';
const _servicesMeta = '_services._dns-sd._udp.local';
final mdnsGroup = InternetAddress('224.0.0.251');
const mdnsPort = 5353;

/// Duyurulan hizmet. Yanıt üretimi saf fonksiyondur ([answer]); testler ağ
/// olmadan denetler.
class LumenService {
  LumenService({
    required this.hubId,
    required this.port,
    required this.addresses,
    required Map<String, String> txt,
  }) : txt = Map.unmodifiable(txt);

  /// TXT kaydı: sürüm, hub kimliği, CA parmak izinin ilk 16 hanesi (cihaz
  /// listede doğru hub'ı seçsin diye; doğrulama tam parmak iziyle yapılır)
  /// ve okul adı. Kişisel veri içermez.
  factory LumenService.forHub(
    HubInfo info, {
    required int port,
    required List<InternetAddress> addresses,
  }) {
    final school = info.schoolName.runes.length > 60
        ? String.fromCharCodes(info.schoolName.runes.take(60))
        : info.schoolName;
    return LumenService(
      hubId: info.hubId,
      port: port,
      addresses: addresses,
      txt: {
        'v': '1',
        'id': info.hubId,
        'fp': info.caFingerprint
            .replaceFirst('sha256:', '')
            .replaceAll(':', '')
            .toLowerCase()
            .substring(0, 16),
        'school': school,
      },
    );
  }

  final String hubId;
  final int port;
  final List<InternetAddress> addresses;
  final Map<String, String> txt;

  String get instance => 'Lumen $hubId.$lumenServiceType';

  /// Hub'ın kendi `.local` adı. Okulda birden çok hub olabileceği için
  /// hub kimliğinden türetilir; TLS sertifikası adla değil IP ile doğrulanır.
  String get host => '$hubId.local';

  List<DnsRecord> get _addressRecords => [
        for (final a in addresses)
          // Geri döngü adresi başka cihaz için anlamsızdır.
          if (a.type == InternetAddressType.IPv4 && !a.isLoopback)
            DnsRecord.a(host, Ipv4Address(a.rawAddress)),
      ];

  DnsRecord get _ptr => DnsRecord.ptr(lumenServiceType, instance);
  DnsRecord get _srv =>
      DnsRecord.srv(instance, SrvData(target: host, port: port));
  DnsRecord get _txt => DnsRecord.txt(instance, txt);

  /// Kendiliğinden yapılan duyuru (ve TTL 0 ile veda) için tüm kayıtlar.
  DnsMessage announcement({bool goodbye = false}) {
    final records = [_ptr, _srv, _txt, ..._addressRecords];
    return DnsMessage(
      isResponse: true,
      answers: [for (final r in records) goodbye ? r.withTtl(0) : r],
    );
  }

  /// Sorguya yanıt; bu hizmetle ilgili soru yoksa `null`.
  ///
  /// [legacyUnicast]: soru 5353 dışı bir porttan geldi (RFC 6762 §6.7):
  /// yanıt aynı id'yi ve soruları taşır, önbellek temizleme biti konmaz.
  DnsMessage? answer(DnsMessage query, {bool legacyUnicast = false}) {
    if (query.isResponse) return null;
    final answers = <DnsRecord>[];
    final extra = <DnsRecord>[];
    bool wants(DnsQuestion q, int type) =>
        q.type == type || q.type == DnsType.any;
    for (final q in query.questions) {
      final name = q.name.toLowerCase();
      if (name == lumenServiceType && wants(q, DnsType.ptr)) {
        answers.add(_ptr);
        extra.addAll([_srv, _txt, ..._addressRecords]);
      } else if (name == _servicesMeta && wants(q, DnsType.ptr)) {
        answers.add(DnsRecord.ptr(_servicesMeta, lumenServiceType));
      } else if (name == instance.toLowerCase()) {
        if (wants(q, DnsType.srv)) answers.add(_srv);
        if (wants(q, DnsType.txt)) answers.add(_txt);
        extra.addAll(_addressRecords);
      } else if (name == host.toLowerCase() && wants(q, DnsType.a)) {
        answers.addAll(_addressRecords);
      }
    }
    if (answers.isEmpty) return null;
    final seen = {for (final r in answers) '${r.name}|${r.type}|${r.data}'};
    final additionals = [
      for (final r in extra)
        if (seen.add('${r.name}|${r.type}|${r.data}')) r,
    ];
    if (!legacyUnicast) {
      return DnsMessage(
        isResponse: true,
        answers: answers,
        additionals: additionals,
      );
    }
    return DnsMessage(
      id: query.id,
      isResponse: true,
      questions: query.questions,
      answers: [for (final r in answers) r.forLegacyUnicast()],
      additionals: [for (final r in additionals) r.forLegacyUnicast()],
    );
  }
}

/// Çalışan yanıtlayıcı.
class MdnsResponder {
  MdnsResponder._(this.service, this._socket, this._port, this._warn);

  final LumenService service;
  final RawDatagramSocket _socket;
  final int _port;
  final void Function(String message)? _warn;
  bool _warnedNetwork = false;

  /// Dinlenen UDP portu (üretimde 5353).
  int get port => _port;
  StreamSubscription<RawSocketEvent>? _sub;
  Timer? _reannounce;

  /// Dinlemeye başlar. Port açılamazsa [warn] çağrılır ve `null` döner.
  /// [port] yalnızca testlerde değiştirilir.
  static Future<MdnsResponder?> start(
    LumenService service, {
    int port = mdnsPort,
    void Function(String message)? warn,
  }) async {
    final RawDatagramSocket socket;
    try {
      socket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        port,
        reuseAddress: true,
      );
    } on SocketException catch (e) {
      warn?.call(
        'Uyarı: mDNS (UDP $port) açılamadı, hub ağda kendiliğinden '
        'bulunamayacak. Cihazlar QR ile eşleşebilir. (${e.osError?.message ?? e.message})',
      );
      return null;
    }
    socket.multicastLoopback = true;
    var joined = false;
    for (final iface in await NetworkInterface.list(
      type: InternetAddressType.IPv4,
    )) {
      try {
        socket.joinMulticast(mdnsGroup, iface);
        joined = true;
      } on Object {
        // Bazı sanal arabirimler çok noktaya yayını desteklemez.
      }
    }
    if (!joined) {
      try {
        socket.joinMulticast(mdnsGroup);
        joined = true;
      } on Object {
        // aşağıda uyarılır
      }
    }
    if (!joined && port == mdnsPort) {
      warn?.call('Uyarı: mDNS grubuna katılınamadı; hub ağda '
          'kendiliğinden bulunamayabilir. Cihazlar QR ile eşleşebilir.');
    }
    return attach(service, socket, warn: warn);
  }

  /// Açılmış bir soketi dinlemeye başlar. Testler sahte soketle çağırır.
  @visibleForTesting
  static MdnsResponder attach(
    LumenService service,
    RawDatagramSocket socket, {
    void Function(String message)? warn,
  }) {
    final responder = MdnsResponder._(service, socket, socket.port, warn);
    // onError olmadan soket hatası (ör. Windows'ta Wi-Fi bir an koptuğunda
    // errno 1231) yakalanmamış istisna olur ve bütün hub'ı kapatır.
    responder._sub = socket.listen(
      responder._onEvent,
      onError: responder._onError,
      cancelOnError: false,
    );
    responder._announce();
    return responder;
  }

  /// Ağ hatası mDNS'i durdurmaz, hub'ı hiç durdurmaz: bir kez uyarılır,
  /// ağ geri gelince sorgulara yine yanıt verilir.
  void _onError(Object error) {
    if (_warnedNetwork) return;
    _warnedNetwork = true;
    _warn?.call('Uyarı: mDNS ağ hatası ($error). Hub çalışmaya devam ediyor; '
        'ağ geri gelince duyuru sürer. Cihazlar QR ile de eşleşebilir.');
  }

  void _onEvent(RawSocketEvent event) {
    if (event != RawSocketEvent.read) return;
    final Datagram? dg;
    try {
      dg = _socket.receive();
    } on SocketException catch (e) {
      _onError(e);
      return;
    }
    if (dg == null) return;
    final DnsMessage query;
    try {
      query = DnsMessage.decode(dg.data);
    } on FormatException {
      return; // bozuk paket: sessizce yok sayılır
    }
    final legacy = dg.port != mdnsPort;
    final res = service.answer(query, legacyUnicast: legacy);
    if (res == null) return;
    final unicast = legacy || query.questions.any((q) => q.unicast);
    _send(res, unicast ? dg.address : mdnsGroup, unicast ? dg.port : _port);
  }

  void _send(DnsMessage m, InternetAddress to, int port) {
    try {
      _socket.send(m.encode(), to, port);
    } on SocketException {
      // Ağ geçici olarak yok; bir sonraki sorguda yeniden denenir.
    }
  }

  /// RFC 6762 §8.3: başlangıçta en az iki duyuru, aralarında 1 sn.
  void _announce() {
    final data = service.announcement();
    _send(data, mdnsGroup, _port);
    _reannounce = Timer(const Duration(seconds: 1), () {
      _send(data, mdnsGroup, _port);
    });
  }

  /// Kapanırken TTL 0 ile veda eder; önbellekler kaydı hemen siler.
  Future<void> close() async {
    _reannounce?.cancel();
    _send(service.announcement(goodbye: true), mdnsGroup, _port);
    await _sub?.cancel();
    _socket.close();
  }
}
