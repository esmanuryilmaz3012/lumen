/// Öğretmenin SMS kuyruğu ve veli numaraları (Adım 10, ADR-040, ADR-019).
///
/// Kuyruk ve numaralar yalnızca hub'dadır: cihaz numarayı saklamaz, yalnızca
/// hub'ın döndürdüğü maskeyi gösterir. Hepsi çevrimiçidir.
library;

import 'package:flutter/foundation.dart' show immutable;
import 'package:lumen_core/lumen_core.dart';

import '../auth/sign_in.dart';
import '../hub/hub_client.dart' show HubApiError;
import '../storage/local_store.dart';

/// Kuyruktaki bir mesajın ekrandaki hali.
@immutable
class SmsView {
  SmsView(this.draft, this.maskedPhone) : length = measureSms(draft.text);

  factory SmsView.fromJson(Map<String, Object?> j) =>
      SmsView(SmsDraft.fromJson(j), j['phone'] as String?);

  final SmsDraft draft;

  /// Hub'ın maskelediği numara (ör. `+90 5** *** **67`); numara yoksa `null`.
  final String? maskedPhone;

  /// Uzunluk ve parça sayısı (hub ile aynı hesap, §6).
  final SmsLength length;
}

/// Taslak üretilemeyen öğrenci ve nedeni (`sms.skip.<reason>`).
@immutable
class SmsSkip {
  const SmsSkip(this.studentId, this.guardianId, this.reason);

  factory SmsSkip.fromJson(Map<String, Object?> j) => SmsSkip(
    j['studentId']! as String,
    j['guardianId'] as String?,
    j['reason']! as String,
  );

  final String studentId;
  final String? guardianId;
  final String reason;

  String get messageKey => 'sms.skip.$reason';
}

/// Taslak hazırlama sonucu.
@immutable
class SmsCreateResult {
  const SmsCreateResult(this.created, this.skipped);

  final List<SmsView> created;
  final List<SmsSkip> skipped;
}

/// Mesaj üzerindeki öğretmen işlemi.
enum SmsAction { approve, cancel, retry }

class SmsAccess {
  SmsAccess(this.access);

  final AccessService access;

  Future<Map<String, String>> phones(LocalAccount t, String classId) =>
      access.teacherOnline(t, classId, (c, tok) => c.phones(tok, classId));

  /// Numarayı hub'a gönderir; dönen yalnızca maskedir. Biçim cihazda da
  /// denetlenir; geçersizse istek gönderilmez.
  Future<String> setPhone(
    LocalAccount t,
    String classId,
    String guardianId,
    String phone,
  ) {
    if (normalizePhone(phone) == null) {
      throw SignInError(
        SignInProblem.requestRejected,
        HubApiError(400, 'invalid_phone', 'geçersiz numara'),
      );
    }
    return access.teacherOnline(
      t,
      classId,
      (c, tok) => c.setPhone(tok, classId, guardianId, phone.trim()),
    );
  }

  Future<void> deletePhone(LocalAccount t, String classId, String guardianId) =>
      access.teacherOnline(
        t,
        classId,
        (c, tok) => c.deletePhone(tok, classId, guardianId),
      );

  Future<List<SmsView>> list(LocalAccount t, String classId) =>
      access.teacherOnline(t, classId, (c, tok) async {
        return [
          for (final m in await c.smsList(tok, classId)) SmsView.fromJson(m),
        ];
      });

  Future<SmsCreateResult> create(
    LocalAccount t,
    String classId,
    List<String> studentIds,
  ) => access.teacherOnline(t, classId, (c, tok) async {
    final b = await c.createSms(tok, classId, studentIds);
    return SmsCreateResult(
      [
        for (final m in b['created']! as List<Object?>)
          SmsView.fromJson(m! as Map<String, Object?>),
      ],
      [
        for (final s in b['skipped']! as List<Object?>)
          SmsSkip.fromJson(s! as Map<String, Object?>),
      ],
    );
  });

  Future<SmsView> act(
    LocalAccount t,
    String classId,
    String smsId,
    SmsAction action,
  ) => access.teacherOnline(t, classId, (c, tok) async {
    return SmsView.fromJson(
      await c.smsAction(tok, classId, smsId, action.name),
    );
  });
}
