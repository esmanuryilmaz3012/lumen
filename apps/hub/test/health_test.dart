import 'dart:convert';

import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_hub/hub.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

void main() {
  test('/health core sürümünü ve dilleri döndürür', () async {
    final handler = createHubHandler();
    final response = await handler(
      Request('GET', Uri.parse('http://localhost/health')),
    );
    expect(response.statusCode, 200);
    final body =
        jsonDecode(await response.readAsString()) as Map<String, Object?>;
    expect(body['status'], 'ok');
    expect(body['coreVersion'], lumenCoreVersion);
    expect(body['supportedLocales'], ['tr', 'ar', 'en']);
  });

  test('bilinmeyen yol 404 döner', () async {
    final response = await createHubHandler()(
      Request('GET', Uri.parse('http://localhost/yok')),
    );
    expect(response.statusCode, 404);
  });
}
