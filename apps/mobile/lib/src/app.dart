/// Kök widget: dil → Locale; Arapça seçilince Flutter yönü sağdan sola yapar.
library;

import 'package:material_ui/material_ui.dart';
import 'package:lumen_core/lumen_core.dart';

import 'app_controller.dart';
import 'i18n/i18n.dart';
import 'ui/home_screen.dart';

class LumenApp extends StatelessWidget {
  const LumenApp({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) => AppScope(
    controller: controller,
    child: ListenableBuilder(
      listenable: controller,
      builder: (context, _) => MaterialApp(
        title: 'Lumen',
        debugShowCheckedModeBanner: false,
        locale: Locale(controller.languageCode),
        supportedLocales: [for (final l in supportedLocales) Locale(l.code)],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: ThemeData(
          colorSchemeSeed: const Color(0xFFE8A33D),
          useMaterial3: true,
        ),
        home: const HomeScreen(),
      ),
    ),
  );
}
