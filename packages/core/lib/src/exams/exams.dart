import '../events/event.dart';
import '../events/event_log.dart';
import '../util/dates.dart';

/// Olay günlüğünden sınav notu görünümü.
///
/// Aynı (öğrenci, sınav) için not düzeltilirse yoklamadaki gibi son olay kazanır.
class ExamView {
  ExamView._(this._winners);

  factory ExamView.fromLog(EventLog log) {
    final winners = <String, Event>{};
    for (final e in log.live(EventTypes.examResult)) {
      winners['${e.studentId}|${e.data['examId']}'] = e;
    }
    return ExamView._(winners);
  }

  final Map<String, Event> _winners;

  /// Öğrencinin sınav notları (yüzde), sınav tarihine göre kronolojik.
  /// [term] verilirse yalnızca dönem içi, [asOf] verilirse o güne kadarki sınavlar.
  List<double> scoresFor(String studentId, {Term? term, DateTime? asOf}) {
    final results = <Event>[
      for (final e in _winners.values)
        if (e.studentId == studentId &&
            _inWindow(parseDay(e.data['date'] as String), term, asOf))
          e,
    ];
    results.sort((a, b) {
      final byDate = (a.data['date'] as String).compareTo(
        b.data['date'] as String,
      );
      if (byDate != 0) return byDate;
      return (a.data['examId'] as String).compareTo(b.data['examId'] as String);
    });
    return [for (final e in results) percentOf(e)];
  }

  static bool _inWindow(DateTime day, Term? term, DateTime? asOf) {
    if (term != null && !term.contains(day)) return false;
    if (asOf != null && day.isAfter(asOf)) return false;
    return true;
  }

  /// Notu yüzdeye çevirir. `maxScore` verilmemişse not zaten yüzdedir.
  static double percentOf(Event e) {
    final score = (e.data['score'] as num).toDouble();
    final max = (e.data['maxScore'] as num?)?.toDouble() ?? 100;
    if (max <= 0) throw FormatException('maxScore pozitif olmalı: ${e.id}');
    return score / max * 100;
  }
}
