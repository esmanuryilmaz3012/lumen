/// Hub API istemcisi. Yalnızca eşleşmede sabitlenen yerel CA'ya güvenir:
/// işletim sisteminin sertifika deposuna dokunmaz ve onu kullanmaz (ADR-009).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart' show SimplePublicKey;
import 'package:lumen_core/lumen_core.dart';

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

/// Hub'a ulaşılamadı (ağ yok, adres yanlış, zaman aşımı, TLS reddi).
class HubUnreachable implements Exception {
  HubUnreachable(this.cause);
  final Object cause;
  @override
  String toString() => 'HubUnreachable($cause)';
}

class HubClient {
  HubClient(
    this.baseUrl, {
    required String caPem,
    this.timeout = const Duration(seconds: 8),
  }) : _http = HttpClient(
         context: SecurityContext(withTrustedRoots: false)
           ..setTrustedCertificatesBytes(utf8.encode(caPem)),
       )..connectionTimeout = timeout;

  final Uri baseUrl;
  final Duration timeout;
  final HttpClient _http;

  void close() => _http.close(force: true);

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

  Future<void> logout(String token) =>
      _send('POST', '/api/v1/auth/logout', token: token);

  // ----------------------------------------------- okul yöneticisi (ADR-017)

  Future<List<Map<String, Object?>>> adminTeachers(String token) async {
    final b = await _send('GET', '/api/v1/admin/teachers', token: token);
    return [
      for (final t in b['teachers']! as List<Object?>)
        t! as Map<String, Object?>,
    ];
  }

  /// Müdür: sınıflar ve öğrenci sayıları (ADR-042).
  Future<List<Map<String, Object?>>> adminRiskClasses(String token) async {
    final b = await _send('GET', '/api/v1/admin/classes', token: token);
    return [
      for (final c in b['classes']! as List<Object?>)
        c! as Map<String, Object?>,
    ];
  }

  /// Müdür: sınıfın risk girdileri `{classId, term, asOf, students}`.
  Future<Map<String, Object?>> adminClassRisk(String token, String classId) =>
      _send('GET', '/api/v1/admin/classes/$classId/risk', token: token);

  Future<Map<String, Object?>> createTeacher(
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

  /// Sınıfa öğrenci veya veli ekler (öğretmen). Yanıt: `member`,
  /// `rosterVersion`, varsa `inviteCode` ve `inviteExpiresAt`.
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

  // ------------------------------------------- SMS kuyruğu (ADR-040)

  /// Sınıfın maskeli veli numaraları: kişi id → maske.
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

  /// Veli numarasını kaydeder; yanıt yalnızca maskeyi taşır.
  Future<String> setPhone(
    String token,
    String classId,
    String personId,
    String phone,
  ) async {
    final b = await _send(
      'PUT',
      '/api/v1/classes/$classId/members/$personId/phone',
      token: token,
      body: {'phone': phone},
    );
    return b['phone']! as String;
  }

  Future<void> deletePhone(String token, String classId, String personId) =>
      _send(
        'DELETE',
        '/api/v1/classes/$classId/members/$personId/phone',
        token: token,
      );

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

  /// Taslak üretir: `{created: [mesaj], skipped: [{studentId, guardianId?,
  /// reason}]}`.
  Future<Map<String, Object?>> createSms(
    String token,
    String classId,
    List<String> studentIds,
  ) => _send(
    'POST',
    '/api/v1/classes/$classId/sms',
    token: token,
    body: {'studentIds': studentIds},
  );

  /// `approve`, `cancel` ya da `retry`.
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

  /// Yapay zeka görevi (ADR-043): `{task, locale?, studentId?, ...}` →
  /// `{task, source, locale, data}`. Çıktı hub'da saklanmaz.
  Future<Map<String, Object?>> generateAi(
    String token,
    String classId,
    Map<String, Object?> body,
  ) => _send('POST', '/api/v1/classes/$classId/ai', token: token, body: body);

  Future<SignedRoster> roster(String token, String classId) async =>
      SignedRoster.fromJson(
        await _send('GET', '/api/v1/classes/$classId/roster', token: token),
      );

  /// Öğrenci/veli aktivasyonu: `{token, expiresAt, person, roster, slice}`.
  Future<Map<String, Object?>> activate(String code, String deviceId) => _send(
    'POST',
    '/api/v1/activate',
    body: {'code': code, 'deviceId': deviceId},
  );

  /// Öğrenci/veli eşitlemesi: `{roster, slice, expiresAt}`. İstek ve yanıt
  /// hub'ın eşitleme anahtarıyla şifreli zarftadır (ADR-016).
  Future<Map<String, Object?>> memberSync(
    String token,
    SimplePublicKey hubSyncKey,
  ) => _sealed('/api/v1/me/sync', token, hubSyncKey, const {});

  /// Öğretmen LAN eşitlemesi: gönderir ve alır (ADR-016).
  // ------------------------------------- yedek hub kurtarması (ADR-044)

  /// Cihazdaki son imzalı roster'ı yedekten açılan hub'a verir. Hub yalnızca
  /// kendi imzasını ve kendisindekinden yüksek sürümü benimser.
  Future<Map<String, Object?>> recoveryRoster(
    String token,
    String classId,
    SignedRoster roster,
  ) => _send(
    'POST',
    '/api/v1/classes/$classId/recovery/roster',
    token: token,
    body: roster.toJson(),
  );

  /// Cihazın günlüğünden bir sayfa (en fazla [hubSyncPageSize] olay).
  /// Yanıt: `{added, duplicates, rejected: [{id, reason}], lastSeq}`.
  Future<Map<String, Object?>> recoveryEvents(
    String token,
    String classId,
    List<Event> events,
  ) => _send(
    'POST',
    '/api/v1/classes/$classId/recovery/events',
    token: token,
    body: {
      'events': [for (final e in events) e.toJson()],
    },
  );

  Future<HubSyncResponse> sync(
    String token,
    SimplePublicKey hubSyncKey,
    HubSyncRequest request,
  ) async {
    final json = await _sealed(
      '/api/v1/sync',
      token,
      hubSyncKey,
      request.toJson(),
    );
    try {
      return HubSyncResponse.fromJson(json);
    } on Object catch (e) {
      throw HubApiError(200, 'bad_response', 'eşitleme yanıtı geçersiz: $e');
    }
  }

  Future<Map<String, Object?>> _sealed(
    String path,
    String token,
    SimplePublicKey hubSyncKey,
    Object? body,
  ) async {
    final req = await sealRequestJson(hubSyncKey, body);
    final res = await _send('POST', path, token: token, body: req.box.toJson());
    try {
      return await req.openResponseJson(SealedBox.fromJson(res));
    } on SealError catch (e) {
      // Yanıt bu isteğe ait değil veya bozulmuş: hub'a güvenilmez.
      throw HubApiError(200, 'bad_response', e.message);
    }
  }

  Future<Map<String, Object?>> _send(
    String method,
    String path, {
    String? token,
    Map<String, Object?>? body,
  }) async {
    try {
      final req = await _http.openUrl(method, baseUrl.resolve(path));
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (token != null) {
        req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
      if (body != null) {
        req.headers.contentType = ContentType.json;
        req.add(utf8.encode(jsonEncode(body)));
      }
      final res = await req.close().timeout(timeout);
      final text = await utf8.decodeStream(res).timeout(timeout);
      final decoded = text.isEmpty ? <String, Object?>{} : jsonDecode(text);
      if (decoded is! Map<String, Object?>) {
        throw HubApiError(res.statusCode, 'bad_response', 'beklenmeyen yanıt');
      }
      if (res.statusCode >= 400) {
        final err = decoded['error'];
        if (err is Map<String, Object?>) {
          throw HubApiError(
            res.statusCode,
            err['code'] as String? ?? 'error',
            err['message'] as String? ?? '',
            err,
          );
        }
        throw HubApiError(res.statusCode, 'error', text);
      }
      return decoded;
    } on HubApiError {
      rethrow;
    } on SocketException catch (e) {
      throw HubUnreachable(e);
    } on HandshakeException catch (e) {
      throw HubUnreachable(e);
    } on TimeoutException catch (e) {
      throw HubUnreachable(e);
    } on HttpException catch (e) {
      throw HubUnreachable(e);
    } on FormatException catch (e) {
      throw HubUnreachable(e);
    }
  }
}
