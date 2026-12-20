import 'dart:convert';
import 'dart:io';

import 'package:lumen_hub/src/web/web_handler.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import '../support.dart';

/// Hub'ın web sunumu (A-1, ADR-030; #15). İşleyici ağsız, geçici bir web
/// klasörüyle çağrılır.
void main() {
  late Directory tmp;
  late Directory web;
  late List<String> fallbackCalls;
  late Handler handler;

  const secret = 'GIZLI-DISARIDAKI-ICERIK';

  Response fallback(Request r) {
    fallbackCalls.add('${r.method} /${r.url.path}');
    return Response.notFound(
      jsonEncode({
        'error': {'code': 'not_found', 'message': 'bulunamadı'},
      }),
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }

  void write(String rel, String content) {
    File('${web.path}/$rel')
      ..createSync(recursive: true)
      ..writeAsStringSync(content);
  }

  Future<Response> send(String path, {String method = 'GET'}) => Future.value(
      handler(Request(method, Uri.parse('http://localhost$path'))));

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('lumen-web-test');
    web = Directory('${tmp.path}/web')..createSync();
    write('index.html', '<!DOCTYPE html><title>Lumen</title>');
    write('main.dart.js', 'console.log(1);');
    write('lumen_sw.js', '// sw');
    write('flutter_service_worker.js', '// eski sw');
    write('a.js.map', '{}');
    write('.last_build_id', 'abc');
    write('assets/x.png', 'png');
    write('data.xyz', 'bilinmeyen');
    File('${tmp.path}/secret.txt').writeAsStringSync(secret);
    fallbackCalls = [];
    handler = createWebHandler(fallback: fallback, webDir: web);
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  group('API ve yöntemler web\'e düşmez', () {
    test('api/ ve health yolları fallback\'e gider', () async {
      for (final p in ['/api', '/api/v1/yok', '/api/v1/hub-info', '/health']) {
        final r = await send(p);
        expect(r.statusCode, 404, reason: p);
        expect(r.headers['content-type'], startsWith('application/json'));
      }
      expect(fallbackCalls, hasLength(4));
    });

    test('gerçek hub\'da bilinmeyen /api/v1 yolu JSON 404', () async {
      final hub = await TestHub.create();
      addTearDown(hub.stop);
      // Oturumsuz: kimlik denetimi önce gelir (401), web sayfası dönmez.
      final (s0, b0) = await hub.api.call('GET', '/api/v1/yok-boyle-yol');
      expect(s0, 401);
      expect(b0['error'], isA<Map<String, Object?>>());
      final token = await hub.api.login('mudur', 'admin-sifresi', '9876');
      final (status, body) =
          await hub.api.call('GET', '/api/v1/yok-boyle-yol', token: token);
      expect(status, 404);
      expect((body['error']! as Map)['code'], 'not_found');
      final (s2, b2) = await hub.api.call('POST', '/index.html');
      expect(s2, 404);
      expect((b2['error']! as Map)['code'], 'not_found');
    });

    test('GET/HEAD dışındaki yöntemler fallback\'e gider', () async {
      for (final m in ['POST', 'PUT', 'DELETE', 'PATCH']) {
        final r = await send('/index.html', method: m);
        expect(r.statusCode, 404, reason: m);
      }
      expect(fallbackCalls, hasLength(4));
    });

    test('HEAD başlıkları verir, gövde boştur', () async {
      final r = await send('/index.html', method: 'HEAD');
      expect(r.statusCode, 200);
      expect(r.headers['content-length'], isNot('0'));
      expect(await r.readAsString(), isEmpty);
    });
  });

  group('yol geçişi', () {
    test('resolveWebFile tehlikeli yolları reddeder', () {
      for (final p in [
        '..',
        '../secret.txt',
        'a/../index.html',
        'assets/../../secret.txt',
        r'..\secret.txt',
        r'assets\x.png',
        'C:/secret.txt',
        'a:b',
        '.last_build_id',
        'assets/.gizli',
        'a//b',
        '',
        'yok.html',
      ]) {
        expect(resolveWebFile(web, p), isNull, reason: p);
      }
      expect(resolveWebFile(web, 'assets/x.png'), isNotNull);
    });

    test('istek üzerinden klasör dışı içerik hiç dönmez', () async {
      for (final p in [
        '/../secret.txt',
        '/assets/../../secret.txt',
        '/%2e%2e/secret.txt',
        '/%2E%2E%2Fsecret.txt',
        '/..%5Csecret.txt',
        '/.last_build_id',
        '/C:%5Csecret.txt',
      ]) {
        final r = await send(p);
        expect(await r.readAsString(), isNot(contains(secret)), reason: p);
        expect(await send(p).then((r) => r.statusCode), isNot(500), reason: p);
      }
    });

    test('klasör dışını gösteren sembolik bağ reddedilir', () async {
      Link('${web.path}/kacak.txt').createSync('${tmp.path}/secret.txt');
      Link('${web.path}/kacak-klasor').createSync(tmp.path);
      expect(resolveWebFile(web, 'kacak.txt'), isNull);
      expect(resolveWebFile(web, 'kacak-klasor/secret.txt'), isNull);
      for (final p in ['/kacak.txt', '/kacak-klasor/secret.txt']) {
        final r = await send(p);
        expect(r.statusCode, 404, reason: p);
        expect(await r.readAsString(), isNot(contains(secret)));
      }
    }, testOn: '!windows');
  });

  group('web klasörü yoksa', () {
    test('kök ve index.html 503 "derlenmemiş" sayfası, API etkilenmez',
        () async {
      final h = createWebHandler(fallback: fallback);
      for (final p in ['/', '/index.html']) {
        final r = await h(Request('GET', Uri.parse('http://localhost$p')));
        expect(r.statusCode, 503, reason: p);
        expect(r.headers['content-type'], startsWith('text/html'));
        expect(await r.readAsString(), contains('Web arayüzü derlenmemiş'));
      }
      for (final p in ['/main.dart.js', '/api/v1/hub-info']) {
        final r = await h(Request('GET', Uri.parse('http://localhost$p')));
        expect(r.statusCode, 404, reason: p);
      }
      expect(fallbackCalls, ['GET /main.dart.js', 'GET /api/v1/hub-info']);
    },
        // Çalışma klasörü süreç genelidir; değiştirmek paralel test
        // dosyalarını etkiler. Bu yüzden derleme bulunursa test atlanır.
        skip: findWebDir() != null
            ? 'web derlemesi ya da LUMEN_WEB_DIR bulundu'
            : false);
  });

  group('lumen-precache.json', () {
    Future<Map<String, Object?>> manifest() async {
      final r = await send('/lumen-precache.json');
      expect(r.statusCode, 200);
      expect(r.headers['cache-control'], 'no-store');
      expect(r.headers['content-type'], startsWith('application/json'));
      return jsonDecode(await r.readAsString()) as Map<String, Object?>;
    }

    test('önbelleğe alınmayacak dosyalar listede yok', () async {
      final files = (await manifest())['files']! as List;
      expect(
          files, containsAll(['index.html', 'main.dart.js', 'assets/x.png']));
      for (final skip in [
        'a.js.map',
        '.last_build_id',
        'flutter_service_worker.js',
        'lumen_sw.js',
        'lumen-precache.json',
      ]) {
        expect(files, isNot(contains(skip)), reason: skip);
      }
    });

    test('dosya değişince sürüm değişir, değişmezse aynı kalır', () async {
      final v1 = (await manifest())['version'];
      expect((await manifest())['version'], v1);
      write('main.dart.js', 'console.log("yeni derleme, daha uzun");');
      final v2 = (await manifest())['version'];
      expect(v2, isNot(v1));
      write('assets/y.png', 'yeni');
      expect((await manifest())['version'], isNot(v2));
    });
  });

  group('başlıklar', () {
    test('HTML yanıtında CSP, JS\'te yok; hepsi no-cache', () async {
      final html = await send('/');
      expect(html.statusCode, 200);
      expect(html.headers['content-type'], 'text/html; charset=utf-8');
      expect(html.headers['content-security-policy'], webContentSecurityPolicy);
      expect(html.headers['cache-control'], 'no-cache');

      final js = await send('/main.dart.js');
      expect(js.headers['content-type'], 'text/javascript; charset=utf-8');
      expect(js.headers['content-security-policy'], isNull);
      expect(js.headers['cache-control'], 'no-cache');
      expect(js.headers['service-worker-allowed'], isNull);

      final png = await send('/assets/x.png');
      expect(png.headers['content-type'], 'image/png');
      expect(png.headers['cache-control'], 'no-cache');

      final unknown = await send('/data.xyz');
      expect(unknown.headers['content-type'], 'application/octet-stream');
    });

    test('lumen_sw.js kökün tamamını yönetebilir', () async {
      final r = await send('/lumen_sw.js');
      expect(r.statusCode, 200);
      expect(r.headers['service-worker-allowed'], '/');
      expect(r.headers['cache-control'], 'no-cache');
    });

    test('CSP her şeyi hub\'la sınırlar', () {
      expect(webContentSecurityPolicy, contains("default-src 'self'"));
      expect(webContentSecurityPolicy, contains("connect-src 'self'"));
      expect(webContentSecurityPolicy, contains("frame-ancestors 'none'"));
      expect(webContentSecurityPolicy, isNot(contains("'unsafe-eval'")));
    });
  });

  group('findWebDir', () {
    test('LUMEN_WEB_DIR öncelikli', () {
      final found = findWebDir({'LUMEN_WEB_DIR': web.path});
      expect(found?.path, web.absolute.path);
    });

    test('index.html olmayan klasör seçilmez', () {
      final noIndex = Directory('${tmp.path}/bos-web')..createSync();
      expect(
          findWebDir({'LUMEN_WEB_DIR': noIndex.path}),
          isNot(
              predicate<Directory?>((d) => d?.path == noIndex.absolute.path)));
      // Boş değer yok sayılır: sonuç ortam değişkeni hiç yokmuş gibi olur.
      expect(
          findWebDir({'LUMEN_WEB_DIR': ''})?.path, findWebDir(const {})?.path);
    });
  });
}
