/// mDNS için en küçük DNS mesajı kodlayıcı/çözücü (RFC 1035, RFC 6762).
///
/// Yalnızca hub'ın duyurduğu kayıt türleri desteklenir: A, PTR, TXT, SRV.
/// Ağdan gelen veri güvenilmez: çözücü sınırları denetler, sıkıştırma
/// işaretçisi döngülerine karşı atlama sayısını sınırlar ve hatada
/// [FormatException] fırlatır.
///
/// Hub yanıtlayıcısı ve cihazdaki hub arama aynı kodu kullanır. `dart:io`
/// kullanılmaz; web derlemesi de bu kütüphaneyi içerir.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:meta/meta.dart';

/// IPv4 adresi (A kaydı verisi).
@immutable
class Ipv4Address {
  Ipv4Address(List<int> bytes) : bytes = List.unmodifiable(bytes) {
    if (bytes.length != 4 || bytes.any((b) => b < 0 || b > 255)) {
      throw ArgumentError('IPv4 adresi 4 bayt olmalı');
    }
  }

  factory Ipv4Address.parse(String dotted) {
    final parts = dotted.split('.');
    if (parts.length != 4) throw FormatException('IPv4 değil', dotted);
    return Ipv4Address([for (final p in parts) int.parse(p)]);
  }

  final List<int> bytes;

  bool get isLoopback => bytes[0] == 127;

  @override
  bool operator ==(Object other) =>
      other is Ipv4Address && other.toString() == toString();

  @override
  int get hashCode => toString().hashCode;

  @override
  String toString() => bytes.join('.');
}

abstract final class DnsType {
  static const a = 1;
  static const ptr = 12;
  static const txt = 16;
  static const srv = 33;
  static const any = 255;
}

const _classIn = 1;

/// Sorudaki üst bit: yanıt tek noktaya (unicast) istensin (RFC 6762 §5.4).
const _unicastBit = 0x8000;

/// Kayıttaki üst bit: önbelleği temizle (RFC 6762 §10.2).
const _cacheFlushBit = 0x8000;

class DnsQuestion {
  const DnsQuestion(this.name, this.type, {this.unicast = false});

  final String name;
  final int type;
  final bool unicast;
}

class DnsRecord {
  const DnsRecord._(
    this.name,
    this.type,
    this.ttl,
    this.data, {
    this.cacheFlush = false,
  });

  DnsRecord.a(String name, Ipv4Address address, {int ttl = 120})
      : this._(name, DnsType.a, ttl, address, cacheFlush: true);

  DnsRecord.ptr(String name, String target, {int ttl = 4500})
      : this._(name, DnsType.ptr, ttl, target);

  DnsRecord.srv(String name, SrvData srv, {int ttl = 120})
      : this._(name, DnsType.srv, ttl, srv, cacheFlush: true);

  DnsRecord.txt(String name, Map<String, String> entries, {int ttl = 4500})
      : this._(name, DnsType.txt, ttl, entries, cacheFlush: true);

  final String name;
  final int type;
  final int ttl;
  final bool cacheFlush;

  /// Türe göre: [Ipv4Address], hedef ad (String), [SrvData] veya
  /// `Map<String, String>`. Bilinmeyen türde ham baytlar.
  final Object data;

  DnsRecord withTtl(int ttl) =>
      DnsRecord._(name, type, ttl, data, cacheFlush: cacheFlush);

  /// Eski tip (5353 dışı porttan) sorguya yanıt: önbellek temizleme biti
  /// konmaz ve TTL en fazla 10 sn olur (RFC 6762 §6.7).
  DnsRecord forLegacyUnicast() =>
      DnsRecord._(name, type, ttl > 10 ? 10 : ttl, data);

  @override
  String toString() => '$name type=$type ttl=$ttl $data';
}

@immutable
class SrvData {
  const SrvData({required this.target, required this.port});

  final String target;
  final int port;

  @override
  String toString() => '$target:$port';
}

class DnsMessage {
  const DnsMessage({
    this.id = 0,
    this.isResponse = false,
    this.questions = const [],
    this.answers = const [],
    this.additionals = const [],
  });

  final int id;
  final bool isResponse;
  final List<DnsQuestion> questions;
  final List<DnsRecord> answers;
  final List<DnsRecord> additionals;

  // ---------------------------------------------------------------- kodlama

  Uint8List encode() {
    final out = BytesBuilder();
    void u16(int v) => out.add([(v >> 8) & 0xff, v & 0xff]);
    void u32(int v) {
      u16((v >> 16) & 0xffff);
      u16(v & 0xffff);
    }

    void name(String n) => out.add(_encodeName(n));

    u16(id);
    // Yanıtta QR=1 ve AA=1 (yetkili yanıt).
    u16(isResponse ? 0x8400 : 0);
    u16(questions.length);
    u16(answers.length);
    u16(0);
    u16(additionals.length);
    for (final q in questions) {
      name(q.name);
      u16(q.type);
      u16(_classIn | (q.unicast ? _unicastBit : 0));
    }
    for (final r in [...answers, ...additionals]) {
      name(r.name);
      u16(r.type);
      u16(_classIn | (r.cacheFlush ? _cacheFlushBit : 0));
      u32(r.ttl);
      final rdata = _encodeData(r);
      u16(rdata.length);
      out.add(rdata);
    }
    return out.takeBytes();
  }

  static List<int> _encodeData(DnsRecord r) {
    switch (r.data) {
      case final Ipv4Address a:
        return a.bytes;
      case final String target:
        return _encodeName(target);
      case final SrvData s:
        return [
          0,
          0,
          0,
          0,
          (s.port >> 8) & 0xff,
          s.port & 0xff,
          ..._encodeName(s.target),
        ];
      case final Map<String, String> entries:
        final out = <int>[];
        for (final MapEntry(:key, :value) in entries.entries) {
          final b = utf8.encode('$key=$value');
          if (b.length > 255) throw ArgumentError('TXT girdisi çok uzun: $key');
          out
            ..add(b.length)
            ..addAll(b);
        }
        return out.isEmpty ? [0] : out;
      case final List<int> raw:
        return raw;
    }
    throw ArgumentError('desteklenmeyen kayıt verisi: ${r.data.runtimeType}');
  }

  static List<int> _encodeName(String name) {
    final out = <int>[];
    for (final label in name.split('.')) {
      if (label.isEmpty) continue;
      final b = utf8.encode(label);
      if (b.length > 63) throw ArgumentError('DNS etiketi çok uzun: $label');
      out
        ..add(b.length)
        ..addAll(b);
    }
    return out..add(0);
  }

  // ---------------------------------------------------------------- çözme

  static DnsMessage decode(Uint8List bytes) => _Reader(bytes).message();
}

class _Reader {
  _Reader(this.bytes);

  final Uint8List bytes;
  int pos = 0;

  void _need(int n) {
    if (pos + n > bytes.length) throw const FormatException('DNS mesajı kısa');
  }

  int u8() {
    _need(1);
    return bytes[pos++];
  }

  int u16() {
    _need(2);
    final v = (bytes[pos] << 8) | bytes[pos + 1];
    pos += 2;
    return v;
  }

  int u32() => (u16() << 16) | u16();

  String name() {
    final labels = <String>[];
    var p = pos;
    var jumped = false;
    var jumps = 0;
    var total = 0;
    while (true) {
      if (p >= bytes.length) throw const FormatException('DNS adı kısa');
      final len = bytes[p];
      if (len == 0) {
        p++;
        break;
      }
      if (len & 0xc0 == 0xc0) {
        if (p + 1 >= bytes.length) throw const FormatException('işaretçi kısa');
        if (++jumps > 16) throw const FormatException('işaretçi döngüsü');
        final target = ((len & 0x3f) << 8) | bytes[p + 1];
        if (!jumped) pos = p + 2;
        jumped = true;
        p = target;
        continue;
      }
      if (len & 0xc0 != 0) throw const FormatException('geçersiz etiket');
      if (p + 1 + len > bytes.length) {
        throw const FormatException('etiket kısa');
      }
      total += len + 1;
      if (total > 255) throw const FormatException('DNS adı çok uzun');
      labels.add(
          utf8.decode(bytes.sublist(p + 1, p + 1 + len), allowMalformed: true));
      p += 1 + len;
    }
    if (!jumped) pos = p;
    return labels.join('.');
  }

  DnsMessage message() {
    final id = u16();
    final flags = u16();
    final qd = u16();
    final an = u16();
    final ns = u16();
    final ar = u16();
    final questions = <DnsQuestion>[];
    for (var i = 0; i < qd; i++) {
      final n = name();
      final type = u16();
      final cls = u16();
      questions.add(
        DnsQuestion(n, type, unicast: cls & _unicastBit != 0),
      );
    }
    final records = <DnsRecord>[];
    for (var i = 0; i < an + ns + ar; i++) {
      records.add(record());
    }
    return DnsMessage(
      id: id,
      isResponse: flags & 0x8000 != 0,
      questions: questions,
      answers: records.take(an).toList(),
      additionals: records.skip(an + ns).toList(),
    );
  }

  DnsRecord record() {
    final n = name();
    final type = u16();
    final cls = u16();
    final ttl = u32();
    final len = u16();
    _need(len);
    final end = pos + len;
    final Object data;
    switch (type) {
      case DnsType.a when len == 4:
        data = Ipv4Address(bytes.sublist(pos, end));
      case DnsType.ptr:
        data = name();
      case DnsType.srv:
        pos += 4; // öncelik, ağırlık
        final port = u16();
        data = SrvData(target: name(), port: port);
      case DnsType.txt:
        final entries = <String, String>{};
        while (pos < end) {
          final l = u8();
          if (pos + l > end) throw const FormatException('TXT kısa');
          final s =
              utf8.decode(bytes.sublist(pos, pos + l), allowMalformed: true);
          pos += l;
          final eq = s.indexOf('=');
          if (s.isNotEmpty) {
            entries[eq < 0 ? s : s.substring(0, eq)] =
                eq < 0 ? '' : s.substring(eq + 1);
          }
        }
        data = entries;
      default:
        data = bytes.sublist(pos, end);
    }
    pos = end;
    return DnsRecord._(
      n,
      type,
      ttl,
      data,
      cacheFlush: cls & _cacheFlushBit != 0,
    );
  }
}
