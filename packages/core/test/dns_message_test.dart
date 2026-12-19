import 'dart:typed_data';

import 'package:lumen_core/lumen_core.dart';
import 'package:test/test.dart';

const lumenServiceType = '_lumen._tcp.local';

void main() {
  test('kayıtlar gidiş-dönüş: A, PTR, SRV, TXT', () {
    final m = DnsMessage(
      id: 9,
      isResponse: true,
      answers: [
        DnsRecord.ptr(lumenServiceType, 'Lumen x.$lumenServiceType'),
        DnsRecord.srv(
          'Lumen x.$lumenServiceType',
          const SrvData(target: 'x.local', port: 8443),
        ),
        DnsRecord.txt('Lumen x.$lumenServiceType', {'v': '1', 'okul': 'Işık'}),
        DnsRecord.a('x.local', Ipv4Address.parse('192.168.1.20')),
      ],
    );
    final d = DnsMessage.decode(m.encode());
    expect(d.id, 9);
    expect(d.isResponse, isTrue);
    expect(d.answers[0].data, 'Lumen x.$lumenServiceType');
    expect((d.answers[1].data as SrvData).port, 8443);
    expect(d.answers[2].data, {'v': '1', 'okul': 'Işık'});
    expect(d.answers[3].data, Ipv4Address.parse('192.168.1.20'));
    expect(Ipv4Address.parse('127.0.0.1').isLoopback, isTrue);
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

}
