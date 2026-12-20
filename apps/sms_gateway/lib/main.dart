import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'src/gateway_controller.dart';
import 'src/sms/sms_sender.dart';
import 'src/storage/gateway_store.dart';
import 'src/ui/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = GatewayController(
    store: SecureGatewayStore(),
    sender: AndroidSmsSender(),
    // Gateway okulda şarjda ve ekranı açık durur (varsayım, ADR-041).
    keepAwake: (on) => on ? WakelockPlus.enable() : WakelockPlus.disable(),
  );
  await controller.init();
  runApp(GatewayApp(controller: controller));
}
