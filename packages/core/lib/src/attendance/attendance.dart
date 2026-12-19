import 'package:meta/meta.dart';

import '../events/event.dart';
import '../events/event_log.dart';
import '../risk/risk_config.dart';
import '../util/dates.dart';

enum AttendanceStatus {
  present,
  absent;

  static AttendanceStatus parse(String value) => switch (value) {
        'present' => AttendanceStatus.present,
        'absent' => AttendanceStatus.absent,
        _ => throw FormatException('Bilinmeyen yoklama durumu', value),
      };
}

/// Bir öğrencinin dönem devamsızlık özeti.
@immutable
class AttendanceSummary {
  const AttendanceSummary({
    required this.absenceDays,
    required this.allowanceDays,
    required this.last2Weeks,
    required this.prev2Weeks,
  });

  final int absenceDays;
  final int allowanceDays;

  /// Son 14 gün (bugün dahil) devamsızlığı.
  final int last2Weeks;

  /// Ondan önceki 14 gün devamsızlığı.
  final int prev2Weeks;

  /// Kalan devamsızlık hakkı; negatif olmaz.
  int get remainingAllowance =>
      (allowanceDays - absenceDays).clamp(0, allowanceDays);
}

/// Olay günlüğünden yoklama görünümü.
///
/// Aynı (öğrenci, tarih) için birden çok olay varsa toplam sırada en sonuncusu
/// kazanır: büyük HLC, eşitlikte büyük cihaz id (§2.3). Kaybeden olaylar
/// günlükte kalır; yalnızca görünümde gölgelenir.
class AttendanceView {
  AttendanceView._(this._winners);

  factory AttendanceView.fromLog(EventLog log) {
    final winners = <String, Event>{};
    // liveEvents toplam sıradadır; sonra gelen öncekinin üzerine yazar.
    for (final e in log.live(EventTypes.attendance)) {
      winners[_key(e.studentId!, e.data['date'] as String)] = e;
    }
    return AttendanceView._(winners);
  }

  final Map<String, Event> _winners;

  static String _key(String studentId, String day) => '$studentId|$day';

  /// Kazanan olay; kayıt yoksa `null`.
  Event? winningEvent(String studentId, String day) =>
      _winners[_key(studentId, day)];

  AttendanceStatus? statusOf(String studentId, String day) {
    final e = winningEvent(studentId, day);
    return e == null
        ? null
        : AttendanceStatus.parse(e.data['status'] as String);
  }

  /// Bir günün tüm kayıtları: öğrenci id → durum. Kaydı olmayan öğrenci yoktur.
  Map<String, AttendanceStatus> dayStatuses(String day) => {
        for (final e in _winners.values)
          if (e.data['date'] == day)
            e.studentId!: AttendanceStatus.parse(e.data['status'] as String),
      };

  /// "Geçen haftadan kopyala" (ADR-018): [day]'den 7 gün önceki kayıtlar.
  Map<String, AttendanceStatus> sameDayLastWeek(String day) => dayStatuses(
        formatDay(parseDay(day).subtract(const Duration(days: 7))),
      );

  /// Öğrencinin kayıtları, en yeni gün önce.
  List<(String day, AttendanceStatus status)> recordsOf(String studentId) {
    final out = [
      for (final e in _winners.values)
        if (e.studentId == studentId)
          (
            e.data['date'] as String,
            AttendanceStatus.parse(e.data['status'] as String),
          ),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    return out;
  }

  /// [from]–[to] arasında (dahil) devamsız gün sayısı.
  int absentDays(String studentId, DateTime from, DateTime to) {
    var count = 0;
    for (final e in _winners.values) {
      if (e.studentId != studentId) continue;
      if (e.data['status'] != 'absent') continue;
      if (dayInRange(parseDay(e.data['date'] as String), from, to)) count++;
    }
    return count;
  }

  /// Dönem özeti. Yalnızca dönem içinde ve [asOf] gününe kadarki kayıtlar sayılır.
  AttendanceSummary summary(
    String studentId, {
    required Term term,
    required DateTime asOf,
    RiskConfig config = const RiskConfig(),
  }) {
    final end = asOf.isAfter(term.end) ? term.end : asOf;
    DateTime clampStart(DateTime d) => d.isBefore(term.start) ? term.start : d;

    final last2From = clampStart(end.subtract(const Duration(days: 13)));
    final prev2To = end.subtract(const Duration(days: 14));
    final prev2From = clampStart(end.subtract(const Duration(days: 27)));

    return AttendanceSummary(
      absenceDays: absentDays(studentId, term.start, end),
      allowanceDays: config.absenceAllowanceDays,
      last2Weeks: absentDays(studentId, last2From, end),
      prev2Weeks: prev2To.isBefore(term.start)
          ? 0
          : absentDays(studentId, prev2From, prev2To),
    );
  }
}
