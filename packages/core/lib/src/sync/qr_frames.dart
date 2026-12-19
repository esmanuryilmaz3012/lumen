/// Animasyonlu QR aktarımı (§2.2, ADR-016).
///
/// Akış:
/// 1. Alıcı tek kullanımlık X25519 anahtarını ve sınıf günlüklerinin sürüm
///    özetini [ReceiverKeyCode] olarak QR'da gösterir.
/// 2. Gönderen bu QR'ı okur, paketi yalnızca eksik olaylarla kurar, alıcının
///    anahtarına şifreler ve baytları karelere böler.
/// 3. Kareler döngüyle gösterilir; alıcı hangi sırayla okursa okusun eksikler
///    tamamlanınca paket kurulur.
///
/// Kare: `LMN1:<paketId>:<sıra>/<toplam>:<crc32>:<base64 parça>`. Yanlış
/// okunan kare CRC'den, başka bir aktarımın karesi paket kimliğinden ayrılır.
library;

import 'dart:convert';
import 'dart:math';

import 'package:archive/archive.dart' show getCrc32;
import 'package:meta/meta.dart';

import 'transfer.dart';

const _framePrefix = 'LMN1';
const _keyPrefix = 'LMNK1:';

/// Bir karedeki ham bayt sayısı. Base64 ile ~550 karakter: orta hata
/// düzeltmeli bir QR'a (sürüm 17 civarı) sığar ve telefon kamerası rahat okur.
const qrFrameBytes = 400;

/// Bu kadar kareyi aşan aktarım için ekran dosya yolunu önerir (~30 sn).
const qrFrameSoftLimit = 150;

String _hex8(int v) => v.toRadixString(16).padLeft(8, '0');

/// Baytları QR karelerine böler.
List<String> encodeQrFrames(List<int> bytes, {Random? random}) {
  final rnd = random ?? Random.secure();
  final id = _hex8(rnd.nextInt(1 << 32));
  final total = max(1, (bytes.length + qrFrameBytes - 1) ~/ qrFrameBytes);
  return [
    for (var i = 0; i < total; i++)
      () {
        final part = bytes.sublist(
          i * qrFrameBytes,
          min(bytes.length, (i + 1) * qrFrameBytes),
        );
        return '$_framePrefix:$id:${i + 1}/$total:'
            '${_hex8(getCrc32(part))}:${base64.encode(part)}';
      }(),
  ];
}

/// Okunan kareleri toplar.
class QrFrameAssembler {
  String? _id;
  int _total = 0;
  final Map<int, List<int>> _parts = {};

  /// Okunan karenin kendisi tanınmadı ya da bozuktu.
  int rejected = 0;

  int get received => _parts.length;
  int get total => _total;
  bool get isComplete => _total > 0 && _parts.length == _total;
  double get progress => _total == 0 ? 0 : _parts.length / _total;

  /// Eksik kare sıraları (1'den).
  List<int> get missing => [
        for (var i = 1; i <= _total; i++)
          if (!_parts.containsKey(i)) i,
      ];

  /// Kareyi ekler; yeni ve geçerliyse `true`. İlk geçerli kare paket
  /// kimliğini belirler, başka paketin kareleri yok sayılır.
  bool add(String text) {
    final f = _parse(text);
    if (f == null) {
      rejected++;
      return false;
    }
    if (_id == null) {
      _id = f.id;
      _total = f.total;
    } else if (f.id != _id || f.total != _total) {
      return false;
    }
    if (_parts.containsKey(f.index)) return false;
    _parts[f.index] = f.bytes;
    return true;
  }

  List<int> get bytes {
    if (!isComplete) throw StateError('kareler eksik: $missing');
    return [for (var i = 1; i <= _total; i++) ..._parts[i]!];
  }

  static ({String id, int index, int total, List<int> bytes})? _parse(
    String text,
  ) {
    final p = text.split(':');
    if (p.length != 5 || p[0] != _framePrefix || p[1].length != 8) return null;
    final pos = p[2].split('/');
    if (pos.length != 2) return null;
    final index = int.tryParse(pos[0]);
    final total = int.tryParse(pos[1]);
    if (index == null ||
        total == null ||
        total < 1 ||
        total > 100000 ||
        index < 1 ||
        index > total) {
      return null;
    }
    final List<int> bytes;
    try {
      bytes = base64.decode(p[4]);
    } on FormatException {
      return null;
    }
    if (_hex8(getCrc32(bytes)) != p[3]) return null;
    return (id: p[1], index: index, total: total, bytes: bytes);
  }
}

/// Alıcının QR'ı: tek kullanımlık açık anahtar + sınıf başına sürüm özeti.
@immutable
class ReceiverKeyCode {
  const ReceiverKeyCode({required this.publicKey, required this.vectors});

  /// Base64 X25519 açık anahtarı.
  final String publicKey;

  /// Sınıf → sürüm özeti. Boşsa gönderen her şeyi yollar.
  final Map<String, VersionVector> vectors;

  /// QR'a yazılacak metin. Özet çok büyükse (çok cihazlı büyük okul) atılır;
  /// gönderen o zaman tam paket yollar.
  String encode({int maxLength = 1800}) {
    String enc(Map<String, VersionVector> v) =>
        _keyPrefix +
        base64Url.encode(utf8.encode(jsonEncode({
          'pub': publicKey,
          'vv': {
            for (final MapEntry(:key, :value) in v.entries)
              key: versionVectorToJson(value),
          },
        })));
    final full = enc(vectors);
    return full.length <= maxLength ? full : enc(const {});
  }

  static bool looksLike(String text) => text.startsWith(_keyPrefix);

  static ReceiverKeyCode parse(String text) {
    if (!looksLike(text)) throw const FormatException('alıcı QR\'ı değil');
    final j = jsonDecode(
      utf8.decode(base64Url.decode(text.substring(_keyPrefix.length))),
    ) as Map<String, Object?>;
    final vv = j['vv'] as Map<String, Object?>? ?? const {};
    return ReceiverKeyCode(
      publicKey: j['pub']! as String,
      vectors: {
        for (final MapEntry(:key, :value) in vv.entries)
          key: versionVectorFromJson(value! as Map<String, Object?>),
      },
    );
  }
}
