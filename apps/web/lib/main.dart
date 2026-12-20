import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'src/app.dart';
import 'src/app_controller.dart';
import 'src/auth/web_access.dart';
import 'src/hub/web_hub_client.dart';
import 'src/platform/platform.dart';
import 'src/storage/kv_store.dart';
import 'src/storage/local_data.dart';

/// Hub erişilebilirliğinin yeniden denetlenme aralığı.
const hubCheckInterval = Duration(seconds: 20);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final raw = await openPersistentStore();
  final cipher = await openRecordCipher(raw);
  final data = await LocalData.open(EncryptedStore(raw, cipher));
  final controller = AppController(
    access: WebAccess(data, WebHubClient(browserTransport())),
    languageCode: loadLanguagePreference(),
    onLanguageSaved: saveLanguagePreference,
  );
  runApp(LumenWebApp(controller: controller));
  // Hub ve çevrimdışı mod durumu arka planda öğrenilir; ekran beklemez.
  unawaited(controller.checkHub());
  // Hub kapanır ya da geri gelirse durum çubuğu en geç 20 sn'de güncellenir.
  Timer.periodic(hubCheckInterval, (_) => unawaited(controller.checkHub()));
  unawaited(checkOfflineStatus().then(controller.setOfflineStatus));
}
