import '../events/event.dart';
import '../events/event_log.dart';
import '../util/dates.dart';

/// Veli görüşme sayacı. Görüşme kayıtları birleşir, hiçbiri kaybolmaz (§2.3);
/// bu yüzden son-yazan-kazanır yoktur, silinmemiş her kayıt sayılır.
int meetingCount(
  EventLog log,
  String studentId, {
  required Term term,
  DateTime? asOf,
}) {
  var count = 0;
  for (final e in log.live(EventTypes.meeting)) {
    if (e.studentId != studentId) continue;
    final day = parseDay(e.data['date'] as String);
    if (!term.contains(day)) continue;
    if (asOf != null && day.isAfter(asOf)) continue;
    count++;
  }
  return count;
}

/// Öğrencinin silinmemiş veli görüşmeleri, en yeni önce.
List<Event> meetingsOf(EventLog log, String studentId) => [
      for (final e in log.live(EventTypes.meeting))
        if (e.studentId == studentId) e,
    ]..sort((a, b) {
        final byDate =
            (b.data['date'] as String).compareTo(a.data['date'] as String);
        return byDate != 0 ? byDate : b.compareOrder(a);
      });
