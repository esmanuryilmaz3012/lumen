import 'dart:io';

import 'package:lumen_hub/hub.dart';
import 'package:shelf/shelf_io.dart' as io;

/// Geliştirme sunucusu. Adım 3'te HTTPS ve LAN dinlemesi (0.0.0.0) eklenecek.
Future<void> main(List<String> args) async {
  final port =
      int.tryParse(Platform.environment['LUMEN_HUB_PORT'] ?? '') ?? 8080;
  final server = await io.serve(
    createHubHandler(),
    InternetAddress.loopbackIPv4,
    port,
  );
  stdout.writeln(
    'Lumen Hub dinliyor: http://${server.address.host}:${server.port}/health',
  );
}
