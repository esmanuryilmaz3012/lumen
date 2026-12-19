import 'dart:math' as math;

import 'package:meta/meta.dart';

/// Hibrit Mantıksal Saat (Hybrid Logical Clock), ADR-003.
///
/// (fiziksel milisaniye, mantıksal sayaç, düğüm id). Fiziksel saate yakın
/// kalır ama saat geri gitse ya da cihazlar arasında kaysa bile nedenselliği
/// korur: bir olayı gören cihazın sonraki olayı her zaman daha büyük HLC alır.
@immutable
class Hlc implements Comparable<Hlc> {
  const Hlc(this.millis, this.counter, this.nodeId)
      : assert(millis >= 0),
        assert(counter >= 0);

  /// Düğüm için sıfır saati.
  const Hlc.zero(String nodeId) : this(0, 0, nodeId);

  /// [toString] çıktısını geri okur.
  factory Hlc.parse(String encoded) {
    final first = encoded.indexOf(':');
    final second = encoded.indexOf(':', first + 1);
    if (first < 0 || second < 0) {
      throw FormatException('Geçersiz HLC', encoded);
    }
    return Hlc(
      int.parse(encoded.substring(0, first)),
      int.parse(encoded.substring(first + 1, second)),
      encoded.substring(second + 1),
    );
  }

  final int millis;
  final int counter;
  final String nodeId;

  /// Yerel bir olay için saati ilerletir.
  Hlc tick(int nowMillis) {
    if (nowMillis > millis) return Hlc(nowMillis, 0, nodeId);
    return Hlc(millis, counter + 1, nodeId);
  }

  /// Uzak bir HLC görüldüğünde yerel saati günceller.
  Hlc receive(Hlc remote, int nowMillis) {
    final m = math.max(nowMillis, math.max(millis, remote.millis));
    final int c;
    if (m == millis && m == remote.millis) {
      c = math.max(counter, remote.counter) + 1;
    } else if (m == millis) {
      c = counter + 1;
    } else if (m == remote.millis) {
      c = remote.counter + 1;
    } else {
      c = 0;
    }
    return Hlc(m, c, nodeId);
  }

  @override
  int compareTo(Hlc other) {
    final byMillis = millis.compareTo(other.millis);
    if (byMillis != 0) return byMillis;
    final byCounter = counter.compareTo(other.counter);
    if (byCounter != 0) return byCounter;
    return nodeId.compareTo(other.nodeId);
  }

  bool operator <(Hlc other) => compareTo(other) < 0;
  bool operator >(Hlc other) => compareTo(other) > 0;

  /// Sözlük sırası zaman sırasıyla aynı olan kodlama.
  @override
  String toString() => '${millis.toString().padLeft(15, '0')}:'
      '${counter.toString().padLeft(5, '0')}:$nodeId';

  @override
  bool operator ==(Object other) =>
      other is Hlc &&
      other.millis == millis &&
      other.counter == counter &&
      other.nodeId == nodeId;

  @override
  int get hashCode => Object.hash(millis, counter, nodeId);
}
