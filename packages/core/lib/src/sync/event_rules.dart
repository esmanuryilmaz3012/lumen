/// İstemciden (öğretmen cihazı, web, QR veya dosya) gelen olayların kuralları.
///
/// Hub ve cihazdaki içe aktarma **aynı** kuralları kullanır (§2.2: üç eşitleme
/// yolu aynı çekirdek kodu kullanır). Böylece bir cihazın kabul ettiği olayı
/// hub reddedip veri tutarsızlığı oluşmaz.
library;

import '../content/content.dart';
import '../events/event.dart';
import '../member/ai_notes.dart';
import '../roster/roster.dart';
import '../util/dates.dart';

/// Hub'ın kendi ürettiği olaylar ([EventTypes.rosterChange]) dışında
/// istemcinin gönderebileceği türler.
const Set<String> clientEventTypes = {
  EventTypes.attendance,
  EventTypes.examResult,
  EventTypes.meeting,
  EventTypes.lessonNote,
  EventTypes.assignment,
  EventTypes.consent,
  EventTypes.smsApproval,
  EventTypes.aiNote,
  EventTypes.delete,
};

/// `studentId` taşıması ve bu öğrencinin roster'da olması gereken türler.
const Set<String> studentEventTypes = {
  EventTypes.attendance,
  EventTypes.examResult,
  EventTypes.meeting,
  EventTypes.consent,
  EventTypes.smsApproval,
  EventTypes.aiNote,
};

/// Bir olay kurala uymuyor.
class EventRuleError implements Exception {
  EventRuleError(this.index, this.eventId, this.reason);

  /// Gönderilen listedeki sıra (0'dan).
  final int index;
  final String eventId;
  final String reason;

  @override
  String toString() => '$index. olay ($eventId): $reason';
}

/// Tek bir olayı denetler; uygunsa `null`, değilse nedenini döner.
///
/// [exists]: silme olayının hedefinin bilinip bilinmediği (yerel günlükte veya
/// aynı gönderimde).
String? clientEventProblem(
  Roster roster,
  Event e, {
  required bool Function(String id) exists,
}) {
  if (!clientEventTypes.contains(e.type)) {
    return 'izin verilmeyen tür "${e.type}"';
  }
  if (studentEventTypes.contains(e.type)) {
    final sid = e.data['studentId'];
    if (sid is! String || roster.member(sid)?.role != MemberRole.student) {
      return 'öğrenci roster\'da yok';
    }
  }
  switch (e.type) {
    case EventTypes.attendance:
      if (!_isDay(e.data['date'])) return 'tarih YYYY-AA-GG olmalı';
      final status = e.data['status'];
      if (status != 'present' && status != 'absent') {
        return 'durum "present" veya "absent" olmalı';
      }
    case EventTypes.examResult:
      if (!_isDay(e.data['date'])) return 'tarih YYYY-AA-GG olmalı';
      final score = e.data['score'];
      final max = e.data['maxScore'] ?? 100;
      if (e.data['examId'] is! String ||
          score is! num ||
          max is! num ||
          max <= 0 ||
          score < 0 ||
          score > max) {
        return 'geçersiz sınav notu';
      }
    case EventTypes.meeting:
      if (!_isDay(e.data['date'])) return 'tarih YYYY-AA-GG olmalı';
    case EventTypes.lessonNote:
      if (e.data['classId'] != roster.classId) return 'sınıf uyuşmuyor';
      if (!_text(e.data['title'])) return 'başlık gerekli';
      if (e.data['body'] is! String) return 'ders notu metni gerekli';
      final url = e.data['youtubeUrl'];
      if (url != null && (url is! String || !isYoutubeUrl(url))) {
        return 'yalnızca YouTube linki kabul edilir';
      }
    case EventTypes.assignment:
      if (e.data['classId'] != roster.classId) return 'sınıf uyuşmuyor';
      if (!_text(e.data['title'])) return 'başlık gerekli';
      if (!_isDay(e.data['dueDate'])) return 'teslim tarihi YYYY-AA-GG olmalı';
    case EventTypes.consent:
      final guardian = roster.member(e.data['guardianId'] as String? ?? '');
      if (guardian?.role != MemberRole.guardian ||
          !guardian!.linkedStudentIds.contains(e.data['studentId'])) {
        return 'veli bu öğrenciye bağlı değil';
      }
      if (e.data['granted'] is! bool) return 'rıza evet/hayır olmalı';
    case EventTypes.aiNote:
      return aiNoteProblem(roster, e.data);
    case EventTypes.delete:
      final target = e.data['targetId'];
      if (target is! String || !exists(target)) {
        return 'silinecek olay bulunamadı';
      }
  }
  return null;
}

/// Olayların hepsini denetler; biri bile uymazsa [EventRuleError] fırlatır.
/// Silme olayı aynı gönderimdeki bir olayı da hedefleyebilir.
void validateClientEvents(
  Roster roster,
  List<Event> events, {
  required bool Function(String id) exists,
}) {
  final batchIds = {for (final e in events) e.id};
  bool known(String id) => exists(id) || batchIds.contains(id);
  for (var i = 0; i < events.length; i++) {
    final problem = clientEventProblem(roster, events[i], exists: known);
    if (problem != null) throw EventRuleError(i, events[i].id, problem);
  }
}

bool _text(Object? s) => s is String && s.trim().isNotEmpty;

bool _isDay(Object? d) {
  if (d is! String) return false;
  try {
    return formatDay(parseDay(d)) == d;
  } on FormatException {
    return false;
  }
}
