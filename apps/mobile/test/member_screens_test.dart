/// Öğrenci ve veli ekranları (Adım 10, ADR-019), gerçek hub ile: öğretmen
/// yazar ve eşitler; öğrenci ve veli cihazları davet koduyla etkinleşip
/// kesitlerini alır. Ekranlar sonra çevrimdışı çalışır.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_mobile/src/app_controller.dart';
import 'package:lumen_mobile/src/auth/sign_in.dart';
import 'package:lumen_mobile/src/hub/pairing.dart';
import 'package:lumen_mobile/src/i18n/i18n.dart';
import 'package:lumen_mobile/src/ui/role_home_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

class _RealHttp extends HttpOverrides {}

void main() {
  late HubFixture hub;
  late String classId;
  late DeviceFixture teacherDev;
  late DeviceFixture studentDev;
  late DeviceFixture guardianDev;
  late ActiveSession teacher;
  late ActiveSession student;
  late ActiveSession guardian;
  final today = DateTime(2026, 12, 21, 9);

  (String, Map<String, Object?>) absent(String sid, String day) => (
    EventTypes.attendance,
    {'studentId': sid, 'date': day, 'status': 'absent'},
  );
  (String, Map<String, Object?>) exam(
    String sid,
    String examId,
    String day,
    num score,
    String title,
  ) => (
    EventTypes.examResult,
    {
      'studentId': sid,
      'examId': examId,
      'date': day,
      'score': score,
      'maxScore': 100,
      'title': title,
    },
  );

  setUp(() async {
    await HttpOverrides.runWithHttpOverrides(() async {
      hub = await HubFixture.start();
      classId = await hub.classWithTeacher();
      final codes = <String, String>{};
      for (final (id, name) in [
        ('s-a', 'Ali'),
        ('s-b', 'Banu'),
        ('s-c', 'Cem'),
      ]) {
        codes[id] = (await hub.addMember(classId, {
          'id': id,
          'role': 'student',
          'displayName': name,
        }))!;
      }
      final guardianCode = (await hub.addMember(classId, {
        'id': 'v-a',
        'role': 'guardian',
        'displayName': 'Ali ve Cem\'in velisi',
        'linkedStudentIds': ['s-a', 's-c'],
      }))!;

      teacherDev = await DeviceFixture.create();
      teacherDev.store.savePairing(await pairWithHub(hub.code));
      teacher = await teacherDev.access.teacherLogin(
        'ayse',
        'ogretmen-sifre',
        '1234',
      );
      await teacherDev.access.recordEvents(teacher.account, classId, [
        // Ali: 12 gün (sarı), Banu: 25 gün (kırmızı). Ekim: trend dışı.
        for (var i = 1; i <= 12; i++)
          absent('s-a', '2026-10-${i.toString().padLeft(2, '0')}'),
        for (var i = 1; i <= 25; i++)
          absent('s-b', '2026-10-${i.toString().padLeft(2, '0')}'),
        exam('s-a', 'x1', '2026-11-02', 80, 'Matematik 1'),
        exam('s-b', 'x1', '2026-11-02', 30, 'Matematik 1'),
        exam('s-c', 'x1', '2026-11-02', 95, 'Matematik 1'),
        exam('s-a', 'x2', '2026-12-01', 55, 'Fen 1'),
        (
          EventTypes.meeting,
          {'studentId': 's-b', 'date': '2026-11-03', 'note': 'GİZLİ NOT'},
        ),
        (
          EventTypes.assignment,
          {'classId': classId, 'title': 'Kesirler', 'dueDate': '2026-12-28'},
        ),
        (
          EventTypes.lessonNote,
          {
            'classId': classId,
            'title': 'Kesirlere giriş',
            'body': 'Pay ve payda',
            'youtubeUrl': 'https://youtu.be/dQw4w9WgXcQ',
          },
        ),
      ]);
      await teacherDev.access.sync();

      studentDev = await DeviceFixture.create();
      studentDev.store.savePairing(await pairWithHub(hub.code));
      student = await studentDev.access.activate(codes['s-a']!, '2468');

      guardianDev = await DeviceFixture.create();
      guardianDev.store.savePairing(await pairWithHub(hub.code));
      guardian = await guardianDev.access.activate(guardianCode, '1357');
    }, _RealHttp());
  });

  tearDown(() async {
    for (final d in [teacherDev, studentDev, guardianDev]) {
      await d.dispose();
    }
    await hub.dispose();
  });

  AppController controller(DeviceFixture d, ActiveSession s) =>
      AppController(store: d.store, access: d.access, now: () => today)
        ..open(s);

  group('veri (gerçek hub)', () {
    test('öğrenci ve velinin ışığı öğretmen cihazındakiyle aynı', () {
      final t = {
        for (final s in controller(teacherDev, teacher).classRisk(classId))
          s.studentId: s,
      };
      final st = controller(studentDev, student).memberView('s-a');
      expect(st.status.overall, t['s-a']!.overall);
      expect(st.status.reasonKeys, t['s-a']!.reasonKeys);
      expect(st.status.scoreText('tr'), t['s-a']!.scoreText('tr'));
      expect(st.attendance.absenceDays, 12);
      expect(st.attendance.remainingAllowance, 18);
      expect(st.exams.map((e) => e.title), ['Fen 1', 'Matematik 1']);

      final g = controller(guardianDev, guardian);
      for (final sid in ['s-a', 's-c']) {
        expect(g.memberView(sid).status.overall, t[sid]!.overall, reason: sid);
      }
    });

    test(
      'öğrenci yalnızca kendini, veli yalnızca bağlı öğrencilerini görür',
      () {
        final s = controller(studentDev, student);
        expect([for (final m in s.memberStudents()) m.id], ['s-a']);
        final g = controller(guardianDev, guardian);
        expect([for (final m in g.memberStudents()) m.id], ['s-a', 's-c']);

        // Kesitte başka öğrencinin olayı yok (ADR-010).
        final studentIds = {
          for (final e in s.memberSlice()!.events) ?e.studentId,
        };
        expect(studentIds, {'s-a'});
        final guardianIds = {
          for (final e in g.memberSlice()!.events) ?e.studentId,
        };
        expect(guardianIds, {'s-a', 's-c'});
        // Sınıf geneli içerik ikisinde de var.
        for (final c in [s, g]) {
          final log = EventLog(c.memberSlice()!.events);
          expect(assignmentsOf(log), hasLength(1));
          expect(lessonNotesOf(log), hasLength(1));
        }
      },
    );
  });

  Future<void> pump(WidgetTester tester, AppController app) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppScope(
        controller: app,
        child: const MaterialApp(home: RoleHomeScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> reveal(WidgetTester tester, Finder f) async {
    if (f.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        f,
        200,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(f);
  }

  group('öğrenci ekranı', () {
    testWidgets('sade ışık, kalan hak, ödev ve ders notu; skor yok', (
      tester,
    ) async {
      final app = controller(studentDev, student);
      await pump(tester, app);

      expect(find.byKey(const Key('student-home')), findsOneWidget);
      expect(find.byKey(const Key('data-as-of')), findsOneWidget);
      expect(find.textContaining('Bilgiler şu tarihe kadar'), findsOneWidget);
      // Işık ve neden, öğretmenle aynı hesaptan (12 gün, görüşme yok).
      final status = app.memberView('s-a').status;
      expect(status.overall, Light.red, reason: 'görüşme yok → kırmızı');
      expect(find.byKey(const Key('light-simple')), findsOneWidget);
      expect(find.byKey(const Key('lamp-red-on')), findsOneWidget);
      expect(
        find.text(translate(status.primaryReasonKey, 'tr')),
        findsOneWidget,
      );
      // Öğrenci ekranında skor ve parametre ışıkları yok.
      expect(find.byKey(const Key('light-absence')), findsNothing);
      expect(find.byKey(const Key('light-meeting')), findsNothing);
      expect(find.textContaining('Skor'), findsNothing);

      await reveal(tester, find.byKey(const Key('student-allowance')));
      expect(find.text('12 gün gelmedin'), findsOneWidget);
      expect(find.text('Kalan hakkın: 18 gün'), findsOneWidget);

      await reveal(tester, find.text('Kesirler'));
      expect(find.text('Kesirler'), findsOneWidget);
      await reveal(tester, find.text('Kesirlere giriş'));
      expect(find.text('Pay ve payda'), findsOneWidget);
      // Başka öğrencinin adı ekranda yok.
      expect(find.textContaining('Banu'), findsNothing);
      expect(find.textContaining('Cem'), findsNothing);
    });
    // Hub kapalıyken: widget testlerinde her HTTP isteği sahte 400 alır;
    // yukarıdaki ekran zaten hub'a ulaşamadan çizilir.
  });

  group('veli ekranı', () {
    testWidgets('tam risk görünümü, analiz ve kaynak etiketi; çocuk seçici', (
      tester,
    ) async {
      await pump(tester, controller(guardianDev, guardian));

      expect(find.byKey(const Key('guardian-home')), findsOneWidget);
      expect(find.byKey(const Key('child-s-a')), findsOneWidget);
      expect(find.byKey(const Key('child-s-c')), findsOneWidget);
      expect(find.byKey(const Key('child-s-b')), findsNothing);
      expect(find.textContaining('Banu'), findsNothing);

      // Öğretmenle aynı görünüm: genel ışık + üç parametre ışığı + skor.
      expect(find.byKey(const Key('light-overall')), findsOneWidget);
      expect(find.byKey(const Key('light-absence')), findsOneWidget);
      expect(find.byKey(const Key('light-exam')), findsOneWidget);
      expect(find.byKey(const Key('light-meeting')), findsOneWidget);

      await reveal(tester, find.byKey(const Key('absence-explanation')));
      expect(find.text('Bu dönem: 12 gün · Kalan hak: 18 gün'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('absence-explanation')),
          matching: find.text('Kaynak: şablon'),
        ),
        findsOneWidget,
      );

      await reveal(tester, find.byKey(const Key('exam-explanation')));
      expect(find.text('Fen 1'), findsOneWidget);
      expect(find.text('55 / 100 · %55'), findsOneWidget);
      expect(
        find.text(
          'Bu dönem 2 sınavın ortalaması %68. '
          'Son sınavda bir öncekine göre 25 puan düşüş var.',
        ),
        findsOneWidget,
      );

      // Cem'e geç.
      await tester.scrollUntilVisible(
        find.byKey(const Key('child-s-c')),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('child-s-c')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const Key('child-name'))).data,
        'Cem',
      );
      await reveal(tester, find.byKey(const Key('exam-x1')));
      expect(find.text('95 / 100 · %95'), findsOneWidget);
    });
  });
}
