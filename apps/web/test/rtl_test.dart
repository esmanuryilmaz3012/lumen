// A-3: her ekran Arapçada (sağdan sola) dar ve geniş pencerede taşmadan
// çizilir. Taşma (RenderFlex overflow) ve çizim hataları testi düşürür.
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
  late String classId;
  late String ali;
  late String guardianId;
  String guardian() => guardianId;

  setUp(() async {
    hub = await HubFixture.start(school: 'مدرسة لومن التجريبية');
    classId = await hub.classWithTeacher();
    ali = await hub.addStudent(classId, 'علي كايا');
    await hub.addStudent(classId, 'Zeynep Yıldız');
    final s = hub.runtime.service;
    guardianId = (await s.addMember(classId, {
      'role': 'guardian',
      'displayName': 'ليلى كايا',
      'language': 'ar',
      'contactMode': 'sms',
      'linkedStudentIds': [ali],
    })).member.id;
    final w = EventWriter(deviceId: 'test');
    await s.appendEvents(classId, [
      w.create(EventTypes.examResult, {
        'studentId': ali,
        'examId': 'exam-0000abcd',
        'title': 'الامتحان الأول',
        'date': '2026-11-02',
        'score': 40,
        'maxScore': 100,
      }),
    ]);
  });
  tearDown(() async => hub.dispose());

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  void expectRtl(WidgetTester tester) {
    final dir = Directionality.of(tester.element(find.byType(Scaffold).last));
    expect(dir, TextDirection.rtl);
  }

  for (final size in const [Size(800, 900), Size(1440, 900)]) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('giriş ve kurulum ekranları ($label)', (tester) async {
      final b = (await tester.runAsync(() => Browser.open(hub)))!;
      final app = AppController(access: b.access, files: MemoryFiles())
        ..setLanguage('ar');
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(LumenWebApp(controller: app));
      await settle(tester);
      expectRtl(tester);

      await tester.ensureVisible(find.byKey(const Key('setup-link')));
      await tester.tap(find.byKey(const Key('setup-link')));
      await settle(tester);
      expectRtl(tester);
      await tester.enterText(
        find.byKey(const Key('admin-username')),
        adminUser,
      );
      await tester.enterText(
        find.byKey(const Key('admin-password')),
        adminPassword,
      );
      await tester.enterText(find.byKey(const Key('admin-pin')), adminPin);
      await tester.tap(find.byKey(const Key('admin-sign-in')));
      for (
        var i = 0;
        i < 40 && find.byKey(const Key('setup-stepper')).evaluate().isEmpty;
        i++
      ) {
        await settle(tester);
      }
      expect(find.byKey(const Key('setup-stepper')), findsOneWidget);
      expectRtl(tester);
      for (final step in ['setup-next-0', 'setup-next-1']) {
        await tester.ensureVisible(find.byKey(Key(step)));
        await tester.tap(find.byKey(Key(step)));
        await settle(tester);
      }
      expect(find.byKey(const Key('setup-finish')), findsOneWidget);
    });

    testWidgets('sınıf ekranları ve diyaloglar ($label)', (tester) async {
      final b = (await tester.runAsync(
        () => Browser.open(hub, clock: () => DateTime(2026, 12, 18)),
      ))!;
      final app = AppController(access: b.access, files: MemoryFiles())
        ..setLanguage('ar');
      final session = (await tester.runAsync(
        () => b.access.teacherLogin(teacherUser, teacherPassword, teacherPin),
      ))!;
      app.openSession(session);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(LumenWebApp(controller: app));
      await settle(tester);
      expectRtl(tester);

      // Hub olmadan eşitle ekranı.
      await tester.tap(find.byKey(const Key('transfer')));
      await settle(tester);
      expectRtl(tester);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await settle(tester);

      await tester.tap(find.text(isolated('3-A')));
      await settle(tester);
      for (final tab in [
        'tab-risk',
        'tab-attendance',
        'tab-exams',
        'tab-sms',
        'tab-ai',
        'tab-members',
      ]) {
        await tester.ensureVisible(find.byKey(Key(tab)));
        await tester.tap(find.byKey(Key(tab)));
        await settle(tester);
        expectRtl(tester);
      }

      // Öğrenci penceresi ve YZ kartı.
      await tester.ensureVisible(find.byKey(const Key('tab-risk')));
      await tester.tap(find.byKey(const Key('tab-risk')));
      await settle(tester);
      await tester.ensureVisible(find.byKey(Key('student-$ali')));
      await tester.tap(find.byKey(Key('student-$ali')));
      await settle(tester);
      await tester.ensureVisible(find.byKey(const Key('ai-run-examAnalysis')));
      await tester.tap(find.byKey(const Key('ai-run-examAnalysis')));
      await settle(tester);
      expect(find.byKey(const Key('ai-result-examAnalysis')), findsOneWidget);
      await tester.tap(find.byKey(const Key('student-close')));
      await settle(tester);

      // Veli ekleme diyaloğu.
      await tester.ensureVisible(find.byKey(const Key('tab-members')));
      await tester.tap(find.byKey(const Key('tab-members')));
      await settle(tester);
      // SMS velisinin numarası Arapçada da soldan sağa çizilir.
      final phone = (await tester.runAsync(
        () => hub.transport(
          'PUT',
          '/api/v1/classes/$classId/members/${guardian()}/phone',
          headers: {
            'authorization': 'Bearer ${session.account.token}',
            'content-type': 'application/json',
          },
          body: '{"phone": "0500 000 00 07"}',
        ),
      ))!;
      expect(phone.status, 200);
      await tester.tap(find.byKey(const Key('tab-sms')));
      await settle(tester);
      await tester.ensureVisible(find.byKey(const Key('tab-members')));
      await tester.tap(find.byKey(const Key('tab-members')));
      await settle(tester);
      final phoneText = tester.widget<Text>(
        find.descendant(
          of: find.byKey(Key('member-phone-${guardian()}')),
          matching: find.byType(Text),
        ),
      );
      expect(phoneText.data, '+90 5** *** **07');
      expect(phoneText.textDirection, TextDirection.ltr);

      await tester.tap(find.byKey(const Key('member-add-guardian')));
      await settle(tester);
      expect(find.byKey(const Key('guardian-name')), findsOneWidget);
      expectRtl(tester);
    });
  }
}
