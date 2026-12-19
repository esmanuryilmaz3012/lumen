import 'package:meta/meta.dart';

/// GSM 03.38 temel karakter seti (7 bit).
const _gsmBasic =
    '@£\$¥èéùìòÇ\nØø\rÅåΔ_ΦΓΛΩΠΨΣΘΞÆæßÉ !"#¤%&\'()*+,-./0123456789:;<=>?'
    '¡ABCDEFGHIJKLMNOPQRSTUVWXYZÄÖÑÜ§¿abcdefghijklmnopqrstuvwxyzäöñüà';

/// GSM 03.38 uzantı tablosu: her biri iki birim (ESC + karakter) sayılır.
const _gsmExtension = '\f^{}\\[~]|€';

enum SmsEncoding { gsm7, ucs2 }

/// Bir SMS metninin kodlama ve parça bilgisi (§6).
@immutable
class SmsLength {
  const SmsLength({
    required this.encoding,
    required this.units,
    required this.segments,
    required this.singleSegmentLimit,
  });

  final SmsEncoding encoding;

  /// GSM-7'de septet, UCS-2'de UTF-16 birimi sayısı.
  final int units;
  final int segments;

  /// Tek parçalık sınır: GSM-7 için 160, UCS-2 için 70.
  final int singleSegmentLimit;

  /// Birden çok parça mı? Arayüz bu durumda uzunluk uyarısı gösterir.
  bool get needsWarning => segments > 1;
}

/// Metnin SMS uzunluğunu hesaplar.
///
/// Tek bir GSM-7 dışı karakter (ör. Türkçe "ı", "ş", "ğ" veya Arapça harf)
/// tüm mesajı UCS-2'ye çevirir ve sınır 160'tan 70'e düşer.
SmsLength measureSms(String text) {
  var septets = 0;
  var gsm = true;
  for (final rune in text.runes) {
    final ch = String.fromCharCode(rune);
    if (_gsmBasic.contains(ch)) {
      septets += 1;
    } else if (_gsmExtension.contains(ch)) {
      septets += 2;
    } else {
      gsm = false;
      break;
    }
  }

  if (gsm) {
    return SmsLength(
      encoding: SmsEncoding.gsm7,
      units: septets,
      segments: _segments(septets, single: 160, multi: 153),
      singleSegmentLimit: 160,
    );
  }
  final units = text.length; // UTF-16 kod birimi
  return SmsLength(
    encoding: SmsEncoding.ucs2,
    units: units,
    segments: _segments(units, single: 70, multi: 67),
    singleSegmentLimit: 70,
  );
}

int _segments(int units, {required int single, required int multi}) {
  if (units == 0) return 0;
  if (units <= single) return 1;
  return (units + multi - 1) ~/ multi;
}
