/// Eşleşme QR'ı: hub'ın kendi ekranında (terminal) gösterilir.
///
/// QR, CA parmak izini taşıyan güvenli kanaldır. Bu yüzden düz HTTP sayfasında
/// değil hub ekranında çizilir: HTTP sayfasını ağdaki biri değiştirebilir,
/// okul bilgisayarının ekranını değiştiremez (ADR-009).
library;

import 'dart:convert';

import 'package:qr/qr.dart';

/// QR içeriği: kısa tutulur ki kod küçük ve kolay okunur olsun.
String pairingQrData(Map<String, Object?> payload) => jsonEncode(payload);

/// QR'ı Unicode yarım bloklarla çizer: her satır iki modül satırını gösterir.
///
/// Açık modüller dolu blokla çizilir; böylece koyu arka planlı terminalde
/// QR "açık zemin üstünde koyu kod" olarak görünür ve telefonlar okuyabilir.
/// Etrafında 2 modüllük sessiz bölge bırakılır.
String renderQr(String data) {
  final image = QrImage(
    QrCode(
      payload: QrPayload.fromString(data),
      errorCorrectLevel: QrErrorCorrectLevel.low,
    ),
  );
  const quiet = 2;
  final size = image.moduleCount + 2 * quiet;
  bool light(int row, int col) {
    final r = row - quiet;
    final c = col - quiet;
    if (r < 0 || c < 0 || r >= image.moduleCount || c >= image.moduleCount) {
      return true;
    }
    return !image.isDark(r, c);
  }

  final out = StringBuffer();
  for (var row = 0; row < size; row += 2) {
    for (var col = 0; col < size; col++) {
      final top = light(row, col);
      final bottom = row + 1 < size ? light(row + 1, col) : false;
      out.write(switch ((top, bottom)) {
        (true, true) => '█',
        (true, false) => '▀',
        (false, true) => '▄',
        (false, false) => ' ',
      });
    }
    out.writeln();
  }
  return out.toString();
}
