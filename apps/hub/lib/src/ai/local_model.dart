/// Katman 2a: hub'daki yerel dil modeli (§4, ADR-005, ADR-043).
///
/// Ollama'nın yerel HTTP arayüzü kullanılır (`/api/chat`, `format` alanında
/// JSON şeması). Model yalnızca bu bilgisayarda çalışır: adres loopback
/// olmak zorundadır, veri okul dışına çıkmaz. Her hata ve zaman aşımı
/// sessizce `null` döner; çağıran Katman 1 şablonunu kullanır.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Yerel model sözleşmesi. Testler sahte bir uygulama verebilir.
abstract interface class LocalModel {
  /// Görünen model adı (ör. `gemma3:4b`).
  String get name;

  /// Model sunucusu çalışıyor ve model indirilmiş mi?
  Future<bool> available();

  /// Şemaya uygun JSON metni ister. Hata veya zaman aşımında `null`.
  Future<String?> chat({
    required String system,
    required String user,
    required Map<String, Object?> schema,
  });
}

/// Varsayılan Ollama adresi.
final defaultOllamaUrl = Uri.parse('http://127.0.0.1:11434');

class OllamaModel implements LocalModel {
  /// [baseUrl] loopback değilse `ArgumentError`: öğrenci verisi (kimliksiz
  /// bile olsa) başka bir makineye gönderilmez.
  OllamaModel({
    required this.name,
    Uri? baseUrl,
    this.timeout = const Duration(seconds: 60),
  }) : baseUrl = baseUrl ?? defaultOllamaUrl {
    if (!isLoopbackUrl(this.baseUrl)) {
      throw ArgumentError.value(
        this.baseUrl.toString(),
        'baseUrl',
        'model adresi bu bilgisayar olmalı (127.0.0.1, ::1 veya localhost)',
      );
    }
  }

  @override
  final String name;
  final Uri baseUrl;
  final Duration timeout;

  static bool isLoopbackUrl(Uri url) {
    if (url.scheme != 'http' && url.scheme != 'https') return false;
    if (url.host == 'localhost') return true;
    final ip = InternetAddress.tryParse(url.host);
    return ip != null && ip.isLoopback;
  }

  @override
  Future<bool> available() async {
    final body = await _request('GET', 'api/tags', null,
        timeout: const Duration(seconds: 3));
    if (body is! Map) return false;
    final models = body['models'];
    if (models is! List) return false;
    bool matches(Object? n) =>
        n is String && (n == name || n == '$name:latest');
    return models
        .any((m) => m is Map && (matches(m['name']) || matches(m['model'])));
  }

  @override
  Future<String?> chat({
    required String system,
    required String user,
    required Map<String, Object?> schema,
  }) async {
    final body = await _request('POST', 'api/chat', {
      'model': name,
      'stream': false,
      'format': schema,
      'options': {'temperature': 0},
      'messages': [
        {'role': 'system', 'content': system},
        {'role': 'user', 'content': user},
      ],
    });
    if (body is! Map) return null;
    final message = body['message'];
    if (message is! Map) return null;
    final content = message['content'];
    return content is String ? content : null;
  }

  Future<Object?> _request(
    String method,
    String path,
    Object? json, {
    Duration? timeout,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
    try {
      final future = () async {
        final req = await client.openUrl(method, baseUrl.resolve(path));
        if (json != null) {
          req.headers.contentType = ContentType.json;
          req.add(utf8.encode(jsonEncode(json)));
        }
        final res = await req.close();
        final text = await res.transform(utf8.decoder).join();
        if (res.statusCode != 200) return null;
        return jsonDecode(text);
      }();
      return await future.timeout(timeout ?? this.timeout);
    } on Object {
      // Bağlantı yok, zaman aşımı, bozuk JSON: hepsi Katman 1'e düşer.
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
