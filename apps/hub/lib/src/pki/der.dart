/// Küçük bir DER (ASN.1 Distinguished Encoding Rules) kodlayıcı.
///
/// Yalnızca X.509 sertifikası ve SEC1 EC özel anahtarı üretmek için gereken
/// türleri içerir. Ayrıntılar: ITU-T X.690.
library;

import 'dart:convert';
import 'dart:typed_data';

/// Etiket + uzunluk + içerik.
Uint8List derTlv(int tag, List<int> content) {
  final out = BytesBuilder(copy: false)..addByte(tag);
  final len = content.length;
  if (len < 0x80) {
    out.addByte(len);
  } else {
    final lenBytes = <int>[];
    for (var v = len; v > 0; v >>= 8) {
      lenBytes.insert(0, v & 0xff);
    }
    out
      ..addByte(0x80 | lenBytes.length)
      ..add(lenBytes);
  }
  out.add(content);
  return out.toBytes();
}

Uint8List _concat(Iterable<List<int>> parts) {
  final b = BytesBuilder(copy: false);
  for (final p in parts) {
    b.add(p);
  }
  return b.toBytes();
}

Uint8List derSequence(Iterable<List<int>> items) =>
    derTlv(0x30, _concat(items));

Uint8List derSet(Iterable<List<int>> items) => derTlv(0x31, _concat(items));

Uint8List derBoolean(bool value) => derTlv(0x01, [value ? 0xff : 0x00]);

Uint8List derNull() => derTlv(0x05, const []);

/// Pozitif tam sayı (ikiye tümleyen, en kısa biçim).
Uint8List derInteger(BigInt value) {
  if (value.isNegative) {
    throw ArgumentError.value(value, 'value', 'negatif tam sayı desteklenmez');
  }
  final bytes = bigIntToBytes(value);
  // Yüksek bit 1 ise sayı negatif okunmasın diye başa 0x00 eklenir.
  final content =
      (bytes.isEmpty || bytes.first & 0x80 != 0) ? [0x00, ...bytes] : bytes;
  return derTlv(0x02, content);
}

Uint8List derSmallInteger(int value) => derInteger(BigInt.from(value));

/// Noktalı nesne tanımlayıcı, ör. "1.2.840.10045.2.1".
Uint8List derOid(String dotted) {
  final parts = dotted.split('.').map(int.parse).toList();
  final content = <int>[40 * parts[0] + parts[1]];
  for (final arc in parts.skip(2)) {
    final chunk = <int>[arc & 0x7f];
    for (var v = arc >> 7; v > 0; v >>= 7) {
      chunk.insert(0, 0x80 | (v & 0x7f));
    }
    content.addAll(chunk);
  }
  return derTlv(0x06, content);
}

/// Kullanılmayan bit sayısı 0 olan bit dizisi (anahtar ve imza için).
Uint8List derBitString(List<int> bytes) => derTlv(0x03, [0x00, ...bytes]);

/// Adlandırılmış bitler (ör. keyUsage). Sondaki sıfır bitler DER gereği atılır.
Uint8List derNamedBits(int firstByte) {
  if (firstByte == 0) return derTlv(0x03, const [0x00]);
  var unused = 0;
  while ((firstByte >> unused) & 1 == 0) {
    unused++;
  }
  return derTlv(0x03, [unused, firstByte]);
}

Uint8List derOctetString(List<int> bytes) => derTlv(0x04, bytes);

Uint8List derUtf8String(String s) => derTlv(0x0c, utf8.encode(s));

/// RFC 5280: 2050 öncesi UTCTime, sonrası GeneralizedTime.
Uint8List derTime(DateTime time) {
  final t = time.toUtc();
  String two(int v) => v.toString().padLeft(2, '0');
  final rest =
      '${two(t.month)}${two(t.day)}${two(t.hour)}${two(t.minute)}${two(t.second)}Z';
  if (t.year < 2050) {
    return derTlv(0x17, ascii.encode('${two(t.year % 100)}$rest'));
  }
  return derTlv(
      0x18, ascii.encode('${t.year.toString().padLeft(4, '0')}$rest'));
}

/// [n] numaralı bağlama özgü, yapılandırılmış (EXPLICIT) etiket.
Uint8List derExplicit(int n, List<int> content) => derTlv(0xa0 | n, content);

/// [n] numaralı bağlama özgü, ilkel (IMPLICIT) etiket.
Uint8List derImplicit(int n, List<int> content) => derTlv(0x80 | n, content);

/// İşaretsiz büyük-endian bayt dizisi.
Uint8List bigIntToBytes(BigInt value, {int? length}) {
  final bytes = <int>[];
  for (var v = value; v > BigInt.zero; v >>= 8) {
    bytes.insert(0, (v & BigInt.from(0xff)).toInt());
  }
  if (length != null) {
    if (bytes.length > length) {
      throw ArgumentError('Değer $length bayta sığmıyor');
    }
    while (bytes.length < length) {
      bytes.insert(0, 0);
    }
  }
  return Uint8List.fromList(bytes);
}

BigInt bytesToBigInt(List<int> bytes) {
  var v = BigInt.zero;
  for (final b in bytes) {
    v = (v << 8) | BigInt.from(b);
  }
  return v;
}

/// DER → PEM (64 karakterlik satırlar).
String toPem(String label, List<int> der) {
  final b64 = base64.encode(der);
  final lines = <String>[
    for (var i = 0; i < b64.length; i += 64)
      b64.substring(i, i + 64 > b64.length ? b64.length : i + 64),
  ];
  return '-----BEGIN $label-----\n${lines.join('\n')}\n-----END $label-----\n';
}

/// PEM → DER (ilk blok).
Uint8List fromPem(String pem) {
  final body = pem
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty && !l.startsWith('-----'))
      .join();
  return base64.decode(body);
}
