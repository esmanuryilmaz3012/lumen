import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_mobile/src/app.dart';
import 'package:lumen_mobile/src/app_controller.dart';
import 'package:lumen_mobile/src/hub/hub_discovery.dart';
import 'package:lumen_mobile/src/i18n/i18n.dart';
import 'package:lumen_mobile/src/storage/local_store.dart';
import 'package:lumen_mobile/src/ui/home_screen.dart';
import 'package:lumen_mobile/src/ui/hub_setup_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  late DeviceFixture dev;
  late AppController app;

  setUp(() async {
    dev = await DeviceFixture.create();
    app = AppController(store: dev.store, access: dev.access);
  });

  tearDown(() => dev.dispose());

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(LumenApp(controller: app));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'ana ekran: 3 giriş kartı + yönetici, hub ve eşitle butonları, dil, ağ',
    (tester) async {
      await pump(tester);
      for (final role in ['teacher', 'student', 'guardian', 'admin']) {
        expect(find.byKey(Key('role-$role')), findsOneWidget);
      }
      expect(find.byKey(const Key('hub-setup')), findsOneWidget);
      expect(find.byKey(const Key('sync')), findsOneWidget);
      expect(find.byKey(const Key('lang-button')), findsOneWidget);
      expect(find.byKey(const Key('network-status')), findsOneWidget);
      expect(find.text('Öğretmen'), findsOneWidget);
      expect(find.text('Hub bağlı değil'), findsOneWidget);
      expect(find.text('Henüz eşitlenmedi'), findsOneWidget);
    },
  );

  testWidgets(
    'ağdaki hub seçilince yalnızca adres dolar, parmak izi boş kalır',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        AppScope(
          controller: app,
          child: MaterialApp(
            home: HubSetupScreen(
              discovery: () async => const [
                DiscoveredHub(
                  hubId: 'hub-1',
                  schoolName: 'Deneme Okulu',
                  fingerprintPrefix: 'ab12cd34ef56ab78',
                  port: 8443,
                  addresses: ['192.168.1.20'],
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('discover')));
      await tester.pumpAndSettle();
      expect(find.textContaining('AB12CD34EF56AB78'), findsOneWidget);
      await tester.tap(find.byKey(const Key('found-hub-1-192.168.1.20')));
      await tester.pumpAndSettle();
      final address = tester.widget<TextField>(
        find.byKey(const Key('address')),
      );
      final fp = tester.widget<TextField>(find.byKey(const Key('fingerprint')));
      expect(address.controller!.text, '192.168.1.20');
      expect(
        fp.controller!.text,
        isEmpty,
        reason: 'kimliği kullanıcı doğrular',
      );
    },
  );

  testWidgets('Arapça seçilince metinler Arapça ve yön sağdan sola', (
    tester,
  ) async {
    await pump(tester);
    expect(
      Directionality.of(tester.element(find.byKey(const Key('sync')))),
      TextDirection.ltr,
    );
    await tester.tap(find.byKey(const Key('lang-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('lang-ar')).last);
    await tester.pumpAndSettle();

    expect(find.text(translate(I18nKeys.roleTeacher, 'ar')), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byKey(const Key('sync')))),
      TextDirection.rtl,
    );
    expect(dev.store.language, 'ar');
  });

  test('Arapça tarih rakamları Latin rakamlarına çekilir', () {
    expect(latinDigits('١٩ ديسمبر ٢٠٢٦ 7:35'), '19 ديسمبر 2026 7:35');
    expect(latinDigits('19.12.2026'), '19.12.2026');
  });

  testWidgets('dil seçimi yeniden açılışta korunur', (tester) async {
    app.setLanguage('en');
    final reopened = AppController(store: dev.store, access: dev.access);
    app = reopened;
    await pump(tester);
    expect(find.text('Teacher'), findsOneWidget);
  });

  testWidgets('hub yokken eşitle: önce hub\'a bağlanın', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('sync')));
    await tester.pumpAndSettle();
    expect(find.text(translate(I18nKeys.syncNeedsHub, 'tr')), findsOneWidget);
  });

  testWidgets('aktivasyon: KVKK metni görünür ve onay zorunlu', (tester) async {
    dev.store.savePairing(
      HubPairing(
        hubId: 'hub-1',
        schoolName: 'Deneme',
        url: Uri.parse('https://127.0.0.1:1'),
        caPem: '',
        caFingerprint: 'x',
        rosterPublicKey: '',
        rosterKeyId: '',
      ),
    );
    await pump(tester);
    await tester.tap(find.byKey(const Key('role-student')));
    await tester.pumpAndSettle();
    expect(find.text(translate(I18nKeys.authNoAccount, 'tr')), findsOneWidget);
    await tester.tap(find.byKey(const Key('new-account')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('kvkk')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('invite-code')), '123456');
    await tester.enterText(find.byKey(const Key('new-pin')), '2468');
    await tester.enterText(find.byKey(const Key('repeat-pin')), '2468');
    await tester.ensureVisible(find.byKey(const Key('submit')));
    await tester.tap(find.byKey(const Key('submit')));
    await tester.pumpAndSettle();
    expect(find.text(translate(I18nKeys.kvkkMustAccept, 'tr')), findsOneWidget);
  });

  test('başka bir okulun hub\'ına geçince eski eşitleme bilgisi silinir', () {
    HubPairing hub(String id) => HubPairing(
      hubId: id,
      schoolName: 'Okul $id',
      url: Uri.parse('https://127.0.0.1:1'),
      caPem: '',
      caFingerprint: 'x',
      rosterPublicKey: '',
      rosterKeyId: '',
    );
    app.commitPairing(hub('hub-1'));
    dev.store.markSynced(DateTime.utc(2026, 12, 20), SyncPath.lan);

    app.commitPairing(hub('hub-1'));
    expect(dev.store.lastSync, isNotNull, reason: 'aynı hub: bilgi kalır');

    app.commitPairing(hub('hub-2'));
    expect(dev.store.lastSync, isNull);
    expect(dev.store.lastSyncPath, isNull);
    expect(dev.store.pairing!.hubId, 'hub-2');
  });
}
