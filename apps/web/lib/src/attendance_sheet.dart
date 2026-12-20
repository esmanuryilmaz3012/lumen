/// Toplu yoklama tablosunun mantığı (arayüzden bağımsız, test edilebilir).
library;

import 'package:lumen_core/lumen_core.dart';

/// Bir günün yoklama durumları: öğrenci id → durum (kayıt yoksa `null`).
Map<String, AttendanceStatus?> attendanceOn(
  EventLog log,
  Iterable<String> studentIds,
  String day,
) {
  final view = AttendanceView.fromLog(log);
  return {for (final id in studentIds) id: view.statusOf(id, day)};
}

/// "Geçen haftadan kopyala": 7 gün önceki aynı günün kayıtları. O gün kaydı
/// olmayan öğrenci için mevcut seçim korunur.
Map<String, AttendanceStatus?> copyFromLastWeek(
  EventLog log,
  Map<String, AttendanceStatus?> current,
  String day,
) {
  final lastWeek = formatDay(parseDay(day).subtract(const Duration(days: 7)));
  final previous = attendanceOn(log, current.keys, lastWeek);
  return {for (final e in current.entries) e.key: previous[e.key] ?? e.value};
}

/// "Tümü geldi".
Map<String, AttendanceStatus?> allPresent(Iterable<String> studentIds) => {
  for (final id in studentIds) id: AttendanceStatus.present,
};

/// Kaydedilecek olaylar: yalnızca seçimi kayıtlı durumdan farklı olanlar.
/// Seçilmemiş (`null`) öğrenci için olay yazılmaz.
List<(String, Map<String, Object?>)> attendanceChanges(
  Map<String, AttendanceStatus?> saved,
  Map<String, AttendanceStatus?> edited,
  String day,
) => [
  for (final e in edited.entries)
    if (e.value != null && e.value != saved[e.key])
      (
        EventTypes.attendance,
        {'studentId': e.key, 'date': day, 'status': e.value!.name},
      ),
];
