import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_sms_gateway/src/gateway_controller.dart';
import 'package:lumen_sms_gateway/src/gateway_engine.dart';
import 'package:lumen_sms_gateway/src/hub/gateway_client.dart';
import 'package:lumen_sms_gateway/src/hub/gateway_pairing.dart';
import 'package:lumen_sms_gateway/src/storage/gateway_store.dart';
import 'package:lumen_sms_gateway/src/ui/app.dart';
import 'package:material_ui/material_ui.dart';

import 'gateway_e2e_test.dart' show FakeSender;

GatewayController controller({PairFn? pair}) => GatewayController(
  store: MemoryGatewayStore(),
  sender: FakeSender(),
  pair: pair ?? (_) async => throw PairingError(PairingProblem.rejected),
);

void main() {
  testWidgets('eşleşme ekranı Türkçe açılır, Arapça\'da sağdan sola döner', (
    tester,
  ) async {
    final c = controller();
    await tester.pumpWidget(GatewayApp(controller: c));
    expect(
      find.text(translate(SmsAiKeys.gatewayPairScan, 'tr')),
      findsOneWidget,
    );

    await c.setLanguage('ar');
    await tester.pumpAndSettle();
    expect(
      find.text(translate(SmsAiKeys.gatewayPairScan, 'ar')),
      findsOneWidget,
    );
    final dir = Directionality.of(
      tester.element(find.text(translate(SmsAiKeys.gatewayTitle, 'ar'))),
    );
    expect(dir, TextDirection.rtl);
  });

  testWidgets('geçersiz QR hata gösterir', (tester) async {
    final c = controller();
    await tester.pumpWidget(GatewayApp(controller: c));
    await c.pairFromQr('{"v":1}');
    await tester.pump();
    expect(find.byKey(const Key('pairingError')), findsOneWidget);
    expect(
      find.text(translate(SmsAiKeys.gatewayErrorInvalidCode, 'tr')),
      findsOneWidget,
    );
  });

  testWidgets('elle girişte hub reddi gösterilir', (tester) async {
    tester.view
      ..physicalSize = const Size(800, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = controller();
    await tester.pumpWidget(GatewayApp(controller: c));
    await tester.tap(find.text(translate(SmsAiKeys.gatewayPairManual, 'tr')));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '192.168.1.20');
    await tester.enterText(fields.at(1), List.filled(32, 'ab').join(':'));
    await tester.enterText(fields.at(2), '1234 5678');
    final submit = find.text(translate(SmsAiKeys.gatewayPairSubmit, 'tr'));
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(
      find.text(translate(SmsAiKeys.gatewayErrorRejected, 'tr')),
      findsOneWidget,
    );
  });

  testWidgets('durum ekranı sayaçları ve maskeli numarayı gösterir', (
    tester,
  ) async {
    final c = controller()
      ..config = GatewayConfig(
        hubUrl: Uri.parse('https://192.168.1.20:8443'),
        caPem: '',
        hubId: 'hub-1',
        schoolName: 'Deneme Okulu',
        gatewayId: 'gw-1',
        token: 't',
      )
      ..hasPermission = true
      ..lastState = CycleState.ok
      ..log = [
        SendRecord(
          id: 'a',
          sent: true,
          at: DateTime.utc(2026, 12, 20, 9),
          maskedPhone: '+90 5** *** **67',
          reported: true,
        ),
        SendRecord(
          id: 'b',
          sent: false,
          reason: 'no_service',
          at: DateTime.utc(2026, 12, 20, 9, 5),
          maskedPhone: '+90 5** *** **12',
          reported: true,
        ),
      ];
    await tester.pumpWidget(GatewayApp(controller: c));
    expect(find.text('Hub\'a bağlı: Deneme Okulu'), findsOneWidget);
    expect(find.text('Gönderilen: 1'), findsOneWidget);
    expect(find.text('Hatalı: 1'), findsOneWidget);
    expect(find.text('+90 5** *** **67'), findsOneWidget);
    expect(
      find.text('Gönderilemedi: gateway telefonunda şebeke yok.'),
      findsOneWidget,
    );
    expect(
      find.text(translate(SmsAiKeys.gatewayPermissionNeeded, 'tr')),
      findsNothing,
    );
  });

  testWidgets('izin yoksa izin kartı görünür', (tester) async {
    final c = controller()
      ..config = GatewayConfig(
        hubUrl: Uri.parse('https://192.168.1.20:8443'),
        caPem: '',
        hubId: 'hub-1',
        schoolName: 'Okul',
        gatewayId: 'gw-1',
        token: 't',
      );
    await tester.pumpWidget(GatewayApp(controller: c));
    expect(
      find.text(translate(SmsAiKeys.gatewayPermissionGrant, 'tr')),
      findsOneWidget,
    );
  });
}
