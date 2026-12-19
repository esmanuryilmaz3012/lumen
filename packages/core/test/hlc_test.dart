import 'package:lumen_core/lumen_core.dart';
import 'package:test/test.dart';

void main() {
  test('tick: saat ilerlerse sayaç sıfırlanır', () {
    const h = Hlc(100, 3, 'a');
    expect(h.tick(200), const Hlc(200, 0, 'a'));
  });

  test('tick: saat geri giderse sayaç artar, HLC yine büyür', () {
    const h = Hlc(500, 0, 'a');
    final next = h.tick(100);
    expect(next, const Hlc(500, 1, 'a'));
    expect(next > h, isTrue);
  });

  test('receive: uzak saat ileride ise onu yakalar', () {
    const local = Hlc(100, 0, 'a');
    const remote = Hlc(900, 4, 'b');
    final merged = local.receive(remote, 150);
    expect(merged, const Hlc(900, 5, 'a'));
    expect(merged > remote, isTrue);
  });

  test('receive: aynı milisaniyede sayaçların büyüğü + 1', () {
    const local = Hlc(100, 7, 'a');
    const remote = Hlc(100, 2, 'b');
    expect(local.receive(remote, 50), const Hlc(100, 8, 'a'));
  });

  test('receive: fiziksel saat en ileride ise sayaç 0', () {
    const local = Hlc(100, 7, 'a');
    const remote = Hlc(120, 2, 'b');
    expect(local.receive(remote, 500), const Hlc(500, 0, 'a'));
  });

  test('eşitlikte düğüm id karar verir', () {
    expect(const Hlc(1, 1, 'a') < const Hlc(1, 1, 'b'), isTrue);
  });

  test('metin kodlaması gidiş-dönüş ve sözlük sırası = zaman sırası', () {
    final values = [
      const Hlc(5, 0, 'x'),
      const Hlc(5, 12, 'a'),
      const Hlc(1734567890123, 0, 'cihaz-1'),
      const Hlc(40, 3, 'b'),
    ];
    for (final h in values) {
      expect(Hlc.parse(h.toString()), h);
    }
    final byString = [...values]
      ..sort((a, b) => a.toString().compareTo(b.toString()));
    final byHlc = [...values]..sort();
    expect(byString, byHlc);
  });

  test('düğüm id iki nokta içerebilir', () {
    const h = Hlc(1, 2, 'okul:sinif-5A');
    expect(Hlc.parse(h.toString()), h);
  });

  test(
      'EventWriter: başka cihazın olayını gördükten sonra daha büyük HLC üretir',
      () {
    final a = EventWriter(deviceId: 'a', now: () => 1000);
    final b = EventWriter(deviceId: 'b', now: () => 10); // saati geride
    final fromA = a.create(EventTypes.lessonNote, {'title': 'x'});
    b.observe([fromA]);
    final fromB = b.create(EventTypes.lessonNote, {'title': 'y'});
    expect(fromB.hlc > fromA.hlc, isTrue);
  });
}
