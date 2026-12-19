/// "Hub olmadan eşitle" ekranları: seçenekler, parola kuralı, dosya denetimi,
/// QR çizimi (ADR-016). Aktarımın kendisi transfer_e2e_test.dart'ta.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_mobile/src/app_controller.dart';
import 'package:lumen_mobile/src/auth/sign_in.dart';
import 'package:lumen_mobile/src/i18n/i18n.dart';
import 'package:lumen_mobile/src/storage/local_store.dart';
import 'package:lumen_mobile/src/ui/role_home_screen.dart';
import 'package:lumen_mobile/src/ui/transfer_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  late DeviceFixture dev;
  late AppController app;

  final teacher = LocalAccount(
    id: 't-ayse',
    role: MemberRole.teacher,
    displayName: 'Ayşe Öğretmen',
    classIds: const ['3-A'],
    pinHash: 'x',
  );

  setUp(() async {
    dev = await DeviceFixture.create();
    app = AppController(store: dev.store, access: dev.access)
      ..open(ActiveSession(teacher, TokenValid()));
  });

  tearDown(() => dev.dispose());

  Future<void> pump(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppScope(
        controller: app,
        child: MaterialApp(home: home),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  String errorText(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('error'))).data!;

  testWidgets('öğretmen ana ekranında "Hub olmadan eşitle" var', (
    tester,
  ) async {
    await pump(tester, const RoleHomeScreen());
    await tapKey(tester, 'transfer');
    for (final k in ['qr-receive', 'qr-send', 'file-export', 'file-import']) {
      expect(find.byKey(Key(k)), findsOneWidget);
    }
  });

  testWidgets('sertifika yoksa gönderme seçenekleri kapalı, alma açık', (
    tester,
  ) async {
    await pump(tester, const TransferMenuScreen());
    ListTile tile(String k) => tester.widget<ListTile>(find.byKey(Key(k)));
    expect(tile('qr-send').enabled, isFalse);
    expect(tile('file-export').enabled, isFalse);
    expect(tile('qr-receive').enabled, isTrue);
    expect(tile('file-import').enabled, isTrue);
    expect(
      find.text('Göndermek için önce bu telefonu bir kez hub ile eşitleyin.'),
      findsNWidgets(2),
    );
  });

  testWidgets('dosyaya aktar: parola kuralı ve tekrar denetlenir', (
    tester,
  ) async {
    await pump(tester, const FileExportScreen());
    await tester.enterText(find.byKey(const Key('password')), '1234567890');
    await tester.enterText(
      find.byKey(const Key('password-repeat')),
      '1234567890',
    );
    await tapKey(tester, 'create-file');
    expect(errorText(tester), contains('en az 10 karakter'));

    await tester.enterText(find.byKey(const Key('password')), 'mavi-kalem-42');
    await tester.enterText(
      find.byKey(const Key('password-repeat')),
      'mavi-kalem-43',
    );
    await tapKey(tester, 'create-file');
    expect(errorText(tester), 'Parolalar aynı değil.');

    // kurallar tamam; ama sertifika yok: hub ile eşitleme istenir
    await tester.enterText(
      find.byKey(const Key('password-repeat')),
      'mavi-kalem-42',
    );
    await tapKey(tester, 'create-file');
    expect(
      errorText(tester),
      'Göndermek için önce bu telefonu bir kez hub ile eşitleyin.',
    );
  });

  testWidgets('dosyadan al: .lumen olmayan dosya reddedilir', (tester) async {
    await pump(
      tester,
      FileImportScreen(
        pickFile: () async => ('notlar.txt', utf8.encode('merhaba')),
      ),
    );
    await tapKey(tester, 'pick-file');
    expect(errorText(tester), 'Seçilen dosya bir .lumen dosyası değil.');
    expect(
      tester.widget<FilledButton>(find.byKey(const Key('open-file'))).enabled,
      isFalse,
    );
  });

  testWidgets('dosyadan al: yanlış parola anlaşılır mesaj verir', (
    tester,
  ) async {
    final file = await tester.runAsync(
      () => encodeLumenFile(
        [1, 2, 3],
        'mavi-kalem-42',
        params: PasswordKdfParams.testing,
      ),
    );
    dev.store.savePairing(
      HubPairing(
        hubId: 'hub-1',
        schoolName: 'Deneme',
        url: Uri.parse('https://127.0.0.1:8443'),
        caPem: '',
        caFingerprint: 'sha256:00',
        rosterPublicKey: base64.encode(List.filled(32, 1)),
        rosterKeyId: 'k',
      ),
    );
    await pump(
      tester,
      FileImportScreen(pickFile: () async => ('a.lumen', file!)),
    );
    await tapKey(tester, 'pick-file');
    expect(find.text('a.lumen'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('password')), 'yanlis-parola');
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('open-file')));
      await Future<void>.delayed(const Duration(seconds: 2));
    });
    await tester.pumpAndSettle();
    expect(errorText(tester), 'Parola yanlış ya da dosya bozuk.');
  });

  testWidgets('QR çizimi okunur boyutta çizilir', (tester) async {
    await pump(
      tester,
      const Scaffold(
        body: Center(child: QrView('LMN1:test', key: Key('q'))),
      ),
    );
    expect(tester.getSize(find.byKey(const Key('q'))), const Size(300, 300));
  });
}
