/// Web öğretmen masaüstünü (Flutter Web PWA) HTTPS üzerinden sunar
/// (Adım 7, ADR-030). Sahibi: A bilgisayarı.
///
/// - API ile aynı kökenden sunulur: CORS gerekmez, tarayıcı TLS'i okul
///   CA'sıyla doğrular (ADR-009).
/// - `lumen-precache.json`: service worker'ın çevrimdışı önbelleğe alacağı
///   dosyalar ve sürüm. Klasör değişince sürüm de değişir.
/// - `api/` ve `health` yolları buraya düşmez; JSON 404 döner.
/// - Hub'a yeni bağımlılık eklenmez; küçük bir statik dosya sunucusudur.
library;

import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart' show Sha256;
import 'package:shelf/shelf.dart';

/// Web klasörünü bulur: `LUMEN_WEB_DIR`, sonra repodaki derleme çıktısı
/// (hub repo kökünden veya `apps/hub` içinden çalıştırılabilir).
Directory? findWebDir([Map<String, String>? env]) {
  final e = env ?? Platform.environment;
  final candidates = [
    if (e['LUMEN_WEB_DIR'] case final d? when d.isNotEmpty) d,
    'apps/web/build/web',
    '../web/build/web',
  ];
  for (final c in candidates) {
    final dir = Directory(c);
    if (File('${dir.path}/index.html').existsSync()) return dir.absolute;
  }
  return null;
}

const _types = {
  'html': 'text/html; charset=utf-8',
  'js': 'text/javascript; charset=utf-8',
  'mjs': 'text/javascript; charset=utf-8',
  'json': 'application/json; charset=utf-8',
  'wasm': 'application/wasm',
  'png': 'image/png',
  'ico': 'image/x-icon',
  'svg': 'image/svg+xml',
  'ttf': 'font/ttf',
  'otf': 'font/otf',
  'woff2': 'font/woff2',
  'txt': 'text/plain; charset=utf-8',
  'bin': 'application/octet-stream',
  'frag': 'application/octet-stream',
};

/// Web sayfaları için içerik güvenlik politikası: her şey yalnızca hub'dan.
/// `wasm-unsafe-eval`: Flutter Web'in WebAssembly derlemesi için gerekir.
const webContentSecurityPolicy =
    "default-src 'self'; script-src 'self' 'wasm-unsafe-eval'; "
    "style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; "
    "font-src 'self' data:; worker-src 'self' blob:; connect-src 'self'; "
    "manifest-src 'self'; base-uri 'self'; frame-ancestors 'none'; "
    "object-src 'none'";

/// Önbelleğe alınmayacak dosyalar.
bool _skipFromPrecache(String path) =>
    path.endsWith('.map') ||
    path == '.last_build_id' ||
    path == 'flutter_service_worker.js' ||
    path == 'lumen_sw.js' ||
    path == 'lumen-precache.json';

/// Web işleyicisi. Web klasörü yoksa "derlenmemiş" sayfası gösterilir.
/// [fallback] web dışı ve bulunamayan yollar için (JSON 404).
Handler createWebHandler({required Handler fallback, Directory? webDir}) {
  final dir = webDir ?? findWebDir();
  return (Request request) async {
    final path = request.url.path;
    if (path.startsWith('api/') || path == 'api' || path == 'health') {
      return fallback(request);
    }
    if (request.method != 'GET' && request.method != 'HEAD') {
      return fallback(request);
    }
    if (dir == null) {
      return path.isEmpty || path == 'index.html'
          ? _notBuilt()
          : fallback(request);
    }
    if (path == 'lumen-precache.json') {
      return _json(await precacheManifest(dir));
    }
    final file = resolveWebFile(dir, path.isEmpty ? 'index.html' : path);
    if (file == null) return fallback(request);
    return _file(file, head: request.method == 'HEAD');
  };
}

/// İstek yolunu klasör içindeki dosyaya çevirir; klasör dışına çıkan veya
/// olmayan yol için `null` (yol geçişi engellenir).
File? resolveWebFile(Directory dir, String urlPath) {
  final segments = urlPath.split('/');
  for (final s in segments) {
    if (s.isEmpty ||
        s == '.' ||
        s == '..' ||
        s.contains(r'\') ||
        s.contains(':') ||
        s.startsWith('.')) {
      return null;
    }
  }
  final root = dir.absolute.path;
  final file = File([root, ...segments].join(Platform.pathSeparator));
  if (!file.absolute.path.startsWith(root + Platform.pathSeparator)) {
    return null;
  }
  if (!file.existsSync()) return null;
  // Bağlantı (symlink) üzerinden klasör dışına çıkılmasın.
  final real = file.resolveSymbolicLinksSync();
  final realRoot = dir.resolveSymbolicLinksSync();
  if (!real.startsWith(realRoot + Platform.pathSeparator)) return null;
  return file;
}

/// `{version, files}`: dosya yolları ve boyut/değişme zamanlarından türeyen
/// sürüm. Uygulama yeniden derlenince sürüm değişir.
Future<Map<String, Object?>> precacheManifest(Directory dir) async {
  final root = dir.absolute.path;
  final entries = <String>[];
  final files = <String>[];
  for (final f in dir.listSync(recursive: true).whereType<File>()) {
    final rel = f.absolute.path
        .substring(root.length + 1)
        .replaceAll(Platform.pathSeparator, '/');
    if (_skipFromPrecache(rel) ||
        rel.split('/').any((s) => s.startsWith('.'))) {
      continue;
    }
    final stat = f.statSync();
    files.add(rel);
    entries.add('$rel|${stat.size}|${stat.modified.millisecondsSinceEpoch}');
  }
  files.sort();
  entries.sort();
  final hash = await Sha256().hash(utf8.encode(entries.join('\n')));
  final version =
      hash.bytes.take(8).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return {'version': version, 'files': files};
}

Response _file(File file, {required bool head}) {
  final name = file.path.split(Platform.pathSeparator).last;
  final dot = name.lastIndexOf('.');
  final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  final headers = <String, String>{
    'content-type': _types[ext] ?? 'application/octet-stream',
    // Yerel ağda hızlı; güncellik service worker'ın sürüm denetimine bağlı.
    'cache-control': 'no-cache',
    'content-length': '${file.lengthSync()}',
    if (ext == 'html') 'content-security-policy': webContentSecurityPolicy,
    // Service worker kökün tamamını yönetebilsin.
    if (name == 'lumen_sw.js') 'service-worker-allowed': '/',
  };
  return Response.ok(head ? null : file.openRead(), headers: headers);
}

Response _json(Object body) => Response.ok(
      jsonEncode(body),
      headers: {
        'content-type': 'application/json; charset=utf-8',
        'cache-control': 'no-store',
      },
    );

Response _notBuilt() => Response(
      503,
      body: '''<!DOCTYPE html>
<html lang="tr"><head><meta charset="utf-8"><title>Lumen</title></head>
<body style="font-family:system-ui,sans-serif;max-width:40rem;margin:2rem auto">
<h1>Lumen</h1>
<p>Web arayüzü derlenmemiş. Repo kökünde şunu çalıştırın:</p>
<pre>cd apps/web
flutter build web --wasm --no-web-resources-cdn</pre>
<p>Ya da derleme klasörünü <code>LUMEN_WEB_DIR</code> ile gösterin.</p>
</body></html>
''',
      headers: {
        'content-type': 'text/html; charset=utf-8',
        'content-security-policy':
            "default-src 'none'; style-src 'unsafe-inline'",
      },
    );
