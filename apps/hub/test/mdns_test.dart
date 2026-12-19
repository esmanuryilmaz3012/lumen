/// mDNS duyurusu: DNS mesajı kodlaması ve yanıt kuralları.
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:lumen_hub/src/net/dns_message.dart';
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
      (byType[DnsType.a]!.data as InternetAddress).address,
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

  test('sıkıştırılmış ad çözülür', () {
    // Soru 1: _lumen._tcp.local; soru 2: "x" + işaretçi (ofset 12).
    final b = BytesBuilder()
      ..add([0, 1, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0])
      ..add([6, ...'_lumen'.codeUnits, 4, ...'_tcp'.codeUnits])
      ..add([5, ...'local'.codeUnits, 0, 0, 12, 0, 1])
      ..add([1, 'x'.codeUnitAt(0), 0xc0, 12, 0, 16, 0x80, 1]);
    final m = DnsMessage.decode(b.takeBytes());
    expect(m.questions[0].name, lumenServiceType);
    expect(m.questions[1].name, 'x.$lumenServiceType');
    expect(m.questions[1].unicast, isTrue);
  });

  test('bozuk paketler FormatException verir', () {
    // İşaretçi kendini gösterir: döngü.
    final loop = Uint8List.fromList(
      [0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0xc0, 12, 0, 12, 0, 1],
    );
    expect(() => DnsMessage.decode(loop), throwsFormatException);
    expect(
      () => DnsMessage.decode(Uint8List.fromList([0, 1, 0])),
      throwsFormatException,
    );
    // Etiket uzunluğu paketi aşar.
    final long = Uint8List.fromList(
      [0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 40, 65, 65],
    );
    expect(() => DnsMessage.decode(long), throwsFormatException);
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
}
