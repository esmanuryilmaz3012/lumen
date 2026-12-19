/// Gateway'in hub istemcisi (ADR-041): yalnızca eşleşmede sabitlenen okul
/// CA'sına güvenen HTTPS. İşletim sisteminin sertifika deposu kullanılmaz.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:lumen_core/lumen_core.dart';

/// Kalıcı gateway yapılandırması (belirteç dahil; güvenli depoda durur).
class GatewayConfig {
  const GatewayConfig({
    required this.hubUrl,
    required this.caPem,
    required this.hubId,
    required this.schoolName,
    required this.gatewayId,
    required this.token,
  });

  factory GatewayConfig.fromJson(Map<String, Object?> j) => GatewayConfig(
    hubUrl: Uri.parse(j['hubUrl']! as String),
    caPem: j['caPem']! as String,
    hubId: j['hubId']! as String,
    schoolName: j['schoolName']! as String,
    gatewayId: j['gatewayId']! as String,
    token: j['token']! as String,
  );

  final Uri hubUrl;
  final String caPem;
  final String hubId;
  final String schoolName;
  final String gatewayId;
  final String token;

  Map<String, Object?> toJson() => {
    'hubUrl': hubUrl.toString(),
    'caPem': caPem,
    'hubId': hubId,
    'schoolName': schoolName,
    'gatewayId': gatewayId,
    'token': token,
  };
}

/// Hub'ın HTTP hatası.
class GatewayHttpError implements Exception {
  GatewayHttpError(this.status, this.code);

  final int status;
  final String? code;

  /// Belirteç geçersiz: gateway hub'da silinmiş veya hiç eşleşmemiş.
  bool get unauthorized => status == 401;

  @override
  String toString() => 'GatewayHttpError($status, $code)';
}

/// Gönderilecek mesaj. Numara ve metin yalnızca bellekte tutulur.
class OutgoingSms {
  const OutgoingSms({
    required this.id,
    required this.phone,
    required this.text,
  });

  factory OutgoingSms.fromJson(Map<String, Object?> j) => OutgoingSms(
    id: j['id']! as String,
    phone: j['phone']! as String,
    text: j['text']! as String,
  );

  final String id;
  final String phone;
  final String text;
}

class GatewayGrantResult {
  const GatewayGrantResult(this.gatewayId, this.token);

  final String gatewayId;
  final String token;
}

/// Gönderim motorunun hub'dan beklediği iki iş (testlerde sahtesi kullanılır).
abstract interface class GatewayApi {
  Future<List<OutgoingSms>> fetchQueue();
  Future<void> reportStatus(String smsId, {required bool sent, String? reason});
}

class GatewayClient implements GatewayApi {
  GatewayClient(
    this.base, {
    required String caPem,
    this.token,
    this.timeout = const Duration(seconds: 10),
  }) : _http = HttpClient(
         context: SecurityContext(withTrustedRoots: false)
           ..setTrustedCertificatesBytes(utf8.encode(caPem)),
       )..connectionTimeout = timeout;

  factory GatewayClient.fromConfig(GatewayConfig c) =>
      GatewayClient(c.hubUrl, caPem: c.caPem, token: c.token);

  final Uri base;
  final String? token;
  final Duration timeout;
  final HttpClient _http;

  void close() => _http.close(force: true);

  Future<Map<String, Object?>> hubInfo() => _call('GET', 'hub-info');

  Future<GatewayGrantResult> pair(String code, String deviceName) async {
    final b = await _call(
      'POST',
      'gateway/pair',
      body: {'code': code, 'deviceName': deviceName},
    );
    return GatewayGrantResult(b['gatewayId']! as String, b['token']! as String);
  }

  /// Onaylı mesajları alır. Yanıt şifreli zarftadır (ADR-016).
  @override
  Future<List<OutgoingSms>> fetchQueue() async {
    final info = await hubInfo();
    final req = await sealRequestJson(
      syncPublicKeyFrom(info['syncPublicKey']! as String),
      const <String, Object?>{},
    );
    final res = await _call('POST', 'gateway/queue', body: req.box.toJson());
    final opened = await req.openResponseJson(SealedBox.fromJson(res));
    return [
      for (final m in opened['messages']! as List<Object?>)
        OutgoingSms.fromJson(m! as Map<String, Object?>),
    ];
  }

  @override
  Future<void> reportStatus(
    String smsId, {
    required bool sent,
    String? reason,
  }) => _call(
    'POST',
    'gateway/sms/${Uri.encodeComponent(smsId)}/status',
    body: {
      'status': sent ? 'sent' : 'failed',
      if (!sent && reason != null) 'reason': reason,
    },
  );

  Future<Map<String, Object?>> _call(
    String method,
    String path, {
    Object? body,
  }) async {
    final req = await _http
        .openUrl(method, base.resolve('/api/v1/$path'))
        .timeout(timeout);
    if (token != null) req.headers.set('authorization', 'Bearer $token');
    if (body != null) {
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(body));
    }
    final res = await req.close().timeout(timeout);
    final text = await res.transform(utf8.decoder).join().timeout(timeout);
    final json = text.isEmpty
        ? <String, Object?>{}
        : jsonDecode(text) as Map<String, Object?>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final err = json['error'];
      throw GatewayHttpError(
        res.statusCode,
        err is Map<String, Object?> ? err['code'] as String? : null,
      );
    }
    return json;
  }
}
