/// Hub API istemcisi (web). Web hub'dan aynı kökenle sunulur; tarayıcı TLS'i
/// işletim sisteminin güvendiği okul CA'sıyla doğrular (ADR-009, ADR-030).
/// Eşitleme yükleri ayrıca şifreli zarftadır (ADR-016).
///
/// Ağ katmanı [Transport] olarak dışarıdan verilir: tarayıcıda `fetch`,
/// testlerde süreç içindeki gerçek hub işleyicisi.
library;

import 'dart:async';
import 'dart:convert';

import 'package:cryptography/cryptography.dart' show SimplePublicKey;
import 'package:lumen_core/lumen_core.dart';

/// Ham HTTP yanıtı.
class TransportResponse {
  const TransportResponse(this.status, this.body);
  final int status;
  final String body;
}

/// Tek bir HTTP isteği. Ağ hatasında [HubUnreachable] fırlatmalıdır.
typedef Transport = Future<TransportResponse> Function(
  String method,
  String path, {
  Map<String, String> headers,
  String? body,
});

/// Hub'ın döndürdüğü hata (`{"error": {"code", "message"}}`).
class HubApiError implements Exception {
  HubApiError(this.status, this.code, this.message, [this.extra = const {}]);
  final int status;
  final String code;
  final String message;
  final Map<String, Object?> extra;
  @override
  String toString() => 'HubApiError($status $code: $message)';
}

/// Hub'a ulaşılamadı (ağ yok, hub kapalı, zaman aşımı, sertifika reddi).
class HubUnreachable implements Exception {
  HubUnreachable(this.cause);
  final Object cause;
  @override
  String toString() => 'HubUnreachable($cause)';
}

class WebHubClient {
  WebHubClient(this._transport);

  final Transport _transport;

  Future<Map<String, Object?>> health() => _send('GET', '/health');

  Future<Map<String, Object?>> hubInfo() => _send('GET', '/api/v1/hub-info');

  /// Öğretmen girişi: `{token, expiresAt, account}`.
  Future<Map<String, Object?>> login(
    String username,
    String password,
    String pin,
  ) => _send(
    'POST',
    '/api/v1/auth/login',
    body: {'username': username, 'password': password, 'pin': pin},
  );

  Future<List<Map<String, Object?>>> classes(String token) async {
    final b = await _send('GET', '/api/v1/classes', token: token);
    return [
      for (final c in b['classes']! as List<Object?>)
        c! as Map<String, Object?>,
    ];
  }

  Future<SignedRoster> roster(String token, String classId) async =>
      SignedRoster.fromJson(
        await _send('GET', '/api/v1/classes/$classId/roster', token: token),
      );

  /// Öğretmen eşitlemesi: gönderir ve alır (ADR-016).
  Future<HubSyncResponse> sync(
    String token,
    SimplePublicKey hubSyncKey,
    HubSyncRequest request,
  ) async {
    final req = await sealRequestJson(hubSyncKey, request.toJson());
    final res = await _send(
      'POST',
      '/api/v1/sync',
      token: token,
      body: req.box.toJson(),
    );
    try {
      return HubSyncResponse.fromJson(
        await req.openResponseJson(SealedBox.fromJson(res)),
      );
    } on Object catch (e) {
      // Yanıt bu isteğe ait değil, bozuk veya biçimsiz: hub'a güvenilmez.
      throw HubApiError(200, 'bad_response', 'eşitleme yanıtı geçersiz: $e');
    }
  }

  // ---------------------------------------------------------------- SMS
  // Ş-1'in uçları (apps/hub/README.md "SMS"). Yalnızca çevrimiçi çalışır.

  /// Sınıfın SMS kuyruğu, en yeni önce.
  Future<List<Map<String, Object?>>> smsList(
    String token,
    String classId,
  ) async {
    final b = await _send('GET', '/api/v1/classes/$classId/sms', token: token);
    return [
      for (final m in b['messages']! as List<Object?>)
        m! as Map<String, Object?>,
    ];
  }

  /// Seçili öğrencilerin SMS velileri için taslak: `{created, skipped}`.
  Future<Map<String, Object?>> smsCreate(
    String token,
    String classId,
    List<String> studentIds, {
    Term? term,
  }) => _send(
    'POST',
    '/api/v1/classes/$classId/sms',
    token: token,
    body: {
      'studentIds': studentIds,
      if (term != null)
        'term': {'start': formatDay(term.start), 'end': formatDay(term.end)},
    },
  );

  /// `approve`, `cancel` veya `retry`; güncel mesajı döndürür.
  Future<Map<String, Object?>> smsAction(
    String token,
    String classId,
    String smsId,
    String action,
  ) => _send(
    'POST',
    '/api/v1/classes/$classId/sms/$smsId/$action',
    token: token,
  );

  // ------------------------------------------------ okul kurulumu (müdür)

  Future<List<Map<String, Object?>>> adminTeachers(String token) async {
    final b = await _send('GET', '/api/v1/admin/teachers', token: token);
    return [
      for (final t in b['teachers']! as List<Object?>)
        t! as Map<String, Object?>,
    ];
  }

  Future<Map<String, Object?>> adminCreateTeacher(
    String token, {
    required String username,
    required String displayName,
    required String password,
    required String pin,
  }) => _send(
    'POST',
    '/api/v1/admin/teachers',
    token: token,
    body: {
      'username': username,
      'displayName': displayName,
      'password': password,
      'pin': pin,
    },
  );

  Future<Map<String, Object?>> createClass(
    String token,
    String name,
    List<String> teacherIds,
  ) => _send(
    'POST',
    '/api/v1/classes',
    token: token,
    body: {'name': name, 'teacherIds': teacherIds},
  );

  Future<Map<String, Object?>> addClassTeacher(
    String token,
    String classId,
    String teacherId,
  ) => _send(
    'POST',
    '/api/v1/classes/$classId/teachers',
    token: token,
    body: {'teacherId': teacherId},
  );

  // ------------------------------------------- sınıf üyeleri (öğretmen)

  /// Öğrenci/veli ekler: `{member, rosterVersion, inviteCode?, inviteExpiresAt?}`.
  Future<Map<String, Object?>> addMember(
    String token,
    String classId,
    Map<String, Object?> body,
  ) => _send(
    'POST',
    '/api/v1/classes/$classId/members',
    token: token,
    body: body,
  );

  Future<Map<String, Object?>> removeMember(
    String token,
    String classId,
    String personId,
  ) => _send(
    'DELETE',
    '/api/v1/classes/$classId/members/$personId',
    token: token,
  );

  /// Yalnızca veli: `language` ve/veya `contactMode`.
  Future<Map<String, Object?>> updateGuardian(
    String token,
    String classId,
    String personId,
    Map<String, Object?> body,
  ) => _send(
    'PATCH',
    '/api/v1/classes/$classId/members/$personId',
    token: token,
    body: body,
  );

  /// Yeni davet kodu: `{inviteCode, inviteExpiresAt}`.
  Future<Map<String, Object?>> renewInvite(
    String token,
    String classId,
    String personId,
  ) => _send(
    'POST',
    '/api/v1/classes/$classId/members/$personId/invite',
    token: token,
  );

  /// Maskeli veli numaraları: `{kişi: "+90 5** *** **67"}`.
  Future<Map<String, String>> phones(String token, String classId) async {
    final b = await _send(
      'GET',
      '/api/v1/classes/$classId/phones',
      token: token,
    );
    return {
      for (final e in (b['phones']! as Map<String, Object?>).entries)
        e.key: e.value! as String,
    };
  }

  Future<Map<String, Object?>> setPhone(
    String token,
    String classId,
    String personId,
    String phone,
  ) => _send(
    'PUT',
    '/api/v1/classes/$classId/members/$personId/phone',
    token: token,
    body: {'phone': phone},
  );

  Future<Map<String, Object?>> deletePhone(
    String token,
    String classId,
    String personId,
  ) => _send(
    'DELETE',
    '/api/v1/classes/$classId/members/$personId/phone',
    token: token,
  );

  /// Katman 2a durumu: `{enabled, model, available}` (ADR-043).
  Future<Map<String, Object?>> aiStatus(String token) =>
      _send('GET', '/api/v1/ai/status', token: token);

  /// Bir YZ görevi: `{task, source, locale, data}`. Çıktı hub'da saklanmaz.
  Future<Map<String, Object?>> aiGenerate(
    String token,
    String classId,
    Map<String, Object?> body,
  ) => _send('POST', '/api/v1/classes/$classId/ai', token: token, body: body);

  Future<Map<String, Object?>> _send(
    String method,
    String path, {
    String? token,
    Map<String, Object?>? body,
  }) async {
    final res = await _transport(
      method,
      path,
      headers: {
        'accept': 'application/json',
        'content-type': 'application/json',
        'authorization': ?(token == null ? null : 'Bearer $token'),
      },
      body: body == null ? null : jsonEncode(body),
    );
    final Object? decoded;
    try {
      decoded = res.body.isEmpty ? <String, Object?>{} : jsonDecode(res.body);
    } on FormatException catch (e) {
      // Hub değil (ör. ağ geçidinin hata sayfası).
      throw HubUnreachable(e);
    }
    if (decoded is! Map<String, Object?>) {
      throw HubApiError(res.status, 'bad_response', 'beklenmeyen yanıt');
    }
    if (res.status >= 400) {
      final err = decoded['error'];
      if (err is Map<String, Object?>) {
        throw HubApiError(
          res.status,
          err['code'] as String? ?? 'error',
          err['message'] as String? ?? '',
          err,
        );
      }
      throw HubApiError(res.status, 'error', res.body);
    }
    return decoded;
  }
}
