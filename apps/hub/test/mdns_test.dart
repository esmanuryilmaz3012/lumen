/// mDNS duyurusu: DNS mesajı kodlaması ve yanıt kuralları.
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_hub/src/net/mdns_responder.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  final service = LumenService(
    hubId: 'hub-0a1b2c3d4e5f',
    port: 8443,
    addresses: [InternetAddress('192.168.1.20'), InternetAddress('127.0.0.1')],
    txt: {'v': '1', 'id': 'hub-0a1b2c3d4e5f', 'school': 'Deneme Okulu'},
  );

  DnsMessage roundTrip(DnsMessage m) => DnsMessage.decode(m.encode());

  test('kodlama gidiş-dönüş: PTR, SRV, TXT, A', () {
    final m = roundTrip(service.announcement());
    expect(m.isResponse, isTrue);
    final byType = {for (final r in m.answers) r.type: r};
    expect(byType[DnsType.ptr]!.data, service.instance);
    expect((byType[DnsType.srv]!.data as SrvData).port, 8443);
    expect((byType[DnsType.srv]!.data as SrvData).target, service.host);
    expect(
      (byType[DnsType.txt]!.data as Map<String, String>)['school'],
      'Deneme Okulu',
    );
    expect(
      (byType[DnsType.a]!.data as Ipv4Address).toString(),
      '192.168.1.20',
    );
    expect(byType[DnsType.a]!.cacheFlush, isTrue);
    expect(
      m.answers.where((r) => r.type == DnsType.a),
      hasLength(1),
      reason: 'geri döngü adresi duyurulmaz',
    );
  });

  test('hizmet sorgusuna PTR yanıtı; SRV, TXT ve A ek bölümde', () {
    final res = service.answer(
      const DnsMessage(questions: [DnsQuestion(lumenServiceType, DnsType.ptr)]),
    )!;
    expect(res.answers.single.type, DnsType.ptr);
    expect(
      {for (final r in res.additionals) r.type},
      {DnsType.srv, DnsType.txt, DnsType.a},
    );
  });

  test('ilgisiz sorgu ve yanıt mesajları yanıtsız kalır', () {
    expect(
      service.answer(
        const DnsMessage(questions: [DnsQuestion('_http._tcp.local', 12)]),
      ),
      isNull,
    );
    expect(service.answer(service.announcement()), isNull);
  });

  test('ad büyük/küçük harf duyarsız; ANY sorgusu SRV ve TXT döner', () {
    final res = service.answer(
      DnsMessage(
        questions: [DnsQuestion(service.instance.toUpperCase(), DnsType.any)],
      ),
    )!;
    expect({for (final r in res.answers) r.type}, {DnsType.srv, DnsType.txt});
  });

  test('eski tip tek noktaya sorgu: aynı id, soru yankısı, temizleme biti yok',
      () {
    final res = roundTrip(
      service.answer(
        const DnsMessage(
          id: 4242,
          questions: [DnsQuestion(lumenServiceType, DnsType.ptr)],
        ),
        legacyUnicast: true,
      )!,
    );
    expect(res.id, 4242);
    expect(res.questions.single.name, lumenServiceType);
    expect(
      [...res.answers, ...res.additionals].every((r) => !r.cacheFlush),
      isTrue,
    );
    expect(res.additionals.every((r) => r.ttl <= 10), isTrue);
  });

  test('veda duyurusunda tüm TTL değerleri 0', () {
    final m = service.announcement(goodbye: true);
    expect(m.answers.every((r) => r.ttl == 0), isTrue);
  });

  test('gerçek UDP: sorguya tek noktaya yanıt verir', () async {
    final responder = (await MdnsResponder.start(service, port: 0))!;
    final client =
        await RawDatagramSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() async {
      client.close();
      await responder.close();
    });
    final got = Completer<DnsMessage>();
    client.listen((e) {
      if (e != RawSocketEvent.read) return;
      final dg = client.receive();
      if (dg != null && !got.isCompleted) {
        got.complete(DnsMessage.decode(dg.data));
      }
    });
    client.send(
      const DnsMessage(
        id: 7,
        questions: [DnsQuestion(lumenServiceType, DnsType.ptr)],
      ).encode(),
      InternetAddress.loopbackIPv4,
      responder.port,
    );
    final res = await got.future.timeout(const Duration(seconds: 5));
    expect(res.id, 7);
    expect(res.answers.single.data, service.instance);
  });

  test('hub bilgisinden TXT: kısa parmak izi, kişisel veri yok', () async {
    final hub = await TestHub.create();
    addTearDown(hub.dispose);
    final s = LumenService.forHub(
      hub.runtime.info,
      port: 8443,
      addresses: [InternetAddress('10.0.0.5')],
    );
    final fp = hub.runtime.info.caFingerprint
        .replaceFirst('sha256:', '')
        .replaceAll(':', '')
        .toLowerCase();
    expect(s.txt['fp'], fp.substring(0, 16));
    expect(s.txt.keys, unorderedEquals(['v', 'id', 'fp', 'school']));
    expect(s.host, '${hub.runtime.info.hubId}.local');
  });

  test('ağ hatası hub' 'ı çökertmez: uyarı bir kez, sonra sorgu yanıtlanır',
      () async {
    final socket = _FakeSocket();
    final warnings = <String>[];
    final responder = MdnsResponder.attach(
      service,
      socket,
      warn: warnings.add,
    );
    // Windows'ta Wi-Fi bir an kopunca soket hata olayı verir (errno 1231).
    socket.events.addError(const SocketException(
      'ağa ulaşılamıyor',
      osError: OSError('network unreachable', 1231),
    ));
    // Okuma da aynı hatayla patlayabilir.
    socket.failNextReceive = true;
    socket.events.add(RawSocketEvent.read);
    socket.events.addError(const SocketException('yine'));
    await pumpEventQueue();
    expect(warnings, hasLength(1));
    expect(warnings.single, contains('Hub çalışmaya devam ediyor'));

    // Ağ geri geldi: sorgu gelir, yanıt gider.
    socket.sent.clear();
    socket.next = Datagram(
      const DnsMessage(
        questions: [DnsQuestion(lumenServiceType, DnsType.ptr)],
      ).encode(),
      InternetAddress('192.168.1.30'),
      mdnsPort,
    );
    socket.events.add(RawSocketEvent.read);
    await pumpEventQueue();
    expect(socket.sent, hasLength(1));
    expect(
        DnsMessage.decode(socket.sent.single).answers.single.type, DnsType.ptr);
    await responder.close();
  });
}

/// Ağ olmadan soket: olaylar elle verilir, gönderilenler kaydedilir.
class _FakeSocket extends Stream<RawSocketEvent> implements RawDatagramSocket {
  final events = StreamController<RawSocketEvent>();
  final sent = <Uint8List>[];
  Datagram? next;
  bool failNextReceive = false;

  @override
  StreamSubscription<RawSocketEvent> listen(
    void Function(RawSocketEvent event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) =>
      events.stream.listen(
        onData,
        onError: onError,
        onDone: onDone,
        cancelOnError: cancelOnError,
      );

  @override
  Datagram? receive() {
    if (failNextReceive) {
      failNextReceive = false;
      throw const SocketException('okuma başarısız');
    }
    final d = next;
    next = null;
    return d;
  }

  @override
  int send(List<int> buffer, InternetAddress address, int port) {
    sent.add(Uint8List.fromList(buffer));
    return buffer.length;
  }

  @override
  int get port => mdnsPort;

  @override
  void close() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
