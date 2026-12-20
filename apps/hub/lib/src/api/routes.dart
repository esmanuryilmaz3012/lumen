/// `/api/v1` uç noktaları (yalnızca HTTPS üzerinden sunulur).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io' show HttpConnectionInfo;

import 'package:lumen_core/lumen_core.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import '../auth/auth_service.dart';
import '../hub_runtime.dart';
import '../hub_service.dart';
import '../store/hub_state.dart';
import '../web/web_handler.dart';

/// İstek gövdesi üst sınırı.
const maxBodyBytes = 1024 * 1024;

/// Tek yanıtta dönen en fazla olay.
const maxEventsPerPage = 1000;

const _jsonHeaders = {
  'content-type': 'application/json; charset=utf-8',
  'cache-control': 'no-store',
};

Response jsonResponse(int status, Object? body) =>
    Response(status, body: jsonEncode(body), headers: _jsonHeaders);

Response _error(int status, String code, String message,
        [Map<String, Object?>? extra]) =>
    jsonResponse(status, {
      'error': {'code': code, 'message': message, ...?extra},
    });

Map<String, Object?> healthJson() => {
      'status': 'ok',
      'coreVersion': lumenCoreVersion,
      'supportedLocales': [for (final l in supportedLocales) l.code],
    };

Future<Map<String, Object?>> _body(Request request) async {
  final length = request.contentLength;
  if (length != null && length > maxBodyBytes) {
    throw HubError(413, 'too_large', 'istek gövdesi çok büyük');
  }
  final bytes = <int>[];
  await for (final chunk in request.read()) {
    bytes.addAll(chunk);
    if (bytes.length > maxBodyBytes) {
      throw HubError(413, 'too_large', 'istek gövdesi çok büyük');
    }
  }
  try {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map<String, Object?>) {
      throw HubError.badRequest('gövde bir JSON nesnesi olmalı');
    }
    return decoded;
  } on FormatException {
    throw HubError.badRequest('gövde geçerli JSON değil');
  }
}

/// Şifreli zarflı istek gövdesini hub'ın eşitleme anahtarıyla açar (ADR-016).
Future<OpenedRequest> _sealedBody(Request request, HubService service) async {
  final body = await _body(request);
  try {
    return await service.syncKeys.openRequest(SealedBox.fromJson(body));
  } on SealError catch (e) {
    throw HubError.badRequest('şifreli zarf açılamadı: ${e.message}');
  }
}

Future<Response> _sealedResponse(OpenedRequest req, Object? json) async =>
    jsonResponse(200, (await req.sealResponseJson(json)).toJson());

String _str(Map<String, Object?> body, String key) {
  final v = body[key];
  if (v is! String) throw HubError.badRequest('"$key" alanı gerekli');
  return v;
}

/// Kimliği doğrulanmış hesap; yetki denetimi her uç noktada açıkça yapılır.
const _accountKey = 'lumen.account';

Account _account(Request r) => r.context[_accountKey]! as Account;

Account _requireAdmin(Request r) {
  final a = _account(r);
  if (a.role != AccountRole.admin) throw HubError.forbidden();
  return a;
}

/// Bağlantının uzak adresi. Hub bir vekil sunucunun arkasında çalışmaz;
/// bu yüzden `X-Forwarded-For` gibi başlıklara güvenilmez.
String _clientIp(Request r) {
  final info = r.context['shelf.io.connection_info'];
  return info is HttpConnectionInfo ? info.remoteAddress.address : 'bilinmiyor';
}

String? _bearer(Request r) {
  final h = r.headers['authorization'];
  if (h == null || !h.startsWith('Bearer ')) return null;
  final t = h.substring(7).trim();
  return t.isEmpty ? null : t;
}

/// Gateway belirtecini doğrular (ADR-041); öğretmen, admin veya üye
/// belirteci burada geçmez.
Future<String> _gatewayId(Request r, HubService service) async {
  final token = _bearer(r);
  final session =
      token == null ? null : await service.auth.authenticateGateway(token);
  if (session == null) {
    throw HubError(401, 'unauthorized', 'gateway oturumu gerekli');
  }
  return session.gatewayId!;
}

Term? _term(Map<String, Object?> body) {
  final t = body['term'];
  if (t == null) return null;
  if (t is! Map<String, Object?>) {
    throw HubError.badRequest('"term" {start, end} olmalı');
  }
  try {
    return Term.fromDays(t['start']! as String, t['end']! as String);
  } on Object {
    throw HubError.badRequest('"term" tarihleri YYYY-AA-GG olmalı');
  }
}

/// Hataları JSON'a çevirir; beklenmeyen hatanın ayrıntısı istemciye sızmaz.
Middleware _errors() => (inner) => (request) async {
      try {
        return await inner(request);
      } on HubError catch (e) {
        return _error(e.status, e.code, e.message);
      } on AccountValidationError catch (e) {
        return _error(
            e.code == 'username_taken' ? 409 : 400, e.code, e.message);
      } on EventConflictError catch (e) {
        return _error(
            409, 'event_conflict', 'aynı id ile farklı içerikte olay var', {
          'eventId': e.incoming.id,
        });
      } on FormatException catch (e) {
        return _error(400, 'invalid_request', 'geçersiz veri: ${e.message}');
      } on TypeError {
        return _error(400, 'invalid_request', 'alan türleri geçersiz');
      }
    };

Middleware _authenticate(HubService service) => (inner) => (request) async {
      final token = _bearer(request);
      final account =
          token == null ? null : await service.auth.authenticate(token);
      if (account == null) {
        return _error(401, 'unauthorized', 'oturum açmanız gerekiyor');
      }
      return inner(request.change(context: {_accountKey: account}));
    };

/// HTTPS işleyicisi: `/health` ve `/api/v1/...`.
Handler createApiHandler(HubRuntime hub) {
  final service = hub.service;
  final sms = hub.sms;

  final public = Router()
    ..get('/health', (Request _) => jsonResponse(200, healthJson()))
    ..get(
        '/hub-info',
        (Request _) => jsonResponse(200, {
              ...hub.info.toPublicJson(),
              // Yedekten geri yüklendiyse (ADR-044); cihazlar bu değer
              // değişince olaylarını ve son roster'ı bir kez geri gönderir.
              'restoreEpoch': service.activeRecovery?.epoch,
            }))
    ..post('/activate', (Request r) async {
      final b = await _body(r);
      final grant = await service.activate(
        _str(b, 'code'),
        clientIp: _clientIp(r),
      );
      return jsonResponse(200, grant.toJson());
    })
    ..post('/me/sync', (Request r) async {
      final token = _bearer(r);
      final session =
          token == null ? null : await service.auth.authenticateMember(token);
      if (session == null) {
        return _error(401, 'unauthorized', 'oturum açmanız gerekiyor');
      }
      final member = await service.requireActiveMember(session);
      // Gövde boş bir şifreli istektir; yalnızca yanıt anahtarını kurar.
      final req = await _sealedBody(r, service);
      final (roster, slice) =
          await service.memberSync(session.member!.classId, member.id);
      return _sealedResponse(req, {
        'roster': roster.toJson(),
        'slice': slice.toJson(),
        'expiresAt': session.expiresAt.toIso8601String(),
      });
    })
    // --- SMS gateway (ADR-041): kendi belirteciyle, hesap uçlarından ayrı.
    ..post('/gateway/pair', (Request r) async {
      final b = await _body(r);
      final grant = await sms.pairGateway(
        _str(b, 'code'),
        (b['deviceName'] as String?) ?? '',
        clientIp: _clientIp(r),
      );
      return jsonResponse(201, {
        'gatewayId': grant.gateway.id,
        'token': grant.token,
        'expiresAt': grant.expiresAt.toIso8601String(),
      });
    })
    ..post('/gateway/queue', (Request r) async {
      final id = await _gatewayId(r, service);
      // Yanıtta numara ve metin var: şifreli zarfla döner (ADR-016).
      final req = await _sealedBody(r, service);
      return _sealedResponse(req, {'messages': await sms.gatewayQueue(id)});
    })
    ..post('/gateway/sms/<smsId>/status', (Request r, String smsId) async {
      final id = await _gatewayId(r, service);
      final b = await _body(r);
      await sms.gatewayStatus(
        id,
        smsId,
        _str(b, 'status'),
        b['reason'] as String?,
      );
      return jsonResponse(200, {'ok': true});
    })
    ..post('/auth/login', (Request r) async {
      final b = await _body(r);
      final result = await service.auth.login(
        _str(b, 'username'),
        _str(b, 'password'),
        _str(b, 'pin'),
      );
      return switch (result) {
        LoginSuccess(:final token, :final account, :final expiresAt) =>
          jsonResponse(200, {
            'token': token,
            'expiresAt': expiresAt.toIso8601String(),
            'account': account.toPublicJson(),
          }),
        LoginLocked(:final until) => _error(
            423,
            'locked',
            'çok fazla hatalı deneme; hesap geçici olarak kilitlendi',
            {'lockedUntil': until.toIso8601String()},
          ),
        LoginInvalid() => _error(
            401,
            'invalid_credentials',
            'kullanıcı adı, şifre veya PIN hatalı',
          ),
      };
    });

  final private = Router()
    ..get('/me', (Request r) => jsonResponse(200, _account(r).toPublicJson()))
    ..post('/auth/logout', (Request r) async {
      await service.auth.logout(_bearer(r)!);
      return jsonResponse(200, {'ok': true});
    })
    // Müdür: salt-okunur sınıf listesi ve risk girdileri (#8, ADR-042).
    ..get('/admin/classes', (Request r) {
      _requireAdmin(r);
      return jsonResponse(200, {'classes': service.adminClasses()});
    })
    ..get('/admin/classes/<id>/risk', (Request r, String id) {
      _requireAdmin(r);
      return jsonResponse(200, service.classRiskInputs(id));
    })
    ..get('/admin/recovery', (Request r) {
      _requireAdmin(r);
      final rec = service.activeRecovery;
      return jsonResponse(200, {
        'active': rec != null,
        if (rec != null) ...{
          'epoch': rec.epoch,
          'startedAt': rec.startedAt.toUtc().toIso8601String(),
          'expiresAt': rec.expiresAt.toUtc().toIso8601String(),
        },
      });
    })
    ..post('/admin/recovery/end', (Request r) async {
      _requireAdmin(r);
      await service.endRecovery();
      return jsonResponse(200, {'active': false});
    })
    ..post('/classes/<id>/recovery/roster', (Request r, String id) async {
      service.requireTeacherOf(_account(r), id);
      final SignedRoster signed;
      try {
        signed = SignedRoster.fromJson(await _body(r));
      } on HubError {
        rethrow;
      } on Object {
        throw HubError.badRequest('imzalı roster bekleniyordu');
      }
      final (version, adopted) = await service.recoverRoster(id, signed);
      return jsonResponse(200, {'rosterVersion': version, 'adopted': adopted});
    })
    ..post('/classes/<id>/recovery/events', (Request r, String id) async {
      service.requireTeacherOf(_account(r), id);
      final raw = (await _body(r))['events'];
      if (raw is! List<Object?>) {
        throw HubError.badRequest('"events" listesi gerekli');
      }
      if (raw.length > maxEventsPerPage) {
        throw HubError.badRequest(
            'tek istekte en fazla $maxEventsPerPage olay');
      }
      final res = await service.recoverEvents(id, [
        for (final e in raw) Event.fromJson(e! as Map<String, Object?>),
      ]);
      return jsonResponse(200, {
        'added': res.added,
        'duplicates': res.duplicates,
        'rejected': [for (final x in res.rejected) x.toJson()],
        'lastSeq': service.lastSeq(id),
      });
    })
    ..get('/admin/teachers', (Request r) {
      _requireAdmin(r);
      return jsonResponse(200, {
        'teachers': [for (final t in service.teachers()) t.toPublicJson()],
      });
    })
    ..post('/admin/teachers', (Request r) async {
      _requireAdmin(r);
      final b = await _body(r);
      final account = await service.createTeacher(
        username: _str(b, 'username'),
        displayName: _str(b, 'displayName'),
        password: _str(b, 'password'),
        pin: _str(b, 'pin'),
      );
      return jsonResponse(201, account.toPublicJson());
    })
    ..get('/admin/gateways', (Request r) {
      _requireAdmin(r);
      return jsonResponse(200, {
        'gateways': [for (final g in sms.gateways()) g.toJson()],
      });
    })
    ..delete('/admin/gateways/<gid>', (Request r, String gid) async {
      _requireAdmin(r);
      await sms.removeGateway(gid);
      return jsonResponse(200, {'ok': true});
    })
    ..post('/sync', (Request r) async {
      final req = await _sealedBody(r, service);
      final HubSyncRequest sync;
      try {
        sync = HubSyncRequest.fromJson(req.json);
      } on Object {
        throw HubError.badRequest('eşitleme isteği geçersiz');
      }
      final res = await service.teacherSync(_account(r), sync);
      return _sealedResponse(req, res.toJson());
    })
    ..get('/classes', (Request r) {
      final classes = service.classesFor(_account(r));
      return jsonResponse(200, {
        'classes': [
          for (final c in classes)
            {
              ...c.toJson(),
              'rosterVersion': service.roster(c.id).roster.version
            },
        ],
      });
    })
    ..post('/classes', (Request r) async {
      _requireAdmin(r);
      final b = await _body(r);
      final teacherIds = b['teacherIds'];
      if (teacherIds is! List<Object?>) {
        throw HubError.badRequest('"teacherIds" listesi gerekli');
      }
      final info = await service.createClass(_str(b, 'name'), [
        for (final t in teacherIds) t! as String,
      ]);
      return jsonResponse(201, info.toJson());
    })
    ..post('/classes/<id>/teachers', (Request r, String id) async {
      _requireAdmin(r);
      final info = await service.addTeacherToClass(
        id,
        _str(await _body(r), 'teacherId'),
      );
      return jsonResponse(200, info.toJson());
    })
    ..get('/classes/<id>/roster', (Request r, String id) {
      service.requireTeacherOf(_account(r), id);
      return jsonResponse(200, service.roster(id).toJson());
    })
    ..post('/classes/<id>/members', (Request r, String id) async {
      service.requireTeacherOf(_account(r), id);
      final result = await service.addMember(id, await _body(r));
      return jsonResponse(201, {
        'member': result.member.toJson(),
        'rosterVersion': result.roster.roster.version,
        if (result.inviteCode != null) 'inviteCode': result.inviteCode,
        if (result.inviteExpiresAt != null)
          'inviteExpiresAt': result.inviteExpiresAt!.toIso8601String(),
      });
    })
    ..delete('/classes/<id>/members/<personId>', (
      Request r,
      String id,
      String personId,
    ) async {
      service.requireTeacherOf(_account(r), id);
      final signed = await service.removeMember(id, personId);
      return jsonResponse(200, {'rosterVersion': signed.roster.version});
    })
    // Veli dili ve iletişim tercihi (#9, ADR-042).
    ..patch('/classes/<id>/members/<personId>', (
      Request r,
      String id,
      String personId,
    ) async {
      service.requireTeacherOf(_account(r), id);
      final (member, signed) =
          await service.updateGuardian(id, personId, await _body(r));
      return jsonResponse(200, {
        'member': member.toJson(),
        'roster': signed.toJson(),
      });
    })
    // Davet kodunu yenileme (#9, ADR-042).
    ..post('/classes/<id>/members/<personId>/invite', (
      Request r,
      String id,
      String personId,
    ) async {
      service.requireTeacherOf(_account(r), id);
      final (code, expiresAt) = await service.renewInvite(id, personId);
      return jsonResponse(200, {
        'inviteCode': code,
        'inviteExpiresAt': expiresAt.toIso8601String(),
      });
    })
    // --- Veli telefonları ve SMS kuyruğu (Adım 8, ADR-040)
    ..get('/classes/<id>/phones', (Request r, String id) {
      return jsonResponse(200, {'phones': sms.maskedPhones(_account(r), id)});
    })
    ..put('/classes/<id>/members/<personId>/phone', (
      Request r,
      String id,
      String personId,
    ) async {
      final masked = await sms.setPhone(
        _account(r),
        id,
        personId,
        _str(await _body(r), 'phone'),
      );
      return jsonResponse(200, {'phone': masked});
    })
    ..delete('/classes/<id>/members/<personId>/phone', (
      Request r,
      String id,
      String personId,
    ) async {
      await sms.deletePhone(_account(r), id, personId);
      return jsonResponse(200, {'ok': true});
    })
    ..get('/classes/<id>/sms', (Request r, String id) {
      return jsonResponse(200, {'messages': sms.list(_account(r), id)});
    })
    ..post('/classes/<id>/sms', (Request r, String id) async {
      final b = await _body(r);
      final ids = b['studentIds'];
      if (ids is! List<Object?>) {
        throw HubError.badRequest('"studentIds" listesi gerekli');
      }
      final result = await sms.createDrafts(
        _account(r),
        id,
        [for (final s in ids) s! as String],
        term: _term(b),
      );
      return jsonResponse(201, result);
    })
    ..post('/classes/<id>/sms/<smsId>/<action>', (
      Request r,
      String id,
      String smsId,
      String action,
    ) async {
      final account = _account(r);
      final view = switch (action) {
        'approve' => await sms.approve(account, id, smsId),
        'cancel' => await sms.cancel(account, id, smsId),
        'retry' => await sms.retry(account, id, smsId),
        _ => throw HubError.notFound('bulunamadı'),
      };
      return jsonResponse(200, view);
    })
    ..post('/classes/<id>/events', (Request r, String id) async {
      final account = _account(r);
      service.requireTeacherOf(account, id);
      final raw = (await _body(r))['events'];
      if (raw is! List<Object?>) {
        throw HubError.badRequest('"events" listesi gerekli');
      }
      if (raw.length > maxEventsPerPage) {
        throw HubError.badRequest(
            'tek istekte en fazla $maxEventsPerPage olay');
      }
      final events = [
        for (final e in raw) Event.fromJson(e! as Map<String, Object?>),
      ];
      final s = await service.appendEvents(id, events, sender: account);
      return jsonResponse(200, {
        'added': s.added,
        'duplicates': s.duplicates,
        'lastSeq': s.lastSeq,
      });
    })
    ..get('/ai/status', (Request r) async {
      _account(r);
      return jsonResponse(200, await hub.ai.status());
    })
    ..post('/classes/<id>/ai', (Request r, String id) async {
      service.requireTeacherOf(_account(r), id);
      final result = await hub.ai.generate(id, await _body(r));
      return jsonResponse(200, result.toJson());
    })
    ..get('/classes/<id>/events', (Request r, String id) {
      service.requireTeacherOf(_account(r), id);
      final since = int.tryParse(r.url.queryParameters['since'] ?? '0');
      if (since == null || since < 0) {
        throw HubError.badRequest(
            '"since" negatif olmayan bir tam sayı olmalı');
      }
      final all = service.eventsSince(id, since);
      final page = all.take(maxEventsPerPage).toList();
      return jsonResponse(200, {
        'events': [for (final e in page) e.toJson()],
        'lastSeq': service.lastSeq(id),
        'hasMore': all.length > page.length,
      });
    });

  final authed = const Pipeline()
      .addMiddleware(_authenticate(service))
      .addHandler(private.call);

  final api = Cascade().add(public.call).add(authed).handler;

  // [A] Web öğretmen masaüstü (ADR-030): API dışı yollar web dosyalarıdır.
  final root = Router(notFoundHandler: createWebHandler(fallback: _notFound))
    ..get('/health', (Request _) => jsonResponse(200, healthJson()))
    ..mount('/api/v1/', api);

  return const Pipeline()
      .addMiddleware(_errors())
      .addMiddleware(_securityHeaders())
      .addHandler(root.call);
}

Response _notFound(Request _) => _error(404, 'not_found', 'bulunamadı');

Middleware _securityHeaders() => (inner) => (request) async {
      final response = await inner(request);
      return response.change(
        headers: {
          'x-content-type-options': 'nosniff',
          'referrer-policy': 'no-referrer'
        },
      );
    };

/// Düz HTTP işleyicisi: yalnızca CA sertifikası ve parmak izi sayfası.
///
/// Cihaz henüz CA'ya güvenmediği için ilk adım HTTP'dir. İndirilen sertifikanın
/// doğruluğu QR'daki veya bu sayfadaki parmak iziyle karşılaştırılarak sağlanır.
Handler createBootstrapHandler(HubRuntime hub) {
  final router = Router(notFoundHandler: _notFound)
    ..get('/health', (Request _) => jsonResponse(200, healthJson()))
    ..get(
      '/ca.pem',
      (Request _) => Response.ok(
        hub.ca.cert.pem,
        headers: {
          'content-type': 'application/x-pem-file',
          'content-disposition': 'attachment; filename="lumen-ca.pem"',
        },
      ),
    )
    ..get(
      '/ca.crt',
      (Request _) => Response.ok(
        hub.ca.cert.der,
        headers: {
          'content-type': 'application/x-x509-ca-cert',
          'content-disposition': 'attachment; filename="lumen-ca.crt"',
        },
      ),
    )
    ..get(
      '/',
      (Request _) => Response.ok(
        _bootstrapPage(hub.info),
        headers: {
          'content-type': 'text/html; charset=utf-8',
          'content-security-policy':
              "default-src 'none'; style-src 'unsafe-inline'",
        },
      ),
    );
  return router.call;
}

String _escape(String s) => const HtmlEscape().convert(s);

String _bootstrapPage(HubInfo info) => '''<!DOCTYPE html>
<html lang="tr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Lumen Hub — ${_escape(info.schoolName)}</title>
<style>
body{font-family:system-ui,sans-serif;max-width:40rem;margin:2rem auto;padding:0 1rem;line-height:1.5}
code{display:block;word-break:break-all;background:#f3f3f3;padding:.75rem;border-radius:.5rem;font-size:.95rem}
a.button{display:inline-block;margin:.25rem .5rem .25rem 0;padding:.6rem 1rem;border-radius:.5rem;background:#1f5fbf;color:#fff;text-decoration:none}
</style>
</head>
<body>
<h1>Lumen Hub</h1>
<p>${_escape(info.schoolName)}</p>
<h2>1. Okul sertifikasını indirin</h2>
<p><a class="button" href="/ca.crt">Android / Windows (.crt)</a><a class="button" href="/ca.pem">Diğer (.pem)</a></p>
<h2>2. Parmak izini karşılaştırın</h2>
<p>Yüklemeden önce bu değerin öğretmeninizin gösterdiği QR koddaki değerle aynı olduğundan emin olun:</p>
<code>${_escape(info.caFingerprint)}</code>
</body>
</html>
''';
