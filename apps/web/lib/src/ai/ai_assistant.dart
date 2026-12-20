/// Hub'ın yapay zekâ görevleri (Ş, ADR-043).
///
/// Çıktı hub'da ve bu tarayıcıda saklanmaz; yalnızca ekranda gösterilir.
/// Her çıktı kaynağını (`AiSource`) taşır ve ekranda kaynak etiketiyle görünür.
/// Hub kapalıyken görevler çalışmaz (uçlar yalnızca çevrimiçi).
library;

import 'package:lumen_core/lumen_core.dart';

import '../auth/web_access.dart';
import '../hub/web_hub_client.dart';
import '../storage/local_data.dart';

/// Katman 2a durumu.
class AiStatus {
  const AiStatus({required this.enabled, this.model, required this.available});

  factory AiStatus.fromJson(Map<String, Object?> j) => AiStatus(
    enabled: j['enabled'] == true,
    model: j['model'] as String?,
    available: j['available'] == true,
  );

  final bool enabled;
  final String? model;
  final bool available;
}

/// Hub isteği kabul etmedi (400/404 gibi); [code] hub'ın hata kodudur.
class AiRejected implements Exception {
  const AiRejected(this.code);
  final String code;

  @override
  String toString() => 'AiRejected($code)';
}

class AiAssistant {
  AiAssistant(this._access);

  final WebAccess _access;

  Future<AiStatus> status(WebAccount a) => _call(
    a,
    (token) async => AiStatus.fromJson(await _access.client.aiStatus(token)),
  );

  /// Öğrenci görevleri (`examAnalysis`, `absenceChecklist`, `guardianDraft`)
  /// [studentId] ister; `lessonExplain` [text] (ve isteğe bağlı [title]),
  /// `translate` [text] ve [targetLocale] ister.
  Future<AiResult> generate(
    WebAccount a,
    String classId,
    AiTask task, {
    required String locale,
    String? studentId,
    String? title,
    String? text,
    String? targetLocale,
  }) => _call(
    a,
    (token) async => AiResult.fromJson(
      await _access.client.aiGenerate(token, classId, {
        'task': task.name,
        'locale': locale,
        'studentId': ?studentId,
        if (title != null && title.isNotEmpty) 'title': title,
        'text': ?text,
        'targetLocale': ?targetLocale,
      }),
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
      throw AiRejected(e.code);
    }
  }
}

/// Öğrenci görevinin dili: veli taslağı velinin dilinde, diğerleri ekran
/// dilinde (öğretmen okur).
String aiLocaleFor(
  AiTask task,
  Roster roster,
  String studentId,
  String uiLanguage,
) {
  if (task != AiTask.guardianDraft) return uiLanguage;
  for (final m in roster.members) {
    if (m.role == MemberRole.guardian &&
        m.linkedStudentIds.contains(studentId)) {
      return m.language;
    }
  }
  return uiLanguage;
}
