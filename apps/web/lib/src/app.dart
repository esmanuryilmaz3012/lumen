/// Kök widget: dil → Locale; Arapça seçilince Flutter yönü sağdan sola yapar.
library;

import 'package:material_ui/material_ui.dart';
import 'package:lumen_core/lumen_core.dart';

import 'app_controller.dart';
import 'i18n.dart';
import 'ui/classes_screen.dart';
import 'ui/login_screen.dart';

class LumenWebApp extends StatelessWidget {
  const LumenWebApp({super.key, required this.controller});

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
          // Gömülü yazı tipleri: çevrimdışıyken de Arapça ve Türkçe
          // harfler çizilir (ADR-030).
          fontFamily: 'NotoSans',
          fontFamilyFallback: const ['NotoSansArabic'],
        ),
        // Oturum açılınca sınıflar, kapanınca giriş ekranı; geri tuşuyla
        // oturumsuz ekrana dönülemez.
        home: controller.session == null
            ? const LoginScreen()
            : const ClassesScreen(),
      ),
    ),
  );
}
