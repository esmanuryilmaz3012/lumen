import 'package:lumen_core/lumen_core.dart';
import 'package:material_ui/material_ui.dart';

import '../gateway_controller.dart';
import 'pair_screen.dart';
import 'scope.dart';
import 'status_screen.dart';

class GatewayApp extends StatelessWidget {
  const GatewayApp({super.key, required this.controller});

  final GatewayController controller;

  @override
  Widget build(BuildContext context) => GatewayScope(
    controller: controller,
    child: ListenableBuilder(
      listenable: controller,
      builder: (context, _) => MaterialApp(
        title: 'Lumen SMS',
        debugShowCheckedModeBanner: false,
        locale: Locale(controller.languageCode),
        supportedLocales: [for (final l in supportedLocales) Locale(l.code)],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: ThemeData(
          colorSchemeSeed: const Color(0xFF2E7D5B),
          useMaterial3: true,
        ),
        home: controller.config == null
            ? const PairScreen()
            : const StatusScreen(),
      ),
    ),
  );
}

/// Her ekranın üst çubuğundaki genel dil düğmesi (ADR-012).
class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key});

  @override
  Widget build(BuildContext context) {
    final c = GatewayScope.of(context);
    return PopupMenuButton<String>(
      icon: const Icon(Icons.translate),
      tooltip: context.t(I18nKeys.chooseLanguage),
      onSelected: c.setLanguage,
      itemBuilder: (_) => [
        for (final l in supportedLocales)
          CheckedPopupMenuItem(
            value: l.code,
            checked: l.code == c.languageCode,
            child: Text(l.nativeName),
          ),
      ],
    );
  }
}
