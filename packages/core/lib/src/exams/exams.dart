import 'package:meta/meta.dart';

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

  /// Sınav listesi, en yeni önce. Başlık, tarih ve en yüksek puan sınavın
  /// en son yazılan sonucundan alınır.
  List<ExamSummary> exams() {
    final byExam = <String, List<Event>>{};
    for (final e in _winners.values) {
      byExam.putIfAbsent(e.data['examId'] as String, () => []).add(e);
    }
    final out = [
      for (final entry in byExam.entries)
        () {
          final latest = entry.value.reduce(
            (a, b) => a.compareOrder(b) >= 0 ? a : b,
          );
          return ExamSummary(
            examId: entry.key,
            title: latest.data['title'] as String?,
            date: latest.data['date'] as String,
            maxScore: (latest.data['maxScore'] as num?)?.toDouble() ?? 100,
            resultCount: entry.value.length,
          );
        }(),
    ]..sort((a, b) {
        final byDate = b.date.compareTo(a.date);
        return byDate != 0 ? byDate : a.examId.compareTo(b.examId);
      });
    return out;
  }

  /// Bir sınavın öğrenci notları (ham puan): öğrenci id → puan.
  Map<String, double> scoresOf(String examId) => {
        for (final e in _winners.values)
          if (e.data['examId'] == examId)
            e.studentId!: (e.data['score'] as num).toDouble(),
      };

  /// Öğrencinin sınav sonuçları (yüzde ile), en yeni önce.
  List<(ExamSummary exam, double percent)> resultsFor(String studentId) {
    final exams = {for (final x in this.exams()) x.examId: x};
    final out = [
      for (final e in _winners.values)
        if (e.studentId == studentId) (exams[e.data['examId']]!, percentOf(e)),
    ]..sort((a, b) => b.$1.date.compareTo(a.$1.date));
    return out;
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

/// Sınav listesindeki bir sınav.
@immutable
class ExamSummary {
  const ExamSummary({
    required this.examId,
    required this.title,
    required this.date,
    required this.maxScore,
    required this.resultCount,
  });

  final String examId;

  /// Sınavın adı (`exam_result.title`, isteğe bağlı; ADR-018).
  final String? title;

  /// `YYYY-MM-DD`.
  final String date;
  final double maxScore;

  /// Notu girilmiş öğrenci sayısı.
  final int resultCount;
}
