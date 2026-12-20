import 'package:meta/meta.dart';

import '../util/canonical_json.dart';
import 'hlc.dart';

/// Olay türleri (§2.3). Değerler kalıcı biçimin parçasıdır; değiştirilmez.
abstract final class EventTypes {
  /// data: studentId, date (YYYY-MM-DD), status ('present' | 'absent')
  static const attendance = 'attendance';

  /// data: studentId, examId, date, score (0–maxScore), [maxScore], [title]
  /// (sınav adı, ADR-018)
  static const examResult = 'exam_result';

  /// data: studentId, guardianId?, date, [note] — veli görüşmesi
  static const meeting = 'meeting';

  /// data: classId, title, body, [youtubeUrl] — ders notu (sınıf geneli)
  static const lessonNote = 'lesson_note';

  /// data: classId, title, dueDate — ödev (sınıf geneli)
  static const assignment = 'assignment';

  /// data: studentId, guardianId, granted (bool) — veli rızası (KVKK)
  static const consent = 'consent';

  /// data: smsId, studentId, approvedBy — öğretmen SMS onayı
  static const smsApproval = 'sms_approval';

  /// data: studentId, task, source, locale, text, approvedBy, audience —
  /// öğretmenin düzenleyip onayladığı yapay zeka çıktısı (ADR-020). Devamsızlık
  /// kontrol listesi bu türle taşınamaz; yalnızca öğretmende kalır.
  static const aiNote = 'ai_note';

  /// data: rosterVersion — roster değişikliği kaydı (denetim izi)
  static const rosterChange = 'roster_change';

  /// data: targetId — silme de bir olaydır
  static const delete = 'delete';

  /// Öğrenci/veli kesitine girebilen sınıf geneli içerik.
  static const classWide = {lessonNote, assignment};
}

/// Salt-eklemeli günlükteki tek bir değişiklik (ADR-003).
@immutable
class Event {
  Event({
    required this.id,
    required this.deviceId,
    required this.hlc,
    required this.type,
    required Map<String, Object?> data,
  }) : data = Map.unmodifiable(data);

  factory Event.fromJson(Map<String, Object?> json) => Event(
        id: json['id'] as String,
        deviceId: json['deviceId'] as String,
        hlc: Hlc.parse(json['hlc'] as String),
        type: json['type'] as String,
        data: Map<String, Object?>.from(json['data'] as Map<String, Object?>),
      );

  final String id;
  final String deviceId;
  final Hlc hlc;
  final String type;
  final Map<String, Object?> data;

  String? get studentId => data['studentId'] as String?;

  Map<String, Object?> toJson() => {
        'id': id,
        'deviceId': deviceId,
        'hlc': hlc.toString(),
        'type': type,
        'data': data,
      };

  /// Kanonik içerik; aynı id'ye farklı içerik gelip gelmediğini anlamak için.
  String get canonical => canonicalJson(toJson());

  /// Toplam sıra: HLC, sonra cihaz id, sonra olay id. Eşitlikte cihaz id karar verir (§2.3).
  int compareOrder(Event other) {
    final byHlc = hlc.compareTo(other.hlc);
    if (byHlc != 0) return byHlc;
    final byDevice = deviceId.compareTo(other.deviceId);
    if (byDevice != 0) return byDevice;
    return id.compareTo(other.id);
  }

  /// Aynı olay, [data] değiştirilmiş hâliyle (KVKK kesiti için).
  Event withData(Map<String, Object?> newData) =>
      Event(id: id, deviceId: deviceId, hlc: hlc, type: type, data: newData);

  @override
  String toString() => 'Event($type, $id)';
}

/// Bir cihazın olay üreticisi: HLC'yi ilerletir ve benzersiz id verir.
class EventWriter {
  EventWriter({required this.deviceId, Hlc? clock, int Function()? now})
      : _clock = clock ?? Hlc.zero(deviceId),
        _now = now ?? (() => DateTime.now().toUtc().millisecondsSinceEpoch);

  final String deviceId;
  final int Function() _now;
  Hlc _clock;

  Hlc get clock => _clock;

  /// Yeni bir yerel olay üretir. Id, cihaz + HLC'dir; HLC cihazda tekil olduğu için id de tekildir.
  Event create(String type, Map<String, Object?> data) {
    _clock = _clock.tick(_now());
    return Event(
      id: '$deviceId@$_clock',
      deviceId: deviceId,
      hlc: _clock,
      type: type,
      data: data,
    );
  }

  /// Eşitlemede alınan olayların saatini görür; sonraki yerel olaylar bunlardan büyük olur.
  void observe(Iterable<Event> remote) {
    for (final e in remote) {
      _clock = _clock.receive(e.hlc, _now());
    }
  }
}
