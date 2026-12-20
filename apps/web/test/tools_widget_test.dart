// A-2 ekranları: sınav içe aktarma önizlemesi, SMS sekmesi, sınıf raporu ve
// `.lumen` aktarım ekranı. Dosya seçme/indirme/yazdırma bellekte (MemoryFiles).
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_web/src/app.dart';
import 'package:lumen_web/src/app_controller.dart';
import 'package:lumen_web/src/platform/platform.dart';
import 'package:lumen_web/src/ui/common.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  late HubFixture hub;
  late Browser browser;
  late AppController app;
  late MemoryFiles files;
  late String classId;

  setUp(() async {
    hub = await HubFixture.start();
    classId = await hub.classWithTeacher();
    await hub.addStudent(classId, 'Ali Kaya');
    await hub.addStudent(classId, 'Zeynep Yıldız');
    browser = await Browser.open(hub);
    files = MemoryFiles(kdf: PasswordKdfParams.testing);
    app = AppController(access: browser.access, files: files);
  });
  tearDown(() async => hub.dispose());

  Future<void> openClass(WidgetTester tester, {bool enter = true}) async {
    final session = (await tester.runAsync(
      () =>
          browser.access.teacherLogin(teacherUser, teacherPassword, teacherPin),
    ))!;
    app.openSession(session);
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(LumenWebApp(controller: app));
    await tester.pumpAndSettle();
    if (!enter) return;
    await tester.tap(find.text(isolated('3-A')));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }

  /// Gerçek async işin (hub, şifreleme) bitmesini bekler.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pumpAndSettle();
    }
  }

  testWidgets('sınav içe aktarma: önizleme, düzeltme, kayıt', (tester) async {
    await openClass(tester);
    await tester.tap(find.byKey(const Key('tab-exams')));
    await tester.pumpAndSettle();
    expect(find.text(translate(I18nKeys.examNone, 'tr')), findsOneWidget);

    // Şablon: sınıfın öğrenci adlarıyla CSV.
    await tester.tap(find.byKey(const Key('exam-template')));
    await tester.pump();
    final template = utf8.decode(files.saved.single.bytes);
    expect(template, contains('"Ali Kaya";'));
    expect(files.saved.single.name, endsWith('.csv'));

    files.toPick.add(
      PickedFile(
        '1. Yazılı.csv',
        utf8.encode('Öğrenci;Not\nali kaya;45\nBilinmeyen;30\nZeynep Yıldız;'),
      ),
    );
    await tester.tap(find.byKey(const Key('exam-import')));
    await settle(tester);
    expect(find.byKey(const Key('exam-preview')), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('exam-title')))
          .controller!
          .text,
      '1. Yazılı',
    );
    expect(
      find.text(translate(WebKeys.examRowUnmatched, 'tr')),
      findsOneWidget,
    );

    // Eşleşmeyen satır varken kaydedilmez.
    await tester.tap(find.byKey(const Key('exam-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('exam-error')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('exam-exclude-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('exam-exclude-3')));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('exam-save')));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('exam-preview')), findsNothing);
    expect(find.byKey(const Key('exams-table')), findsOneWidget);

    final log = browser.data.classData(classId)!.log;
    final results = log.live(EventTypes.examResult).toList();
    expect(results, hasLength(1), reason: 'boş not yazılmaz');
    expect(results.single.data['title'], '1. Yazılı');
    expect(results.single.data['score'], 45.0);
    expect(browser.data.classData(classId)!.pending, hasLength(1));
  });

  testWidgets('sınıf raporu: önce kişisel veri uyarısı, sonra yazdırma', (
    tester,
  ) async {
    await openClass(tester);
    await tester.tap(find.byKey(const Key('report')));
    await tester.pumpAndSettle();
    expect(find.text(translate(WebKeys.reportWarning, 'tr')), findsOneWidget);
    await tester.tap(find.byKey(const Key('report-confirm')));
    await settle(tester);
    expect(files.printed, hasLength(1));
    expect(files.printed.single, contains('<bdi>Ali Kaya</bdi>'));
    expect(files.printed.single, contains('<bdi>3-A</bdi>'));
  });

  testWidgets('SMS sekmesi: boş kuyruk, hub kapalıyken hata', (tester) async {
    await openClass(tester);
    await tester.tap(find.byKey(const Key('tab-sms')));
    await settle(tester);
    expect(find.text(translate(SmsAiKeys.queueEmpty, 'tr')), findsOneWidget);
    expect(find.text(translate(SmsAiKeys.approvalNote, 'tr')), findsOneWidget);

    hub.online = false;
    await tester.tap(find.byKey(const Key('sms-refresh')));
    await settle(tester);
    expect(find.byKey(const Key('sms-error')), findsOneWidget);
  });

  testWidgets('.lumen: parola kuralı, dosya iner', (tester) async {
    await openClass(tester, enter: false);
    await tester.tap(find.byKey(const Key('transfer')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('lumen-export')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('lumen-password')), 'kisa');
    await tester.enterText(find.byKey(const Key('lumen-password2')), 'kisa');
    await tester.tap(find.byKey(const Key('lumen-password-ok')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('lumen-password-error')), findsOneWidget);

    const good = 'uzun-bir-dosya-parolasi';
    await tester.enterText(find.byKey(const Key('lumen-password')), good);
    await tester.enterText(find.byKey(const Key('lumen-password2')), good);
    await tester.tap(find.byKey(const Key('lumen-password-ok')));
    await settle(tester);
    expect(files.saved.single.name, endsWith('.lumen'));
    expect(isLumenFile(files.saved.single.bytes), isTrue);
  });
}
