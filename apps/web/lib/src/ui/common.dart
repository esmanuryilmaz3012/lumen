/// Ortak parçalar: dil düğmeli üst çubuk, durum şeridi, risk ışığı, mesajlar.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_ui/lumen_ui.dart';

import '../auth/web_access.dart';
import '../i18n.dart';
import '../platform/platform.dart';
import '../storage/local_data.dart';

/// Her ekranın üst çubuğundaki genel dil düğmesi (ADR-012). Diller kendi
/// adlarıyla listelenir.
class LangButton extends StatelessWidget {
  const LangButton({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return PopupMenuButton<String>(
      key: const Key('lang-button'),
      icon: const Icon(Icons.language),
      tooltip: context.t(I18nKeys.chooseLanguage),
      initialValue: app.languageCode,
      onSelected: app.setLanguage,
      itemBuilder: (_) => [
        for (final l in supportedLocales)
          PopupMenuItem(
            key: Key('lang-${l.code}'),
            value: l.code,
            child: Text(l.nativeName),
          ),
      ],
    );
  }
}

/// Dil düğmeli, altta durum şeritli standart ekran iskeleti.
class LumenScaffold extends StatelessWidget {
  const LumenScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions = const [],
    this.bottom,
  });

  final String title;
  final Widget body;
  final List<Widget> actions;
  final PreferredSizeWidget? bottom;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      centerTitle: true,
      title: Text(title),
      actions: [...actions, const LangButton(), const SizedBox(width: 8)],
      bottom: bottom,
    ),
    body: SafeArea(child: body),
    bottomNavigationBar: const StatusStrip(),
  );
}

/// Ekran gövdesi: içerik sayfanın ortasında durur; dil sağdan sola ya da
/// soldan sağa olsun, kenara yapışmaz. Geniş tablolar sığmazsa yatay kayar.
class CenteredPage extends StatelessWidget {
  const CenteredPage({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(24),
    children: [for (final c in children) c is SizedBox ? c : Center(child: c)],
  );
}

/// Ağ durumu göstergesi (§3.1): hub bağlı mı, son eşitleme ne zaman,
/// çevrimdışı mod hazır mı.
class StatusStrip extends StatelessWidget {
  const StatusStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final theme = Theme.of(context);
    final reachable = app.hubReachable;
    final offline = switch (app.offlineStatus) {
      OfflineStatus.ready => (Icons.offline_pin, WebKeys.offlineReady),
      OfflineStatus.pending => (Icons.hourglass_top, WebKeys.offlinePending),
      OfflineStatus.disabled => (Icons.warning_amber, WebKeys.offlineDisabled),
      OfflineStatus.failed => (Icons.warning_amber, WebKeys.offlineFailed),
    };
    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 24,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _item(
              reachable == true ? Icons.lan : Icons.portable_wifi_off,
              context.t(
                reachable == true
                    ? I18nKeys.hubConnected
                    : I18nKeys.hubDisconnected,
              ),
              key: const Key('hub-status'),
            ),
            _item(Icons.sync, lastSyncText(context, app.data)),
            _item(offline.$1, context.t(offline.$2)),
          ],
        ),
      ),
    );
  }

  Widget _item(IconData icon, String text, {Key? key}) => Row(
    key: key,
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 18),
      const SizedBox(width: 6),
      Flexible(child: Text(text)),
    ],
  );
}

/// "Son eşitleme: 20.12.2026 14:05 (Yerel ağ)".
/// Geniş tablo: dar pencerede yatay kayar ve kaydırma çubuğu hep görünür
/// (fareyle sürükleyerek kaydırma masaüstü web'de çalışmaz).
class WideTable extends StatefulWidget {
  const WideTable({super.key, required this.child});

  final Widget child;

  @override
  State<WideTable> createState() => _WideTableState();
}

class _WideTableState extends State<WideTable> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scrollbar(
    controller: _scroll,
    thumbVisibility: true,
    child: SingleChildScrollView(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.only(bottom: 12),
      child: widget.child,
    ),
  );
}

/// Kullanıcı verisini (ad, sınıf adı) yön yalıtımına alır: Arapça arayüzde
/// "3-A" gibi adlar "A-3" diye ters dizilmez; Arapça adlar da doğru akar.
String isolated(String s) => '\u2068$s\u2069';

/// Telefon numarası her dilde soldan sağa çizilir. Harf içermediği için
/// Arapça arayüzde sağdan sola dizilirdi ("+90 5**" → "**5 90+"); yön
/// yalıtım işaretlerini (LRI/PDI) web'in metin motoru uygulamadığından
/// numara ayrı bir metin olarak, sabit yönle çizilir.
class PhoneText extends StatelessWidget {
  const PhoneText(this.phone, {super.key, this.style});

  final String phone;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) =>
      Text(phone, textDirection: TextDirection.ltr, style: style);
}

String lastSyncText(BuildContext context, LocalData data) {
  final at = data.lastSyncAt;
  if (at == null) return context.t(I18nKeys.syncNever);
  final local = at.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  final date =
      '${two(local.day)}.${two(local.month)}.${local.year} '
      '${two(local.hour)}:${two(local.minute)}';
  final path = switch (data.lastSyncPath) {
    SyncPath.qr => I18nKeys.syncPathQr,
    SyncPath.file => I18nKeys.syncPathFile,
    _ => I18nKeys.syncPathLan,
  };
  return context.t(I18nKeys.syncLast, {'date': date, 'path': context.t(path)});
}

/// Gün gösterimi: "20.12.2026".
String dayText(String day) {
  final d = parseDay(day);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}.${two(d.month)}.${d.year}';
}

/// Işık renkleri her ekranda aynıdır (§5.1); renk yanında kelime de yazılır,
/// böylece renk körlüğünde de okunur.
/// Tablo hücresindeki risk ışığı: paylaşılan küçük trafik ışığı (ADR-018) ve
/// yanında aynı renk kelimesi ile değer. Işık her ekranda lumen_ui'dan gelir.
class RiskCell extends StatelessWidget {
  const RiskCell({super.key, required this.light, this.value});

  /// `null`: veri yok (ör. henüz sınav yok); hiçbir lamba yanmaz.
  final Light? light;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final code = AppScope.of(context).languageCode;
    final l = light;
    final word = l == null
        ? translate(I18nKeys.riskValueNoData, code)
        : lightWord(l, code);
    return Semantics(
      label: [word, ?value].join(', '),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TrafficLight(
            light: l,
            languageCode: code,
            size: TrafficLightSize.small,
            showWord: false,
          ),
          const SizedBox(width: 8),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                word,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: l == null ? null : LumenLightColors.text(l),
                ),
              ),
              if (value != null) Text(value!),
            ],
          ),
        ],
      ),
    );
  }
}

String signInMessage(BuildContext context, SignInError e) =>
    switch (e.problem) {
      SignInProblem.notInRoster => context.t(I18nKeys.authNotInRoster),
      SignInProblem.unreachable => context.t(I18nKeys.hubUnreachable),
      SignInProblem.invalidCredentials => context.t(
        I18nKeys.authInvalidCredentials,
      ),
      SignInProblem.hubLocked => context.t(I18nKeys.authTooManyAttempts),
      SignInProblem.invalidPin => context.t(I18nKeys.authPinRule),
      SignInProblem.rosterInvalid => context.t(WebKeys.rosterInvalid),
      SignInProblem.wrongRole => context.t(I18nKeys.authWrongRole),
      SignInProblem.hubChanged => context.t(WebKeys.hubChanged),
      SignInProblem.invalidEvent => context.t(I18nKeys.eventInvalid),
    };

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// Uzun işlem sırasında (ör. PIN özeti) ekranı kilitleyen bekleme göstergesi.
Future<T> withBusy<T>(BuildContext context, Future<T> Function() task) async {
  final nav = Navigator.of(context);
  final label = context.t(WebKeys.working);
  // Dialog görev bitince aşağıda kapatılır; dönüşü beklenmez.
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 16),
              Expanded(child: Text(label)),
            ],
          ),
        ),
      ),
    ),
  );
  // Dialog bir kare çizilsin; ağır hesap (Argon2id) ondan sonra başlasın.
  await Future<void>.delayed(const Duration(milliseconds: 50));
  try {
    return await task();
  } finally {
    nav.pop();
  }
}
