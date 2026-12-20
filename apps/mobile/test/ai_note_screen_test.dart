/// YZ önerisi ve onaylı not (ADR-020, issue #17), gerçek hub ile: öğretmen
/// sonucu hub'dan alır, düzenleyip onaylar ve eşitler; not yalnızca ilgili
/// öğrencinin velisine (seçildiyse öğrenciye de) gider. Devamsızlık kontrol
/// listesi ve sağlık/aile ifadesi içeren metin paylaşılamaz.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_mobile/src/app_controller.dart';
import 'package:lumen_mobile/src/auth/sign_in.dart';
import 'package:lumen_mobile/src/hub/pairing.dart';
import 'package:lumen_mobile/src/i18n/i18n.dart';
import 'package:lumen_mobile/src/ui/role_home_screen.dart';
import 'package:lumen_mobile/src/ui/teacher/ai_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

class _RealHttp extends HttpOverrides {}

void main() {
  late HubFixture hub;
  late String classId;
  late DeviceFixture teacherDev;
  late DeviceFixture studentDev;
  late DeviceFixture guardianDev;
  late DeviceFixture otherGuardianDev;
  late ActiveSession teacher;
  late ActiveSession student;
  late ActiveSession guardian;
  late ActiveSession otherGuardian;
  late AppController app;
  final today = DateTime(2026, 12, 21, 9);

  Future<T> online<T>(Future<T> Function() f) =>
      HttpOverrides.runWithHttpOverrides(f, _RealHttp());

  setUp(() async {
    await online(() async {
      hub = await HubFixture.start();
      classId = await hub.classWithTeacher();
      final codes = <String, String>{};
      for (final (id, name) in [('s-a', 'Ali'), ('s-b', 'Banu')]) {
        codes[id] = (await hub.addMember(classId, {
          'id': id,
          'role': 'student',
          'displayName': name,
        }))!;
      }
      for (final (gid, sid, lang) in [
        ('v-a', 's-a', 'ar'),
        ('v-b', 's-b', 'tr'),
      ]) {
        codes[gid] = (await hub.addMember(classId, {
          'id': gid,
          'role': 'guardian',
          'displayName': '$sid velisi',
          'language': lang,
          'linkedStudentIds': [sid],
        }))!;
      }

      teacherDev = await DeviceFixture.create();
      teacherDev.store.savePairing(await pairWithHub(hub.code));
      teacher = await teacherDev.access.teacherLogin(
        'ayse',
        'ogretmen-sifre',
        '1234',
      );
      await teacherDev.access.recordEvents(teacher.account, classId, [
        for (final (id, day, score) in [
          ('x1', '2026-11-02', 80),
          ('x2', '2026-12-01', 55),
        ])
          (
            EventTypes.examResult,
            {
              'studentId': 's-a',
              'examId': id,
              'date': day,
              'score': score,
              'maxScore': 100,
              'title': 'Sınav $id',
            },
          ),
      ]);
      await teacherDev.access.sync();

      studentDev = await DeviceFixture.create();
      studentDev.store.savePairing(await pairWithHub(hub.code));
      student = await studentDev.access.activate(codes['s-a']!, '2468');
      guardianDev = await DeviceFixture.create();
      guardianDev.store.savePairing(await pairWithHub(hub.code));
      guardian = await guardianDev.access.activate(codes['v-a']!, '1357');
      otherGuardianDev = await DeviceFixture.create();
      otherGuardianDev.store.savePairing(await pairWithHub(hub.code));
      otherGuardian = await otherGuardianDev.access.activate(
        codes['v-b']!,
        '1470',
      );
    });
    app = AppController(
      store: teacherDev.store,
      access: teacherDev.access,
      now: () => today,
    )..open(teacher);
  });

  tearDown(() async {
    for (final d in [teacherDev, studentDev, guardianDev, otherGuardianDev]) {
      await d.dispose();
    }
    await hub.dispose();
  });

  AppController member(DeviceFixture d, ActiveSession s) =>
      AppController(store: d.store, access: d.access, now: () => today)
        ..open(s);

  /// Öğretmen iki not paylaşır ve eşitler; öğrenci ve veliler eşitler.
  Future<(Event, Event)> shareTwoNotes() => online(() async {
    final exam = await app.generateAi(
      classId,
      AiTask.examAnalysis,
      studentId: 's-a',
      locale: 'tr',
    );
    final forBoth = await app.shareAiNote(
      classId,
      studentId: 's-a',
      result: exam,
      text: 'Ali son sınavda biraz düştü; birlikte tekrar edelim.',
      audience: AiNoteAudience.studentGuardian,
    );
    final draft = await app.generateAi(
      classId,
      AiTask.guardianDraft,
      studentId: 's-a',
      locale: 'ar',
    );
    final forGuardian = await app.shareAiNote(
      classId,
      studentId: 's-a',
      result: draft,
      text: shareableText(draft)!,
      audience: AiNoteAudience.guardian,
    );
    await app.sync();
    for (final d in [studentDev, guardianDev, otherGuardianDev]) {
      await d.access.sync();
    }
    return (forBoth, forGuardian);
  });

  test('sonuç hub\'dan kaynak etiketiyle gelir', () async {
    final r = await online(
      () => app.generateAi(
        classId,
        AiTask.examAnalysis,
        studentId: 's-a',
        locale: 'tr',
      ),
    );
    expect(r.task, AiTask.examAnalysis);
    expect(r.source, AiSource.template);
    expect(r.locale, 'tr');
    expect(shareableText(r), isNotEmpty);
    expect(r.data['note'], isNotNull, reason: 'öğretmen doğrulamalı notu');
  });

  test('not yalnızca ilgili veliye; öğrenciye yalnızca seçildiyse', () async {
    final (forBoth, forGuardian) = await shareTwoNotes();

    final g = member(guardianDev, guardian).memberAiNotes('s-a');
    expect(g.map((n) => n.id), [forGuardian.id, forBoth.id]);
    expect(g.first.locale, 'ar');
    expect(g.first.approvedBy, teacher.account.id);
    expect(g.last.text, contains('tekrar edelim'));

    final s = member(studentDev, student).memberAiNotes('s-a');
    expect(s.map((n) => n.id), [forBoth.id]);

    final other = member(otherGuardianDev, otherGuardian);
    expect(
      other.memberSlice()!.events.map((e) => e.type),
      isNot(contains(EventTypes.aiNote)),
    );

    // Geri alma: silme olayı da kesite girer.
    await online(() async {
      await app.record(classId, [
        (EventTypes.delete, {'targetId': forBoth.id}),
      ]);
      await app.sync();
      await guardianDev.access.sync();
    });
    expect(
      member(guardianDev, guardian).memberAiNotes('s-a').map((n) => n.id),
      [forGuardian.id],
    );
  });

  test('devamsızlık kontrol listesi ve sağlık ifadesi paylaşılamaz', () async {
    final checklist = await online(
      () => app.generateAi(
        classId,
        AiTask.absenceChecklist,
        studentId: 's-a',
        locale: 'tr',
      ),
    );
    expect(shareableText(checklist), isNull);
    final invalid = throwsA(
      isA<SignInError>().having(
        (e) => e.problem,
        'problem',
        SignInProblem.invalidEvent,
      ),
    );
    await expectLater(
      app.shareAiNote(
        classId,
        studentId: 's-a',
        result: checklist,
        text: 'Ulaşım sorunu olabilir.',
        audience: AiNoteAudience.guardian,
      ),
      invalid,
    );

    final exam = await online(
      () => app.generateAi(
        classId,
        AiTask.examAnalysis,
        studentId: 's-a',
        locale: 'tr',
      ),
    );
    await expectLater(
      app.shareAiNote(
        classId,
        studentId: 's-a',
        result: exam,
        text: 'Ali hastalığı yüzünden geride kaldı.',
        audience: AiNoteAudience.guardian,
      ),
      invalid,
    );
    expect(app.teacherAiNotes(classId, 's-a'), isEmpty);
  });

  group('ekran', () {
    Future<void> pump(WidgetTester tester, AppController c, Widget home) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        AppScope(
          controller: c,
          child: MaterialApp(home: Scaffold(body: home)),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('oturum bitmişken üretilemez; neden yazılır', (tester) async {
      teacher.account
        ..token = null
        ..tokenExpiresAt = null;
      await pump(tester, app, AiScreen(classId: classId, studentId: 's-a'));
      // Varsayılan not dili velinin dilidir (Arapça).
      expect(find.text('العربية'), findsOneWidget);
      await tester.tap(find.byKey(const Key('ai-generate')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('ai-needs-hub')), findsOneWidget);
      expect(
        tester
            .widget<ButtonStyleButton>(find.byKey(const Key('ai-generate')))
            .enabled,
        isFalse,
      );
      expect(find.byKey(const Key('ai-result')), findsNothing);
    });

    group('paylaşılmış notlarla', () {
      late (Event, Event) shared;
      setUp(() async => shared = await shareTwoNotes());

      testWidgets('öğretmen paylaşılan notları görür ve geri alabilir', (
        tester,
      ) async {
        await pump(tester, app, AiScreen(classId: classId, studentId: 's-a'));
        final (forBoth, forGuardian) = shared;
        expect(find.byKey(Key('ai-note-${forBoth.id}')), findsOneWidget);
        expect(find.byKey(Key('ai-note-${forGuardian.id}')), findsOneWidget);
        await tester.tap(find.byKey(Key('ai-undo-${forBoth.id}')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('confirm-undo')));
        await tester.pumpAndSettle();
        expect(find.byKey(Key('ai-note-${forBoth.id}')), findsNothing);
        expect(app.teacherAiNotes(classId, 's-a').map((n) => n.id), [
          forGuardian.id,
        ]);
      });

      testWidgets('veli ekranında not, onay ibaresi ve kaynak etiketi', (
        tester,
      ) async {
        final c = member(guardianDev, guardian);
        await pump(tester, c, const RoleHomeScreen());
        expect(find.byKey(const Key('teacher-notes')), findsOneWidget);
        expect(find.textContaining('tekrar edelim'), findsOneWidget);
        expect(find.textContaining('Öğretmen onayladı'), findsNWidgets(2));
        expect(
          find.descendant(
            of: find.byKey(const Key('teacher-notes')),
            matching: find.byKey(const Key('source-template')),
          ),
          findsNWidgets(2),
        );
      });

      testWidgets('öğrenci yalnızca kendisine de yazılmış notu görür', (
        tester,
      ) async {
        final c = member(studentDev, student);
        await pump(tester, c, const RoleHomeScreen());
        expect(find.byKey(const Key('teacher-notes')), findsOneWidget);
        final (forBoth, forGuardian) = shared;
        expect(find.byKey(Key('teacher-note-${forBoth.id}')), findsOneWidget);
        expect(find.byKey(Key('teacher-note-${forGuardian.id}')), findsNothing);
      });
    });
  });
}
