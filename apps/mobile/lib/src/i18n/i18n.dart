/// Ekranlardaki metinler: core'daki ortak çeviriler (tr/ar/en, ADR-012).
library;

import 'package:flutter/widgets.dart';
import 'package:lumen_core/lumen_core.dart';

import '../app_controller.dart';

/// Uygulama durumunu ağaca verir; dil değişince bağlı ekranlar yenilenir.
class AppScope extends InheritedNotifier<AppController> {
  const AppScope({
    super.key,
    required AppController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

extension Translate on BuildContext {
  String t(String key, [Map<String, Object> params = const {}]) =>
      translate(key, AppScope.of(this).languageCode, params: params);
}
