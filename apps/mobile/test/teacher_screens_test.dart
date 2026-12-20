/// Öğretmen ekranları (Adım 6): sınıf listesi, yoklama dokunma akışı, geçen
/// haftadan kopyala, sınav girişi, öğrenci profilindeki trafik ışıkları,
/// görüşme ekleme; öğrenci/veli ekranı (çevrimdışı), veli rızası, içerik.
/// Roster gerçek hub'dan gelir; ekranlar çevrimdışı çalışır.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_mobile/src/app_controller.dart';
import 'package:lumen_mobile/src/hub/pairing.dart';
import 'package:lumen_mobile/src/i18n/i18n.dart';
import 'package:lumen_mobile/src/ui/role_home_screen.dart';
import 'package:lumen_mobile/src/ui/teacher/content_screen.dart';
import 'package:lumen_mobile/src/ui/transfer_screen.dart' show QrView;
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  late HubFixture hub;
  late DeviceFixture dev;
  late AppController app;
  late String classId;

  setUp(() async {
    hub = await HubFixture.start();
    classId = await hub.classWithTeacher();
    for (final (id, name) in [('s-a', 'Ali'), ('s-b', 'Banu')]) {
      await hub.addMember(classId, {
        'id': id,
        'role': 'student',
        'displayName': name,
      });
    }
    await hub.addMember(classId, {
      'id': 'v-a',
      'role': 'guardian',
      'displayName': 'Ali\'nin velisi',
      'linkedStudentIds': ['s-a'],
    });
    dev = await DeviceFixture.create();
    // Flutter test ortamı HTTP isteklerini sahte 400 ile yanıtlar; giriş
    // gerçek hub'a gerçek istemciyle yapılır. Ekranlar sonra çevrimdışıdır.
    final s = await HttpOverrides.runWithHttpOverrides(() async {
      dev.store.savePairing(await pairWithHub(hub.code));
      return dev.access.teacherLogin('ayse', 'ogretmen-sifre', '1234');
    }, _RealHttp());
    // 2026-12-14 Pazartesi: geçen haftanın kaydı.
    await dev.access.recordEvents(s.account, classId, [
      (
        EventTypes.attendance,
        {'studentId': 's-a', 'date': '2026-12-14', 'status': 'absent'},
      ),
      (
        EventTypes.attendance,
        {'studentId': 's-b', 'date': '2026-12-14', 'status': 'present'},
      ),
    ]);
    app = AppController(
      store: dev.store,
      access: dev.access,
      now: () => DateTime(2026, 12, 21, 9),
    )..open(s);
  });

  tearDown(() async {
    await dev.dispose();
    await hub.dispose();
  });

  Future<void> pump(
    WidgetTester tester, [
    Widget home = const RoleHomeScreen(),
  ]) async {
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

  /// Uzun listede henüz çizilmemiş öğeye kaydırarak ulaşır.
  Future<void> reveal(WidgetTester tester, String key) async {
    final f = find.byKey(Key(key));
    if (f.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        f,
        200,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(f);
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await reveal(tester, key);
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  /// Olay yazma gerçek kriptografi kullanır: sahte zamanın dışında beklenir.
  Future<void> tapAndWait(WidgetTester tester, String key) async {
    await reveal(tester, key);
    await tester.tap(find.byKey(Key(key)));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
  }

  Map<String, String> pendingAttendance(String day) => {
    for (final e in dev.store.pendingEvents(classId))
      if (e.type == EventTypes.attendance && e.data['date'] == day)
        e.studentId!: e.data['status']! as String,
  };

  testWidgets('ana ekranda sınıf adı ve öğrenci sayısı', (tester) async {
    await pump(tester);
    expect(find.text('Sınıflarım'), findsOneWidget);
    expect(find.text('3-A'), findsOneWidget);
    expect(find.textContaining('2 öğrenci'), findsOneWidget);
  });

  testWidgets('yoklama: tümünü geldi, birini gelmedi yap, kaydet', (
    tester,
  ) async {
    await pump(tester);
    await tapKey(tester, 'class-$classId');
    await tapKey(tester, 'open-attendance');
    expect(find.text('0/2 işaretlendi'), findsOneWidget);
    await tapKey(tester, 'all-present');
    await tapKey(tester, 'att-s-b-absent');
    expect(find.text('2/2 işaretlendi'), findsOneWidget);
    await tapAndWait(tester, 'save-attendance');
    expect(pendingAttendance('2026-12-21'), {
      's-a': 'present',
      's-b': 'absent',
    });

    // Değişiklik yoksa yeni olay yazılmaz. (Önce "Kaydedildi" bildirimi kapanır.)
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    final before = dev.store.pendingEvents(classId).length;
    await tapAndWait(tester, 'save-attendance');
    expect(dev.store.pendingEvents(classId), hasLength(before));
    expect(find.text('Kaydedilecek değişiklik yok.'), findsOneWidget);
  });

  testWidgets('geçen haftadan kopyala, kaydetmeden önce düzeltilebilir', (
    tester,
  ) async {
    await pump(tester);
    await tapKey(tester, 'class-$classId');
    await tapKey(tester, 'open-attendance');
    await tapKey(tester, 'copy-last-week');
    expect(find.text('2/2 işaretlendi'), findsOneWidget);
    await tapKey(tester, 'att-s-a'); // gelmedi → geldi
    await tapAndWait(tester, 'save-attendance');
    expect(pendingAttendance('2026-12-21'), {
      's-a': 'present',
      's-b': 'present',
    });
  });

  testWidgets('yeni sınav: ad, notlar, aralık dışı not reddedilir', (
    tester,
  ) async {
    await pump(tester);
    await tapKey(tester, 'class-$classId');
    await tapKey(tester, 'open-exams');
    expect(find.text('Henüz sınav girilmedi.'), findsOneWidget);
    await tapKey(tester, 'new-exam');
    await tester.enterText(find.byKey(const Key('exam-title')), 'Fen 1');
    await tester.enterText(find.byKey(const Key('exam-max')), '50');
    await tester.enterText(find.byKey(const Key('score-s-a')), '60');
    await tapKey(tester, 'save-exam');
    expect(find.text('Not 0 ile 50 arasında olmalı.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('score-s-a')), '42,5');
    await tapAndWait(tester, 'save-exam');
    final exams = ExamView.fromLog(dev.store.eventLog(classId)).exams();
    expect(exams.single.title, 'Fen 1');
    expect(exams.single.maxScore, 50);
    expect(
      ExamView.fromLog(dev.store.eventLog(classId))
          .scoresOf(exams.single.examId),
      {'s-a': 42.5},
    );
    expect(find.text('Fen 1'), findsOneWidget, reason: 'listeye döndü');
  });

  testWidgets('öğrenci profili: trafik ışıkları ve görüşme ekleme', (
    tester,
  ) async {
    await pump(tester);
    await tapKey(tester, 'class-$classId');
    await tapKey(tester, 'student-s-a');
    expect(find.text('Öğrenci Risk Durumu'), findsOneWidget);
    for (final k in [
      'light-overall',
      'light-absence',
      'light-exam',
      'light-meeting',
    ]) {
      expect(find.byKey(Key(k)), findsOneWidget);
    }
    expect(find.text('1 gün'), findsOneWidget, reason: '14 Aralık devamsız');
    expect(find.text('0 görüşme'), findsOneWidget);

    await tapKey(tester, 'add-meeting');
    await tester.tap(find.byKey(const Key('meeting-guardian')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ali\'nin velisi').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('meeting-note')),
      'Ödev takibi konuşuldu',
    );
    await tapAndWait(tester, 'save-meeting');

    expect(find.text('1 görüşme'), findsOneWidget, reason: 'profile döndü');
    final m = meetingsOf(dev.store.eventLog(classId), 's-a').single;
    expect(m.data['guardianId'], 'v-a');
    expect(find.textContaining('Ödev takibi konuşuldu'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5)); // bildirim kapanır
    await tester.pumpAndSettle();
    await tapKey(tester, 'delete-meeting-${m.id}');
    await tapAndWait(tester, 'confirm-delete');
    expect(meetingsOf(dev.store.eventLog(classId), 's-a'), isEmpty);
    expect(find.text('0 görüşme'), findsOneWidget);
  });

  testWidgets('hub bağlı değilken öğrenci/veli ekleme ve çıkarma kapalı', (
    tester,
  ) async {
    await pump(tester);
    await tapKey(tester, 'class-$classId');
    await tapKey(tester, 'open-students');
    expect(find.byKey(const Key('needs-hub')), findsOneWidget);
    bool enabled(String k) =>
        tester.widget<ButtonStyleButton>(find.byKey(Key(k))).enabled;
    expect(enabled('add-student'), isFalse);
    expect(enabled('add-guardian'), isFalse);
    expect(
      tester.widget<IconButton>(find.byKey(const Key('remove-s-a'))).onPressed,
      isNull,
    );
  });

  testWidgets('veli rızası çevrimdışı kaydedilir, profilde görünür', (
    tester,
  ) async {
    await pump(tester);
    await tapKey(tester, 'class-$classId');
    await tapKey(tester, 'open-students');
    Switch consent() => tester.widget<Switch>(
      find.descendant(
        of: find.byKey(const Key('consent-v-a-s-a')),
        matching: find.byType(Switch),
      ),
    );
    expect(consent().value, isFalse);
    await tapAndWait(tester, 'consent-v-a-s-a');
    expect(consent().value, isTrue);
    expect(
      hasGuardianConsent(dev.store.eventLog(classId), 's-a', 'v-a'),
      isTrue,
    );

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tapKey(tester, 'student-s-a');
    await reveal(tester, 'guardian-v-a');
    expect(
      find.descendant(
        of: find.byKey(const Key('guardian-v-a')),
        matching: find.text('Rıza var'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('ders notu: YouTube dışı link reddedilir; QR ve "Aç"', (
    tester,
  ) async {
    final opened = <Uri>[];
    await pump(
      tester,
      ContentScreen(
        classId: classId,
        openLink: (u) async {
          opened.add(u);
          return true;
        },
      ),
    );
    await tapKey(tester, 'add-note');
    await tester.enterText(find.byKey(const Key('content-title')), 'Kesirler');
    await tester.enterText(
      find.byKey(const Key('content-url')),
      'https://example.com/video',
    );
    await tapKey(tester, 'save-content');
    expect(find.text('Yalnızca YouTube linki kabul edilir.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('content-url')),
      'https://youtu.be/dQw4w9WgXcQ',
    );
    await tapAndWait(tester, 'save-content');
    final note = lessonNotesOf(dev.store.eventLog(classId)).single;
    expect(note.data['youtubeUrl'], 'https://youtu.be/dQw4w9WgXcQ');
    expect(find.text('Kesirler'), findsOneWidget, reason: 'listeye döndü');
    expect(find.byType(QrView), findsOneWidget);
    await tester.pump(const Duration(seconds: 5)); // bildirim kapanır
    await tester.pumpAndSettle();
    await tapKey(tester, 'open-${note.id}');
    expect(opened, [Uri.parse('https://youtu.be/dQw4w9WgXcQ')]);
  });

  testWidgets('ödev: teslim tarihi varsayılan bir hafta sonra; silinebilir', (
    tester,
  ) async {
    await pump(tester, ContentScreen(classId: classId));
    await tapKey(tester, 'add-assignment');
    expect(find.text('Teslim: 2026-12-28'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('content-title')),
      'Sayfa 12-14',
    );
    await tapAndWait(tester, 'save-content');
    final a = assignmentsOf(dev.store.eventLog(classId)).single;
    expect(a.data['dueDate'], '2026-12-28');

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tapKey(tester, 'delete-${a.id}');
    await tapAndWait(tester, 'confirm-delete');
    expect(assignmentsOf(dev.store.eventLog(classId)), isEmpty);
  });
}

/// Varsayılan (gerçek) `HttpClient`.
class _RealHttp extends HttpOverrides {}
