import 'package:meta/meta.dart';

import '../events/event.dart';
import '../events/event_log.dart';

/// Veli rızası olmayan öğrenci için SMS kuyruğuna girme denemesi (§6).
class SmsConsentRequiredError implements Exception {
  SmsConsentRequiredError(this.studentId, this.guardianId);

  final String studentId;
  final String guardianId;

  @override
  String toString() =>
      'SmsConsentRequiredError: $studentId / $guardianId için veli rızası yok';
}

/// Kuyruk durumu (ADR-006, ADR-040).
///
/// ```
/// awaitingApproval ──onay──▶ pending ──gateway──▶ sent
///        │                     │  ▲
///      iptal                 hata │ yeniden dene
///        ▼                     ▼  │
///    cancelled              failed
/// ```
/// `pending` iken rıza geri çekilirse mesaj `cancelled` olur.
enum SmsStatus { awaitingApproval, pending, sent, failed, cancelled }

/// Kuyruktaki bir SMS.
@immutable
class SmsDraft {
  const SmsDraft({
    required this.id,
    required this.studentId,
    required this.guardianId,
    required this.text,
    this.status = SmsStatus.awaitingApproval,
    this.approvedBy,
    this.classId,
    this.createdBy,
    this.createdAt,
    this.localeCode,
    this.approvedAt,
    this.finishedAt,
    this.failureReason,
  });

  factory SmsDraft.fromJson(Map<String, Object?> j) => SmsDraft(
        id: j['id'] as String,
        studentId: j['studentId'] as String,
        guardianId: j['guardianId'] as String,
        text: j['text'] as String,
        status: SmsStatus.values.byName(j['status'] as String),
        approvedBy: j['approvedBy'] as String?,
        classId: j['classId'] as String?,
        createdBy: j['createdBy'] as String?,
        createdAt: _time(j['createdAt']),
        localeCode: j['localeCode'] as String?,
        approvedAt: _time(j['approvedAt']),
        finishedAt: _time(j['finishedAt']),
        failureReason: j['failureReason'] as String?,
      );

  final String id;
  final String studentId;
  final String guardianId;
  final String text;
  final SmsStatus status;

  /// Onaylayan öğretmen. `null` ise mesaj gönderilemez.
  final String? approvedBy;

  final String? classId;

  /// Taslağı oluşturan öğretmen.
  final String? createdBy;
  final DateTime? createdAt;

  /// Mesajın dili (velinin roster'daki dili, §8).
  final String? localeCode;
  final DateTime? approvedAt;

  /// `sent`, `failed` veya `cancelled` durumuna geçiş zamanı.
  final DateTime? finishedAt;

  /// Gateway'in bildirdiği hata ya da iptal nedeni (kod; kişisel veri yok).
  final String? failureReason;

  /// Gateway yalnızca öğretmen onaylı mesajı gönderebilir. Rıza ayrıca
  /// [SmsPolicy.mayDeliver] ile denetlenir.
  bool get canSend => approvedBy != null && status == SmsStatus.pending;

  SmsDraft copyWith({
    SmsStatus? status,
    String? approvedBy,
    DateTime? approvedAt,
    DateTime? finishedAt,
    String? failureReason,
    bool clearFinish = false,
  }) =>
      SmsDraft(
        id: id,
        studentId: studentId,
        guardianId: guardianId,
        text: text,
        status: status ?? this.status,
        approvedBy: approvedBy ?? this.approvedBy,
        classId: classId,
        createdBy: createdBy,
        createdAt: createdAt,
        localeCode: localeCode,
        approvedAt: approvedAt ?? this.approvedAt,
        finishedAt: clearFinish ? null : finishedAt ?? this.finishedAt,
        failureReason: clearFinish ? null : failureReason ?? this.failureReason,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'studentId': studentId,
        'guardianId': guardianId,
        'text': text,
        'status': status.name,
        if (approvedBy != null) 'approvedBy': approvedBy,
        if (classId != null) 'classId': classId,
        if (createdBy != null) 'createdBy': createdBy,
        if (createdAt != null) 'createdAt': _iso(createdAt!),
        if (localeCode != null) 'localeCode': localeCode,
        if (approvedAt != null) 'approvedAt': _iso(approvedAt!),
        if (finishedAt != null) 'finishedAt': _iso(finishedAt!),
        if (failureReason != null) 'failureReason': failureReason,
      };
}

DateTime? _time(Object? v) => v == null ? null : DateTime.parse(v as String);

String _iso(DateTime t) => t.toUtc().toIso8601String();

/// Günlükteki son rıza olayına göre veli rızası var mı? (KVKK, §10)
bool hasGuardianConsent(EventLog log, String studentId, String guardianId) {
  bool? granted;
  for (final e in log.live(EventTypes.consent)) {
    if (e.studentId == studentId && e.data['guardianId'] == guardianId) {
      granted = e.data['granted'] as bool; // toplam sırada son olan kazanır
    }
  }
  return granted ?? false;
}

/// İptal nedeni: mesaj onaylandıktan sonra veli rızası geri çekildi.
const smsCancelConsentWithdrawn = 'consent_withdrawn';

/// SMS kuyruğu kuralları. Durum geçişleri yalnızca buradan yapılır.
abstract final class SmsPolicy {
  /// Rıza yoksa [SmsConsentRequiredError] fırlatır; varsa onay bekleyen taslak döner.
  static SmsDraft enqueue({
    required EventLog log,
    required String id,
    required String studentId,
    required String guardianId,
    required String text,
    String? classId,
    String? createdBy,
    DateTime? createdAt,
    String? localeCode,
  }) {
    if (!hasGuardianConsent(log, studentId, guardianId)) {
      throw SmsConsentRequiredError(studentId, guardianId);
    }
    return SmsDraft(
      id: id,
      studentId: studentId,
      guardianId: guardianId,
      text: text,
      classId: classId,
      createdBy: createdBy,
      createdAt: createdAt,
      localeCode: localeCode,
    );
  }

  /// Öğretmen onayı: mesaj gateway kuyruğuna (pending) geçer.
  ///
  /// [log] verilirse rıza yeniden denetlenir: taslak oluşturulduktan sonra
  /// rıza geri çekilmiş olabilir.
  static SmsDraft approve(
    SmsDraft draft, {
    required String teacherId,
    EventLog? log,
    DateTime? at,
  }) {
    _require(draft, {SmsStatus.awaitingApproval}, 'onaylanabilir');
    if (log != null &&
        !hasGuardianConsent(log, draft.studentId, draft.guardianId)) {
      throw SmsConsentRequiredError(draft.studentId, draft.guardianId);
    }
    return draft.copyWith(
      status: SmsStatus.pending,
      approvedBy: teacherId,
      approvedAt: at,
    );
  }

  /// Öğretmen onay bekleyen mesajı iptal eder.
  static SmsDraft cancel(SmsDraft draft, {DateTime? at, String? reason}) {
    _require(draft, {SmsStatus.awaitingApproval}, 'iptal edilebilir');
    return draft.copyWith(
      status: SmsStatus.cancelled,
      finishedAt: at,
      failureReason: reason,
    );
  }

  /// Gateway'e verilmeden hemen önceki son denetim: onaylı ve rıza hâlâ var mı?
  static bool mayDeliver(SmsDraft draft, EventLog log) =>
      draft.canSend &&
      hasGuardianConsent(log, draft.studentId, draft.guardianId);

  /// Onaydan sonra rıza geri çekildi: mesaj gönderilmez.
  static SmsDraft withdrawConsent(SmsDraft draft, {DateTime? at}) =>
      stop(draft, reason: smsCancelConsentWithdrawn, at: at);

  /// Onaylı ama henüz gönderilmemiş mesaj artık gönderilemez (rıza geri
  /// çekildi, veli roster'dan çıktı, numara silindi). [reason] bir koddur.
  static SmsDraft stop(SmsDraft draft, {required String reason, DateTime? at}) {
    _require(draft, {SmsStatus.pending}, 'durdurulabilir');
    return draft.copyWith(
      status: SmsStatus.cancelled,
      finishedAt: at,
      failureReason: reason,
    );
  }

  /// Gateway gönderdiğini bildirdi.
  static SmsDraft markSent(SmsDraft draft, {DateTime? at}) {
    _require(draft, {SmsStatus.pending}, 'gönderildi sayılabilir');
    return draft.copyWith(status: SmsStatus.sent, finishedAt: at);
  }

  /// Gateway gönderemediğini bildirdi.
  static SmsDraft markFailed(
    SmsDraft draft, {
    required String reason,
    DateTime? at,
  }) {
    _require(draft, {SmsStatus.pending}, 'hatalı sayılabilir');
    return draft.copyWith(
      status: SmsStatus.failed,
      finishedAt: at,
      failureReason: reason,
    );
  }

  /// Öğretmen hatalı mesajı yeniden kuyruğa alır; onay geçerli kalır.
  static SmsDraft retry(SmsDraft draft) {
    _require(draft, {SmsStatus.failed}, 'yeniden denenebilir');
    return draft.copyWith(status: SmsStatus.pending, clearFinish: true);
  }

  static void _require(SmsDraft d, Set<SmsStatus> allowed, String what) {
    if (!allowed.contains(d.status)) {
      throw StateError(
        'Yalnızca ${allowed.map((s) => s.name).join('/')} durumundaki mesaj '
        '$what (şu an: ${d.status.name})',
      );
    }
  }
}
