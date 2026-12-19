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

/// Kuyruk durumu. Gateway geri bildirimi: pending → sent | failed (ADR-006).
enum SmsStatus { awaitingApproval, pending, sent, failed }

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
  });

  final String id;
  final String studentId;
  final String guardianId;
  final String text;
  final SmsStatus status;

  /// Onaylayan öğretmen. `null` ise mesaj gönderilemez.
  final String? approvedBy;

  /// Gateway yalnızca öğretmen onaylı mesajı gönderebilir.
  bool get canSend => approvedBy != null && status == SmsStatus.pending;

  SmsDraft copyWith({SmsStatus? status, String? approvedBy}) => SmsDraft(
        id: id,
        studentId: studentId,
        guardianId: guardianId,
        text: text,
        status: status ?? this.status,
        approvedBy: approvedBy ?? this.approvedBy,
      );
}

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

/// SMS kuyruğu kuralları.
abstract final class SmsPolicy {
  /// Rıza yoksa [SmsConsentRequiredError] fırlatır; varsa onay bekleyen taslak döner.
  static SmsDraft enqueue({
    required EventLog log,
    required String id,
    required String studentId,
    required String guardianId,
    required String text,
  }) {
    if (!hasGuardianConsent(log, studentId, guardianId)) {
      throw SmsConsentRequiredError(studentId, guardianId);
    }
    return SmsDraft(
      id: id,
      studentId: studentId,
      guardianId: guardianId,
      text: text,
    );
  }

  /// Öğretmen onayı: mesaj gateway kuyruğuna (pending) geçer.
  static SmsDraft approve(SmsDraft draft, {required String teacherId}) {
    if (draft.status != SmsStatus.awaitingApproval) {
      throw StateError('Yalnızca onay bekleyen mesaj onaylanabilir');
    }
    return draft.copyWith(status: SmsStatus.pending, approvedBy: teacherId);
  }
}
