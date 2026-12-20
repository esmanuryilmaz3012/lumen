/// Lumen Hub: okul bilgisayarında çalışan yerel sunucu.
///
/// - [setupHub]: ilk kurulum (anahtarlar, yerel CA, admin hesabı).
/// - [HubRuntime.open]: parolayla açılış.
/// - [startHub]: HTTPS API + CA indirme için düz HTTP.
library;

import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;

import 'src/api/routes.dart';
import 'src/hub_runtime.dart';

export 'src/ai/ai_service.dart';
export 'src/ai/local_model.dart';
export 'src/backup/hub_backup.dart';
export 'src/auth/auth_service.dart'
    show usernameProblem, displayNameProblem, passwordProblem, pinProblem;
export 'src/api/routes.dart' show createApiHandler, createBootstrapHandler;
export 'src/config/hub_paths.dart';
export 'src/crypto/keystore.dart' show KdfParams;
export 'src/hub_runtime.dart';
export 'src/sms/sms_service.dart';

/// Sunucusuz işleyici; yalnızca `/health`. Testler ve sağlık kontrolü içindir.
Handler createHubHandler() => (Request request) {
      if (request.method == 'GET' && request.url.path == 'health') {
        return jsonResponse(200, healthJson());
      }
      return Response.notFound('not found');
    };

/// Çalışan hub sunucuları.
class HubServers {
  HubServers(this.https, this.http);

  final HttpServer https;
  final HttpServer http;

  Future<void> close() async {
    await https.close(force: true);
    await http.close(force: true);
  }
}

/// HTTPS ([httpsPort]) ve CA indirme için düz HTTP ([httpPort]) dinlemeye başlar.
/// Port 0 verilirse işletim sistemi boş bir port seçer (testler).
Future<HubServers> startHub(
  HubRuntime hub, {
  required InternetAddress address,
  int httpsPort = 8443,
  int httpPort = 8080,
  List<InternetAddress>? certificateAddresses,
}) async {
  final context = await hub.securityContext(addresses: certificateAddresses);
  final https = await io.serve(
    createApiHandler(hub),
    address,
    httpsPort,
    securityContext: context,
  );
  final HttpServer http;
  try {
    http = await io.serve(createBootstrapHandler(hub), address, httpPort);
  } on Object {
    await https.close(force: true);
    rethrow;
  }
  return HubServers(https, http);
}
