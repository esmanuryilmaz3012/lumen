/// Öğretmenin onayladığı yapay zeka notları (ADR-020, issue #17).
///
/// Hub YZ çıktısını yalnızca üretir ve saklamaz (ADR-043). Öğretmen çıktıyı
/// düzenleyip onaylarsa metin bir `ai_note` olayı olarak günlüğe yazılır ve
/// KVKK kesitiyle (ADR-010) yalnızca ilgili öğrencinin velisine, hedef kitlesi
/// izin veriyorsa öğrencinin kendisine gider.
library;

import 'package:meta/meta.dart';

import '../ai/ai_models.dart';
import '../ai/ai_schema.dart';
import '../events/event.dart';
import '../events/event_log.dart';
import '../i18n/locales.dart';
import '../roster/roster.dart';

/// Notun kimlere gideceği. Değerler kalıcı biçimin parçasıdır.
abstract final class AiNoteAudience {
  /// Yalnızca bağlı veliler.
  static const guardian = 'guardian';

  /// Öğrencinin kendisi ve bağlı velileri.
  static const studentGuardian = 'student_guardian';

  static const values = {guardian, studentGuardian};

  /// [role] rolündeki üye, [audience] hedefli notu görür mü?
  /// Öğretmen her notu görür (tam günlük).
  static bool reaches(Object? audience, MemberRole role) => switch (role) {
        MemberRole.teacher => true,
        MemberRole.guardian => values.contains(audience),
        MemberRole.student => audience == studentGuardian,
      };
}

/// Onaylı not metninin en fazla uzunluğu.
const aiNoteMaxLength = 4000;

/// Öğrenciye veya veliye hiçbir zaman gitmeyen görevler: devamsızlık kontrol
/// listesi yalnızca öğretmene yönelik bir öneri listesidir (§4, ADR-005).
const teacherOnlyAiTasks = {AiTask.absenceChecklist};

/// Yalnızca veliye gidebilen görevler: veli bilgilendirme taslağı veliye
/// yazılmıştır.
const guardianOnlyAiTasks = {AiTask.guardianDraft};

/// `ai_note` olayının verisi.
Map<String, Object?> aiNoteData({
  required String studentId,
  required AiTask task,
  required AiSource source,
  required String locale,
  required String text,
  required String approvedBy,
  required String audience,
}) =>
    {
      'studentId': studentId,
      'task': task.name,
      'source': source.name,
      'locale': locale,
      'text': text.trim(),
      'approvedBy': approvedBy,
      'audience': audience,
    };

/// `ai_note` verisinin kuralları; uygunsa `null`, değilse nedeni.
///
/// `studentId`'nin roster'da öğrenci olduğu ayrıca (`studentEventTypes`)
/// denetlenir. Öğretmen metni onaydan önce düzenleyebildiği için yasak terim
/// taraması onaylanan son metne uygulanır (§4, §10).
String? aiNoteProblem(Roster roster, Map<String, Object?> data) {
  final task = AiTask.tryParse(data['task']);
  if (task == null) return 'bilinmeyen yapay zeka görevi';
  if (teacherOnlyAiTasks.contains(task)) {
    return 'bu görevin çıktısı öğrenciye veya veliye gönderilemez';
  }
  final source = data['source'];
  if (source is! String || !AiSource.values.any((s) => s.name == source)) {
    return 'bilinmeyen kaynak';
  }
  final locale = data['locale'];
  if (!supportedLocales.any((l) => l.code == locale)) {
    return 'desteklenmeyen dil';
  }
  final audience = data['audience'];
  if (!AiNoteAudience.values.contains(audience)) {
    return 'hedef kitle geçersiz';
  }
  if (guardianOnlyAiTasks.contains(task) &&
      audience != AiNoteAudience.guardian) {
    return 'veli taslağı yalnızca veliye gönderilebilir';
  }
  final approver = roster.member(data['approvedBy'] as String? ?? '');
  if (approver?.role != MemberRole.teacher) {
    return 'onaylayan öğretmen roster\'da yok';
  }
  final text = data['text'];
  if (text is! String || text.trim().isEmpty) return 'not metni gerekli';
  if (text.length > aiNoteMaxLength) {
    return 'not en fazla $aiNoteMaxLength karakter olabilir';
  }
  final term = forbiddenTermIn(text);
  if (term != null) return 'sağlık veya aile durumu ifadesi içeriyor: $term';
  return null;
}

/// Günlükteki onaylı bir not.
@immutable
class AiNote {
  const AiNote({
    required this.id,
    required this.studentId,
    required this.task,
    required this.source,
    required this.locale,
    required this.text,
    required this.approvedBy,
    required this.audience,
    required this.approvedAt,
  });

  /// Olaydan okur; bozuk veride `null` döner (kesit doğrulanmış olsa da).
  static AiNote? fromEvent(Event e) {
    final task = AiTask.tryParse(e.data['task']);
    final source =
        AiSource.values.where((s) => s.name == e.data['source']).firstOrNull;
    final text = e.data['text'];
    final sid = e.studentId;
    if (task == null || source == null || text is! String || sid == null) {
      return null;
    }
    return AiNote(
      id: e.id,
      studentId: sid,
      task: task,
      source: source,
      locale: e.data['locale'] as String? ?? defaultLocale.code,
      text: text,
      approvedBy: e.data['approvedBy'] as String? ?? '',
      audience: e.data['audience'] as String? ?? AiNoteAudience.guardian,
      approvedAt:
          DateTime.fromMillisecondsSinceEpoch(e.hlc.millis, isUtc: true),
    );
  }

  final String id;
  final String studentId;
  final AiTask task;
  final AiSource source;
  final String locale;
  final String text;
  final String approvedBy;
  final String audience;

  /// Onay anı (olayın HLC saati, UTC).
  final DateTime approvedAt;
}

/// [studentId] için onaylı notlar, en yeni önce; silinenler hariç.
List<AiNote> aiNotesFor(EventLog log, String studentId) {
  final events = [
    for (final e in log.live(EventTypes.aiNote))
      if (e.studentId == studentId) e,
  ]..sort((a, b) => b.compareOrder(a));
  return [
    for (final e in events)
      if (AiNote.fromEvent(e) case final note?) note,
  ];
}
