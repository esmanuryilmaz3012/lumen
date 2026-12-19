/// Lumen Hub HTTP katmanı.
///
/// Bu sürüm yalnızca iskelettir: `/health` uç noktası. Kurulum, yerel CA,
/// HTTPS, olay deposu ve roster yayını Adım 3'te eklenecek.
library;

import 'dart:convert';

import 'package:lumen_core/lumen_core.dart';
import 'package:shelf/shelf.dart';

/// Hub'ın istek işleyicisini kurar. Testler sunucu açmadan doğrudan bunu çağırır.
Handler createHubHandler() {
  return const Pipeline().addHandler(_router);
}

Response _router(Request request) {
  if (request.method == 'GET' && request.url.path == 'health') {
    return Response.ok(
      jsonEncode({
        'status': 'ok',
        'coreVersion': lumenCoreVersion,
        'supportedLocales': [for (final l in supportedLocales) l.code],
      }),
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }
  return Response.notFound('not found');
}
