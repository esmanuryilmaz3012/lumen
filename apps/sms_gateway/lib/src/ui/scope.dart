import 'package:flutter/widgets.dart';
import 'package:lumen_core/lumen_core.dart';

import '../gateway_controller.dart';

/// Uygulama durumunu ağaca verir; dil değişince ekranlar yenilenir.
class GatewayScope extends InheritedNotifier<GatewayController> {
  const GatewayScope({
    super.key,
    required GatewayController controller,
    required super.child,
  }) : super(notifier: controller);

  static GatewayController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GatewayScope>()!.notifier!;
}

extension Translate on BuildContext {
  String t(String key, [Map<String, Object> params = const {}]) =>
      translate(key, GatewayScope.of(this).languageCode, params: params);
}
