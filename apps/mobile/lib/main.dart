import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'src/app.dart';
import 'src/app_controller.dart';
import 'src/auth/sign_in.dart';
import 'src/storage/db_key_store.dart';
import 'src/storage/local_db.dart';
import 'src/storage/local_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dir = await getApplicationSupportDirectory();
  final db = await LocalDb.openWith('${dir.path}/lumen.db', SecureDbKeyStore());
  final store = LocalStore(db);
  final controller = AppController(store: store, access: AccessService(store));
  runApp(LumenApp(controller: controller));
  // Açılışta hub'a ulaşılabiliyor mu bakılır; ağ yoksa uygulama yine çalışır.
  await controller.checkHub();
}
