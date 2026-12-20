import '../member/ai_notes.dart';
import '../roster/roster.dart';
import 'event.dart';
import 'event_log.dart';

/// Öğrencinin risk hesabı için gerekli, öğrenciye ait olay türleri.
const _studentScopedTypes = {
  EventTypes.attendance,
  EventTypes.examResult,
  EventTypes.meeting,
  EventTypes.consent,
};

/// Kesitte serbest metin alanları çıkarılan türler ve tutulacak alanlar.
const _redactKeep = {
  EventTypes.meeting: {'studentId', 'date'},
};

/// KVKK kesiti (ADR-010): kişinin cihazına gidecek olaylar.
///
/// - Öğretmen: tam günlük.
/// - Öğrenci: yalnızca kendi olayları + sınıf geneli içerik.
/// - Veli: yalnızca bağlı öğrencilerinin olayları + sınıf geneli içerik.
/// - Görüşme kayıtlarının notu çıkarılır; SMS onayı ve roster olayları girmez.
/// - Onaylı YZ notu (ADR-020) öğrencinin velisine; hedef kitlesi izin
///   veriyorsa öğrencinin kendisine de gider.
///
/// Kesit **tek yönlüdür** (hub → cihaz). Öğrenci/veli cihazı eşitlemede yalnızca
/// kendi `deviceId`'siyle ürettiği olayları gönderir; kesitteki (sadeleştirilmiş)
/// olayları geri göndermez, aksi hâlde aynı id farklı içerikle çakışır.
EventLog projectForMember(EventLog log, Roster roster, String personId) {
  final me = roster.member(personId);
  if (me == null) {
    throw ArgumentError.value(personId, 'personId', 'roster\'da yok');
  }
  if (me.role == MemberRole.teacher) return EventLog(log.events);

  final allowedStudents =
      me.role == MemberRole.student ? {me.id} : me.linkedStudentIds.toSet();

  final included = <Event>[];
  for (final e in log.events) {
    if (e.type == EventTypes.delete) continue; // ikinci geçişte
    final visible = EventTypes.classWide.contains(e.type) ||
        (_studentScopedTypes.contains(e.type) &&
            allowedStudents.contains(e.studentId)) ||
        (e.type == EventTypes.aiNote &&
            allowedStudents.contains(e.studentId) &&
            AiNoteAudience.reaches(e.data['audience'], me.role));
    if (!visible) continue;
    final keep = _redactKeep[e.type];
    included.add(
      keep == null
          ? e
          : e.withData({
              for (final entry in e.data.entries)
                if (keep.contains(entry.key)) entry.key: entry.value,
            }),
    );
  }

  final includedIds = {for (final e in included) e.id};
  for (final e in log.events) {
    if (e.type == EventTypes.delete &&
        includedIds.contains(e.data['targetId'])) {
      included.add(e);
    }
  }
  return EventLog(included);
}
