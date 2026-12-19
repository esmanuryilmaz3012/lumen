/// Takvim günü yardımcıları. Yoklama ve dönem hesapları saat diliminden
/// bağımsız olsun diye tüm tarihler `YYYY-MM-DD` ve UTC gece yarısıdır.
library;

/// `YYYY-MM-DD` biçimindeki bir günü UTC gece yarısına çevirir.
DateTime parseDay(String day) {
  final parts = day.split('-');
  if (parts.length != 3) {
    throw FormatException('Gün YYYY-MM-DD biçiminde olmalı', day);
  }
  return DateTime.utc(
    int.parse(parts[0]),
    int.parse(parts[1]),
    int.parse(parts[2]),
  );
}

/// Bir tarihi `YYYY-MM-DD` olarak yazar.
String formatDay(DateTime date) {
  final d = DateTime.utc(date.year, date.month, date.day);
  final m = d.month.toString().padLeft(2, '0');
  final dd = d.day.toString().padLeft(2, '0');
  return '${d.year.toString().padLeft(4, '0')}-$m-$dd';
}

/// Dönem: başlangıç ve bitiş günleri dahil.
class Term {
  Term({required this.start, required this.end}) {
    if (end.isBefore(start)) {
      throw ArgumentError('Dönem bitişi başlangıçtan önce olamaz');
    }
  }

  factory Term.fromDays(String start, String end) =>
      Term(start: parseDay(start), end: parseDay(end));

  final DateTime start;
  final DateTime end;

  bool contains(DateTime day) => !day.isBefore(start) && !day.isAfter(end);
}

/// [from] ile [to] arasındaki (ikisi dahil) günde mi?
bool dayInRange(DateTime day, DateTime from, DateTime to) =>
    !day.isBefore(from) && !day.isAfter(to);

/// [day] gününün içinde bulunduğu dönem (ADR-018).
///
/// Hub'da dönem ayarı yokken en güvenli varsayım MEB takvimidir:
/// 1. dönem 1 Eylül – 31 Ocak, 2. dönem 1 Şubat – 30 Haziran. Yaz tatili
/// (Temmuz–Ağustos) bir önceki döneme sayılır; böylece tatilde açılan ekran
/// biten dönemin sonucunu gösterir.
Term termFor(DateTime day) {
  final y = day.year;
  final m = day.month;
  if (m >= 9) {
    return Term(start: DateTime.utc(y, 9, 1), end: DateTime.utc(y + 1, 1, 31));
  }
  if (m == 1) {
    return Term(start: DateTime.utc(y - 1, 9, 1), end: DateTime.utc(y, 1, 31));
  }
  return Term(start: DateTime.utc(y, 2, 1), end: DateTime.utc(y, 6, 30));
}

/// Bugünün UTC gece yarısı (yerel takvim günü).
DateTime dayOf(DateTime t) => DateTime.utc(t.year, t.month, t.day);
