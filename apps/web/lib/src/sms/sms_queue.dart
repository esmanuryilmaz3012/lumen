/// Web'de SMS kuyruğu (Ş-1 hub uçları, ADR-040). Metin hub'da Katman 1 risk
/// şablonundan üretilir; öğretmen değiştiremez. Onaylanmayan hiçbir mesaj
/// gateway'e gitmez: web yalnızca taslak ister ve öğretmenin onayını iletir.
library;

import 'package:lumen_core/lumen_core.dart';

import '../auth/web_access.dart';
import '../hub/web_hub_client.dart';
import '../storage/local_data.dart';

/// Hub'ın mesaj nesnesi (maskeli numarayla).
class SmsMessage {
  SmsMessage({
    required this.id,
    required this.studentId,
    required this.guardianId,
    required this.text,
    required this.status,
    required this.phone,
    required this.createdAt,
    required this.segments,
    required this.needsWarning,
    this.localeCode = 'tr',
    this.failureReason,
  });

  factory SmsMessage.fromJson(Map<String, Object?> j) {
    final len = j['length'] as Map<String, Object?>? ?? const {};
    return SmsMessage(
      id: j['id']! as String,
      studentId: j['studentId']! as String,
      guardianId: j['guardianId'] as String? ?? '',
      text: j['text'] as String? ?? '',
      status: j['status']! as String,
      phone: j['phone'] as String? ?? '',
      createdAt: DateTime.parse(j['createdAt']! as String),
      segments: (len['segments'] as num?)?.toInt() ?? 1,
      needsWarning: len['needsWarning'] == true,
      localeCode: j['localeCode'] as String? ?? 'tr',
      failureReason: j['failureReason'] as String?,
    );
  }

  final String id;
  final String studentId;
  final String guardianId;
  final String text;

  /// `awaitingApproval | pending | sent | failed | cancelled`.
  final String status;

  /// Maskeli numara (ör. `+90 5** *** **67`).
  final String phone;
  final DateTime createdAt;
  final int segments;
  final bool needsWarning;

  /// Mesajın dili (velinin dili); Arapça metin sağdan sola gösterilir.
  final String localeCode;
  final String? failureReason;

  bool get canApprove => status == 'awaitingApproval';
  bool get canCancel => status == 'awaitingApproval';
  bool get canRetry => status == 'failed';
}

/// Taslak oluşturulamayan öğrenci ve nedeni (`sms.skip.<kod>`).
class SmsSkip {
  const SmsSkip(this.studentId, this.reason);
  final String studentId;
  final String reason;
}

class SmsDraftResult {
  const SmsDraftResult(this.created, this.skipped);
  final List<SmsMessage> created;
  final List<SmsSkip> skipped;
}

enum SmsAction { approve, cancel, retry }

/// SMS işlemi hub'da reddedildi (ör. 409 `no_consent`).
class SmsRejected implements Exception {
  SmsRejected(this.code);
  final String code;
  @override
  String toString() => 'SmsRejected($code)';
}

class SmsQueue {
  SmsQueue(this._access);

  final WebAccess _access;

  Future<List<SmsMessage>> list(WebAccount a, String classId) => _call(
    a,
    (token) async => [
      for (final m in await _access.client.smsList(token, classId))
        SmsMessage.fromJson(m),
    ],
  );

  /// Dönem, risk tablosuyla aynıdır (core `termFor`).
  Future<SmsDraftResult> createDrafts(
    WebAccount a,
    String classId,
    List<String> studentIds,
  ) => _call(a, (token) async {
    final r = await _access.client.smsCreate(
      token,
      classId,
      studentIds,
      term: termFor(_access.today()),
    );
    return SmsDraftResult(
      [
        for (final m in r['created']! as List<Object?>)
          SmsMessage.fromJson(m! as Map<String, Object?>),
      ],
      [
        for (final s
            in (r['skipped']! as List<Object?>).cast<Map<String, Object?>>())
          SmsSkip(s['studentId']! as String, s['reason']! as String),
      ],
    );
  });

  Future<SmsMessage> act(
    WebAccount a,
    String classId,
    String smsId,
    SmsAction action,
  ) => _call(
    a,
    (token) async => SmsMessage.fromJson(
      await _access.client.smsAction(token, classId, smsId, action.name),
    ),
  );

  Future<T> _call<T>(WebAccount a, Future<T> Function(String token) f) async {
    final token = a.token;
    if (token == null || _access.tokenState(a) is TokenExpired) {
      throw SignInError(SignInProblem.invalidCredentials);
    }
    try {
      return await f(token);
    } on HubUnreachable catch (e) {
      throw SignInError(SignInProblem.unreachable, e);
    } on HubApiError catch (e) {
      if (e.status == 401) {
        throw SignInError(SignInProblem.invalidCredentials, e);
      }
      if (e.status == 403) throw SignInError(SignInProblem.notInRoster, e);
      throw SmsRejected(e.code);
    }
  }
}

/// Kodun ekrandaki anahtarı (`keys_sms_ai.dart`).
String smsSkipKey(String reason) => 'sms.skip.$reason';
