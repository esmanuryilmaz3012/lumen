// A-2b: YZ görevleri gerçek hub API'siyle (süreç içinde, Katman 1 şablonu)
// ve ekranda kaynak etiketi.
import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_web/src/ai/ai_assistant.dart';
import 'package:lumen_web/src/app.dart';
import 'package:lumen_web/src/app_controller.dart';
import 'package:lumen_web/src/platform/platform.dart';
import 'package:lumen_web/src/storage/local_data.dart';
import 'package:lumen_web/src/ui/common.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  late HubFixture hub;
  late String classId;
  late String ali;

  setUp(() async {
    hub = await HubFixture.start();
    classId = await hub.classWithTeacher();
    ali = await hub.addStudent(classId, 'Ali Kaya');
    final s = hub.runtime.service;
    await s.addMember(classId, {
      'role': 'guardian',
      'displayName': 'Leyla Kaya',
      'language': 'ar',
      'linkedStudentIds': [ali],
    });
    final w = EventWriter(deviceId: 'test');
    await s.appendEvents(classId, [
      for (final (title, date, score) in [
        ('1. Yazılı', '2026-10-01', 80),
        ('2. Yazılı', '2026-11-01', 50),
      ])
        w.create(EventTypes.examResult, {
          'studentId': ali,
          'examId': 'exam-${date.replaceAll('-', '')}',
          'title': title,
          'date': date,
          'score': score,
          'maxScore': 100,
        }),
    ]);
  });
  tearDown(() async => hub.dispose());

  Future<(Browser, WebAccount)> signedIn() async {
    final b = await Browser.open(hub, clock: () => DateTime(2026, 12, 18));
    final s = await b.access.teacherLogin(
      teacherUser,
      teacherPassword,
      teacherPin,
    );
    return (b, s.account);
  }

  test('model kapalı: durum ve şablon kaynaklı sınav analizi', () async {
    final (b, a) = await signedIn();
    final ai = AiAssistant(b.access);
    final status = await ai.status(a);
    expect(status.enabled, isFalse);

    final r = await ai.generate(
      a,
      classId,
      AiTask.examAnalysis,
      locale: 'tr',
      studentId: ali,
    );
    expect(r.source, AiSource.template);
    expect(r.data['examCount'], 2);
    expect(r.data['note'], translate(SmsAiKeys.aiTeacherCheck, 'tr'));
  });

  test('veli taslağı velinin dilinde (Arapça)', () async {
    final (b, a) = await signedIn();
    final roster = b.data.classData(classId)!.roster!.roster;
    final locale = aiLocaleFor(AiTask.guardianDraft, roster, ali, 'tr');
    expect(locale, 'ar');
    expect(aiLocaleFor(AiTask.examAnalysis, roster, ali, 'tr'), 'tr');

    final r = await AiAssistant(b.access).generate(
      a,
      classId,
      AiTask.guardianDraft,
      locale: locale,
      studentId: ali,
    );
    expect(r.locale, 'ar');
    expect(r.data['text'], contains('Ali Kaya'));
  });

  test('çeviri şablonda "Çevrilmedi" etiketiyle döner', () async {
    final (b, a) = await signedIn();
    final r = await AiAssistant(b.access).generate(
      a,
      classId,
      AiTask.translate,
      locale: 'tr',
      text: 'Yarın veli toplantısı var.',
      targetLocale: 'en',
    );
    expect(r.source, AiSource.template);
    expect(r.data['translated'], isFalse);
    expect(r.data['label'], translate(SmsAiKeys.aiNotTranslated, 'en'));
  });

  test('bilinmeyen öğrenci: hub reddeder', () async {
    final (b, a) = await signedIn();
    await expectLater(
      AiAssistant(b.access).generate(
        a,
        classId,
        AiTask.absenceChecklist,
        locale: 'tr',
        studentId: 'yok',
      ),
      throwsA(isA<AiRejected>()),
    );
  });

  group('ekran', () {
    late Browser browser;
    late AppController app;

    Future<void> openClass(WidgetTester tester) async {
      browser = (await tester.runAsync(
        () => Browser.open(hub, clock: () => DateTime(2026, 12, 18)),
      ))!;
      app = AppController(access: browser.access, files: MemoryFiles());
      final session = (await tester.runAsync(
        () => browser.access.teacherLogin(
          teacherUser,
          teacherPassword,
          teacherPin,
        ),
      ))!;
      app.openSession(session);
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(LumenWebApp(controller: app));
      await tester.pumpAndSettle();
      await tester.tap(find.text(isolated('3-A')));
      await tester.pumpAndSettle();
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pumpAndSettle();
      }
    }

    testWidgets('öğrenci penceresi: kaynak etiketi ve öğretmen notu', (
      tester,
    ) async {
      await openClass(tester);
      await tester.tap(find.byKey(Key('student-$ali')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('ai-run-examAnalysis')));
      await tester.tap(find.byKey(const Key('ai-run-examAnalysis')));
      await settle(tester);
      final err = find.byKey(const Key('ai-error'));
      if (err.evaluate().isNotEmpty) fail(tester.widget<Text>(err).data!);
      expect(find.byKey(const Key('ai-result-examAnalysis')), findsOneWidget);
      expect(find.text('Kaynak: şablon'), findsOneWidget);
      expect(
        find.text(translate(SmsAiKeys.aiTeacherCheck, 'tr')),
        findsOneWidget,
      );

      await tester.ensureVisible(find.byKey(const Key('ai-run-guardianDraft')));
      await tester.tap(find.byKey(const Key('ai-run-guardianDraft')));
      await settle(tester);
      expect(find.byKey(const Key('ai-result-guardianDraft')), findsOneWidget);
      expect(find.byKey(const Key('ai-copy')), findsWidgets);
    });

    testWidgets('YZ sekmesi: model durumu ve çeviri etiketi', (tester) async {
      await openClass(tester);
      await tester.tap(find.byKey(const Key('tab-ai')));
      await settle(tester);
      expect(find.text(translate(WebKeys.aiStatusOff, 'tr')), findsOneWidget);

      await tester.tap(find.byKey(const Key('ai-translate-run')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('ai-translate-error')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('ai-translate-text')),
        'Yarın veli toplantısı var.',
      );
      await tester.tap(find.byKey(const Key('ai-translate-run')));
      await settle(tester);
      expect(find.byKey(const Key('ai-result-translate')), findsOneWidget);
      expect(find.text('Kaynak: şablon'), findsOneWidget);
      expect(find.text('Çevrilmedi'), findsOneWidget);
    });
  });
}
