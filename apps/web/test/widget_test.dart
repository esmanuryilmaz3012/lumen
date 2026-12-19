// Ekranlar: giriş, dil düğmesi (Arapça'da sağdan sola), sınıf ve risk
// tabloları, toplu yoklama.
import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_web/src/app.dart';
import 'package:lumen_web/src/app_controller.dart';
import 'package:lumen_web/src/ui/common.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  late HubFixture hub;
  late Browser browser;
  late AppController app;
  late String classId;

  setUp(() async {
    hub = await HubFixture.start();
    classId = await hub.classWithTeacher();
    await hub.addStudent(classId, 'Ali Kaya');
    await hub.addStudent(classId, 'Zeynep Yıldız');
    browser = await Browser.open(hub);
    app = AppController(access: browser.access);
  });
  tearDown(() async => hub.dispose());

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(LumenWebApp(controller: app));
    await tester.pumpAndSettle();
  }

  testWidgets('giriş ekranı ve dil düğmesi: Arapça sağdan sola', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.text('Lumen Öğretmen Masaüstü'), findsOneWidget);
    expect(find.byKey(const Key('first-sign-in')), findsOneWidget);

    await tester.tap(find.byKey(const Key('lang-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('lang-ar')).last);
    await tester.pumpAndSettle();

    expect(app.languageCode, 'ar');
    expect(find.text(translate(WebKeys.title, 'ar')), findsOneWidget);
    final dir = Directionality.of(
      tester.element(find.byKey(const Key('first-sign-in'))),
    );
    expect(dir, TextDirection.rtl);
  });

  testWidgets('oturumla sınıf tablosu, risk tablosu ve toplu yoklama', (
    tester,
  ) async {
    final session = (await tester.runAsync(
      () =>
          browser.access.teacherLogin(teacherUser, teacherPassword, teacherPin),
    ))!;
    app.openSession(session);
    await pumpApp(tester);

    expect(find.byKey(const Key('classes-table')), findsOneWidget);
    expect(find.text(isolated('3-A')), findsOneWidget);

    await tester.tap(find.text(isolated('3-A')));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('risk-table')), findsOneWidget);
    expect(find.text(isolated('Ali Kaya')), findsOneWidget);
    expect(find.text(translate(I18nKeys.riskDisclaimer, 'tr')), findsOneWidget);

    // Öğrenciye tıklayınca paylaşılan risk görünümü açılır (ADR-018).
    final ali = find.textContaining('Ali Kaya');
    await tester.tap(ali.first);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('light-overall')), findsOneWidget);
    expect(find.byKey(const Key('light-absence')), findsOneWidget);
    await tester.tap(find.byKey(const Key('student-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('light-overall')), findsNothing);

    await tester.tap(find.byKey(const Key('tab-attendance')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('att-all-present')));
    await tester.pump();

    // Dil değişip ekran yeniden çizilse de kaydedilmemiş seçim kalır.
    app.setLanguage('en');
    await tester.pumpAndSettle();
    app.setLanguage('tr');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('att-save')), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('att-save')));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(browser.data.classData(classId)!.pending, hasLength(2));
    expect(
      browser.data.classData(classId)!.log.live(EventTypes.attendance),
      hasLength(2),
    );
  });
}
