/// Yapay zeka uç noktası: Katman 1 şablonu her zaman; Katman 2a sahte bir
/// Ollama sunucusuyla (gerçek model kurulmaz, ADR-043).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_hub/hub.dart';
import 'package:test/test.dart';

import 'support.dart';

/// `/api/tags` ve `/api/chat` uçlarını taklit eden yerel sunucu.
class FakeOllama {
  FakeOllama._(this._server) {
    _server.listen(_handle);
  }

  static Future<FakeOllama> start() async =>
      FakeOllama._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  final HttpServer _server;
  final requests = <String>[];

  /// `/api/chat` yanıtındaki `message.content`.
  String reply = '{}';
  Duration delay = Duration.zero;
  List<String> models = ['gemma3:4b'];

  Uri get url => Uri.parse('http://127.0.0.1:${_server.port}');

  Future<void> _handle(HttpRequest req) async {
    final body = await utf8.decoder.bind(req).join();
    final res = req.response..headers.contentType = ContentType.json;
    if (req.uri.path == '/api/tags') {
      res.write(jsonEncode({
        'models': [
          for (final m in models) {'name': m},
        ],
      }));
    } else if (req.uri.path == '/api/chat') {
      requests.add(body);
      await Future<void>.delayed(delay);
      res.write(jsonEncode({
        'model': 'gemma3:4b',
        'message': {'role': 'assistant', 'content': reply},
        'done': true,
      }));
    } else {
      res.statusCode = 404;
    }
    await res.close();
  }

  Future<void> close() => _server.close(force: true);
}

void main() {
  late FakeOllama ollama;
  late TestHub hub;
  late String teacher;
  late String classId;
  DateTime? fixed;

  Future<(int, Map<String, Object?>)> ai(Map<String, Object?> body,
          {String? token}) =>
      hub.api.call('POST', '/api/v1/classes/$classId/ai',
          token: token ?? teacher, body: body);

  Future<void> setUpHub({LocalModel? model}) async {
    fixed = null;
    // Sertifika gerçek saatle üretilir; olgular sabit güne göre hesaplanır.
    hub = await TestHub.create(
      clock: () => fixed ?? DateTime.now().toUtc(),
      aiModel: model,
    );
    fixed = DateTime.utc(2026, 12, 19, 12);
    final c = await hub.classWithTeacher();
    teacher = c.teacher;
    classId = c.classId;
    for (final m in [
      {'id': 'ogr-1', 'role': 'student', 'displayName': 'Ali Kaya'},
      {'id': 'ogr-2', 'role': 'student', 'displayName': 'Zeynep Ak'},
      {
        'id': 'veli-1',
        'role': 'guardian',
        'displayName': 'Fatma Kaya',
        'linkedStudentIds': ['ogr-1'],
      },
    ]) {
      final (s, b) = await hub.api.call(
          'POST', '/api/v1/classes/$classId/members',
          token: teacher, body: m);
      expect(s, 201, reason: '$b');
    }
    final w = EventWriter(deviceId: 'tablet-1');
    final events = [
      for (final d in [
        '2026-11-02',
        '2026-11-09',
        '2026-12-07',
        '2026-12-14',
        '2026-12-15',
        '2026-12-16',
      ])
        w.create(EventTypes.attendance,
            {'studentId': 'ogr-1', 'date': d, 'status': 'absent'}),
      for (final (id, d, score) in [
        ('e1', '2026-10-05', 80),
        ('e2', '2026-11-05', 70),
        ('e3', '2026-12-05', 40),
      ])
        w.create(EventTypes.examResult, {
          'studentId': 'ogr-1',
          'examId': id,
          'date': d,
          'score': score,
          'title': 'Sınav $id',
        }),
    ];
    final (s, b) = await hub.api
        .call('POST', '/api/v1/classes/$classId/events', token: teacher, body: {
      'events': [for (final e in events) e.toJson()],
    });
    expect(s, 200, reason: '$b');
  }

  group('model kapalı (varsayılan)', () {
    setUp(() => setUpHub());
    tearDown(() => hub.dispose());

    test('durum: kapalı; her görev şablonla çalışır', () async {
      final (s, status) =
          await hub.api.call('GET', '/api/v1/ai/status', token: teacher);
      expect(s, 200);
      expect(status, {'enabled': false, 'model': null, 'available': false});

      for (final body in [
        {'task': 'examAnalysis', 'studentId': 'ogr-1', 'locale': 'tr'},
        {'task': 'absenceChecklist', 'studentId': 'ogr-1', 'locale': 'ar'},
        {'task': 'guardianDraft', 'studentId': 'ogr-1', 'locale': 'en'},
        {'task': 'lessonExplain', 'title': 'Kesirler', 'text': 'Pay/payda.'},
        {'task': 'translate', 'text': 'Yarın gezi var.', 'targetLocale': 'en'},
      ]) {
        final (code, r) = await ai(body);
        expect(code, 200, reason: '$body → $r');
        expect(r['source'], 'template');
        expect(r['task'], body['task']);
      }
    });

    test('şablon olguları doğru', () async {
      final (_, r) =
          await ai({'task': 'absenceChecklist', 'studentId': 'ogr-1'});
      final data = r['data']! as Map<String, Object?>;
      expect(data['absenceDays'], 6);
      expect(data['patterns'], containsAll(['rising', 'monday_cluster']));
      expect(r['locale'], 'tr');
      final (_, g) = await ai({'task': 'guardianDraft', 'studentId': 'ogr-1'});
      expect((g['data']! as Map)['text'], contains('Ali Kaya'));
    });

    test('yetki ve doğrulama', () async {
      final admin = await hub.api.login('mudur', 'admin-sifresi', '9876');
      expect(
          (await ai({'task': 'examAnalysis', 'studentId': 'ogr-1'},
                  token: admin))
              .$1,
          403);
      await hub.api.call('POST', '/api/v1/admin/teachers', token: admin, body: {
        'username': 'mehmet',
        'displayName': 'Mehmet Öğretmen',
        'password': 'ogretmen-sifre',
        'pin': '1234',
      });
      final other = await hub.api.login('mehmet', 'ogretmen-sifre', '1234');
      expect(
          (await ai({'task': 'examAnalysis', 'studentId': 'ogr-1'},
                  token: other))
              .$1,
          403);
      expect(
          (await hub.api.call('POST', '/api/v1/classes/$classId/ai',
                  body: {'task': 'examAnalysis', 'studentId': 'ogr-1'}))
              .$1,
          401);
      expect((await ai({'task': 'falci'})).$1, 400);
      expect((await ai({'task': 'examAnalysis'})).$1, 400);
      expect(
          (await ai({'task': 'examAnalysis', 'studentId': 'veli-1'})).$1, 404);
      expect(
          (await ai({
            'task': 'examAnalysis',
            'studentId': 'ogr-1',
            'locale': 'ku',
          }))
              .$1,
          400);
      expect((await ai({'task': 'translate', 'text': 'x'})).$1, 400,
          reason: 'targetLocale gerekli');
      expect((await ai({'task': 'lessonExplain', 'text': 'x' * 4001})).$1, 400);
    });
  });

  group('model açık (sahte Ollama)', () {
    setUp(() async {
      ollama = await FakeOllama.start();
      await setUpHub(
        model: OllamaModel(
          name: 'gemma3:4b',
          baseUrl: ollama.url,
          timeout: const Duration(milliseconds: 500),
        ),
      );
    });
    tearDown(() async {
      await hub.dispose();
      await ollama.close();
    });

    test('durum: açık ve hazır', () async {
      final (_, status) =
          await hub.api.call('GET', '/api/v1/ai/status', token: teacher);
      expect(
          status, {'enabled': true, 'model': 'gemma3:4b', 'available': true});
      ollama.models = ['baska'];
      final (_, again) =
          await hub.api.call('GET', '/api/v1/ai/status', token: teacher);
      expect(again['available'], isFalse);
    });

    test('geçerli çıktı: hubModel, adlar geri çevrilir, istekte kimlik yok',
        () async {
      ollama.reply = jsonEncode({
        'possibleReasons': ['transport', 'seasonal_work'],
        'explanation': '[STUDENT-1] çoğunlukla pazartesi gelmiyor; '
            'ulaşım olabilir.',
      });
      final (s, r) =
          await ai({'task': 'absenceChecklist', 'studentId': 'ogr-1'});
      expect(s, 200);
      expect(r['source'], 'hubModel');
      final data = r['data']! as Map<String, Object?>;
      expect(data['explanation'], startsWith('Ali Kaya'));
      expect(data['possibleReasons'], ['transport', 'seasonal_work']);
      expect(data['absenceDays'], 6, reason: 'sayılar şablondan gelir');

      final sent = ollama.requests.single;
      final req = jsonDecode(sent) as Map<String, Object?>;
      expect(req['format'], aiSchemaFor(AiTask.absenceChecklist));
      expect(req['stream'], false);
      for (final secret in ['Ali', 'Kaya', 'Fatma', 'ogr-1', 'veli-1']) {
        expect(sent, isNot(contains(secret)), reason: secret);
      }
      expect(sent, contains('[STUDENT-1]'));
    });

    test('ders notundaki ad ve telefon modele gitmez', () async {
      ollama.reply = jsonEncode({'text': '[STUDENT-1] tahtada kesir çözdü.'});
      final (_, r) = await ai({
        'task': 'lessonExplain',
        'title': 'Kesirler',
        'text': 'Ali Kaya tahtada çözdü. Fatma Hanım 0532 123 45 67 ile '
            'aranabilir, TC 12345678901.',
      });
      expect(r['source'], 'hubModel');
      expect((r['data']! as Map)['text'], 'Ali Kaya tahtada kesir çözdü.');
      final sent = ollama.requests.single;
      for (final secret in ['Ali', 'Kaya', 'Fatma', '0532', '12345678901']) {
        expect(sent, isNot(contains(secret)), reason: secret);
      }
    });

    test('bozuk, şema dışı, yasak içerikli çıktı ve zaman aşımı → şablon',
        () async {
      final body = {'task': 'absenceChecklist', 'studentId': 'ogr-1'};
      for (final reply in [
        'bu JSON değil',
        jsonEncode({
          'possibleReasons': ['health'],
          'explanation': 'x'
        }),
        jsonEncode({
          'possibleReasons': ['other'],
          'explanation': 'Ailevi sorunlar ya da hastalık olabilir.',
        }),
        jsonEncode({
          'possibleReasons': ['other'],
          'explanation': '[STUDENT-7] gelmiyor.',
        }),
      ]) {
        ollama.reply = reply;
        final (s, r) = await ai(body);
        expect(s, 200);
        expect(r['source'], 'template', reason: reply);
      }
      ollama
        ..reply = jsonEncode({
          'possibleReasons': ['transport'],
          'explanation': 'Ulaşım olabilir.',
        })
        ..delay = const Duration(seconds: 2);
      final (_, slow) = await ai(body);
      expect(slow['source'], 'template', reason: 'zaman aşımı');
    });

    test('model sunucusu kapalı → şablon', () async {
      await ollama.close();
      final (s, r) = await ai({'task': 'examAnalysis', 'studentId': 'ogr-1'});
      expect(s, 200);
      expect(r['source'], 'template');
      final (_, status) =
          await hub.api.call('GET', '/api/v1/ai/status', token: teacher);
      expect(status['available'], isFalse);
    });

    test('çıktı saklanmaz: günlüğe olay eklenmez', () async {
      final (_, before) = await hub.api
          .call('GET', '/api/v1/classes/$classId/events', token: teacher);
      ollama.reply = jsonEncode({'text': '[STUDENT-1] için taslak.'});
      final (_, r) = await ai({'task': 'guardianDraft', 'studentId': 'ogr-1'});
      expect(r['source'], 'hubModel');
      final (_, after) = await hub.api
          .call('GET', '/api/v1/classes/$classId/events', token: teacher);
      expect(after['lastSeq'], before['lastSeq']);
    });
  });

  test('yerel olmayan model adresi reddedilir', () {
    expect(
      () => OllamaModel(
          name: 'x', baseUrl: Uri.parse('http://192.168.1.20:11434')),
      throwsArgumentError,
    );
    expect(
      () => OllamaModel(name: 'x', baseUrl: Uri.parse('https://example.com')),
      throwsArgumentError,
    );
    expect(OllamaModel(name: 'x').baseUrl, defaultOllamaUrl);
    expect(OllamaModel.isLoopbackUrl(Uri.parse('http://[::1]:11434')), isTrue);
  });
}
