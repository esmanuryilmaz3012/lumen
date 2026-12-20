/// Okul yöneticisi ekranları: liste, öğretmen ekleme kuralları, sınıf açma,
/// atama, sınıf risk listesi ve çıkış (ADR-017, ADR-022). Hub yerine
/// bellekte sahte oturum.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_mobile/src/app_controller.dart';
import 'package:lumen_mobile/src/auth/sign_in.dart';
import 'package:lumen_mobile/src/i18n/i18n.dart';
import 'package:lumen_mobile/src/ui/admin_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

class FakeAdmin implements AdminSession {
  final teachersList = <TeacherInfo>[
    const TeacherInfo(id: 't1', username: 'ayse', displayName: 'Ayşe Öğretmen'),
  ];
  final classList = <ClassSummary>[
    const ClassSummary(id: 'c1', name: '3-A', teacherIds: ['t1']),
  ];
  bool closed = false;

  /// `null` değilse `classRisk` bu hatayı atar.
  AdminError? riskError;

  /// `null` değilse `riskClasses` bu hatayı atar (ör. eski hub: 404).
  AdminError? riskListError;

  @override
  Future<List<RiskClassSummary>> riskClasses() async {
    final e = riskListError;
    if (e != null) throw e;
    return [
      for (final c in classList)
        RiskClassSummary(id: c.id, name: c.name, studentCount: 2),
    ];
  }

  @override
  Future<ClassRiskReport> classRisk(String classId) async {
    final e = riskError;
    if (e != null) throw e;
    return ClassRiskReport.fromJson({
      'classId': classId,
      'term': {'start': '2026-09-01', 'end': '2027-01-31'},
      'asOf': '2026-12-20',
      'students': [
        {
          'studentId': 's-ali',
          'displayName': 'Ali',
          'inputs': {
            'absenceDays': 0,
            'examScores': [90],
            'meetingCount': 5,
          },
        },
        {
          'studentId': 's-banu',
          'displayName': 'Banu',
          'inputs': {
            'absenceDays': 15,
            'examScores': [40],
            'meetingCount': 0,
          },
        },
      ],
    });
  }

  @override
  String get displayName => 'Müdür Bey';

  @override
  Future<List<TeacherInfo>> teachers() async => List.of(teachersList);

  @override
  Future<List<ClassSummary>> classes() async => List.of(classList);

  @override
  Future<TeacherInfo> createTeacher({
    required String username,
    required String displayName,
    required String password,
    required String pin,
  }) async {
    if (teachersList.any((t) => t.username == username)) {
      throw AdminError(AdminProblem.usernameTaken);
    }
    final t = TeacherInfo(
      id: 't${teachersList.length + 1}',
      username: username,
      displayName: displayName,
    );
    teachersList.add(t);
    return t;
  }

  @override
  Future<ClassSummary> createClass(String name, List<String> ids) async {
    final c = ClassSummary(
      id: 'c${classList.length + 1}',
      name: name,
      teacherIds: ids,
    );
    classList.add(c);
    return c;
  }

  @override
  Future<ClassSummary> addTeacher(String classId, String teacherId) async {
    final i = classList.indexWhere((c) => c.id == classId);
    final c = classList[i];
    return classList[i] = ClassSummary(
      id: c.id,
      name: c.name,
      teacherIds: [...c.teacherIds, teacherId],
    );
  }

  @override
  Future<void> close() async => closed = true;
}

void main() {
  late DeviceFixture dev;
  late AppController app;
  late FakeAdmin admin;

  setUp(() async {
    dev = await DeviceFixture.create();
    app = AppController(store: dev.store, access: dev.access);
    admin = FakeAdmin();
  });

  tearDown(() => dev.dispose());

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppScope(
        controller: app,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                key: const Key('open'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AdminScreen(session: admin),
                  ),
                ),
                child: const Text('aç'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
  }

  Future<void> enter(WidgetTester tester, String key, String text) =>
      tester.enterText(find.byKey(Key(key)), text);

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  testWidgets('öğretmen ve sınıf listesi görünür', (tester) async {
    await pump(tester);
    expect(find.text('Müdür Bey'), findsOneWidget);
    expect(find.byKey(const Key('teacher-ayse')), findsOneWidget);
    expect(find.byKey(const Key('class-3-A')), findsOneWidget);
    expect(find.text('Ayşe Öğretmen'), findsNWidgets(2));
  });

  testWidgets(
    'öğretmen ekleme: kurallar cihazda denetlenir, sonra kaydedilir',
    (tester) async {
      await pump(tester);
      await tapKey(tester, 'add-teacher');

      await enter(tester, 'display-name', 'Mehmet Kaya');
      await enter(tester, 'username', 'Mehmet Kaya');
      await enter(tester, 'password', 'ogretmen-sifre');
      await enter(tester, 'pin', '5678');
      await tapKey(tester, 'save');
      expect(
        tester.widget<Text>(find.byKey(const Key('error'))).data,
        contains('a-z, 0-9'),
      );

      await enter(tester, 'username', 'ayse');
      await tapKey(tester, 'save');
      expect(find.text('Bu kullanıcı adı kullanılıyor.'), findsOneWidget);

      await enter(tester, 'username', 'mehmet.kaya');
      await enter(tester, 'password', 'kisa');
      await tapKey(tester, 'save');
      expect(find.text('Şifre en az 8 karakter olmalı.'), findsNWidgets(2));

      await enter(tester, 'password', 'ogretmen-sifre');
      await tapKey(tester, 'save');
      expect(find.byKey(const Key('teacher-mehmet.kaya')), findsOneWidget);
      expect(find.text('Kaydedildi.'), findsOneWidget);
    },
  );

  testWidgets('sınıf açma en az bir öğretmen ister; atama listeyi günceller', (
    tester,
  ) async {
    admin.teachersList.add(
      const TeacherInfo(
        id: 't2',
        username: 'mehmet',
        displayName: 'Mehmet Kaya',
      ),
    );
    await pump(tester);

    await tapKey(tester, 'add-class');
    await enter(tester, 'class-name', '4-B');
    await tapKey(tester, 'save');
    expect(find.text('En az bir öğretmen seçin.'), findsOneWidget);
    await tapKey(tester, 'check-mehmet');
    await tapKey(tester, 'save');
    expect(find.byKey(const Key('class-4-B')), findsOneWidget);
    expect(admin.classList.last.teacherIds, ['t2']);

    await tapKey(tester, 'assign-3-A');
    expect(find.byKey(const Key('pick-ayse')), findsNothing);
    await tapKey(tester, 'pick-mehmet');
    expect(admin.classList.first.teacherIds, ['t1', 't2']);
    expect(find.text('Ayşe Öğretmen, Mehmet Kaya'), findsOneWidget);
  });

  testWidgets('çıkış oturumu kapatır', (tester) async {
    await pump(tester);
    await tapKey(tester, 'sign-out');
    expect(find.byKey(const Key('open')), findsOneWidget);
    expect(admin.closed, isTrue);
  });

  testWidgets('risk listesi: en riskli öğrenci üstte, dokununca ayrıntı', (
    tester,
  ) async {
    await pump(tester);
    await tapKey(tester, 'risk-class-c1');
    expect(find.byKey(const Key('risk-period')), findsOneWidget);
    final banu = tester.getTopLeft(
      find.byKey(const Key('risk-student-s-banu')),
    );
    final ali = tester.getTopLeft(find.byKey(const Key('risk-student-s-ali')));
    expect(banu.dy, lessThan(ali.dy), reason: 'en riskli öğrenci üstte');

    await tapKey(tester, 'risk-student-s-banu');
    expect(find.byKey(const Key('admin-student-risk')), findsOneWidget);
    expect(find.text('Banu'), findsOneWidget);
  });

  testWidgets('hub yoksa yeniden dene; oturum bittiyse yalnızca mesaj', (
    tester,
  ) async {
    admin.riskError = AdminError(AdminProblem.unreachable);
    await pump(tester);
    await tapKey(tester, 'risk-class-c1');
    expect(find.byKey(const Key('risk-retry')), findsOneWidget);
    expect(find.byKey(const Key('risk-student-s-ali')), findsNothing);

    admin.riskError = null;
    await tapKey(tester, 'risk-retry');
    expect(find.byKey(const Key('risk-retry')), findsNothing);
    expect(find.byKey(const Key('risk-student-s-ali')), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    admin.riskError = AdminError(AdminProblem.sessionEnded);
    await tapKey(tester, 'risk-class-c1');
    expect(find.text('Oturum sona erdi. Yeniden giriş yapın.'), findsOneWidget);
    expect(find.byKey(const Key('risk-retry')), findsNothing);
  });

  testWidgets('hub risk ucunu bilmiyorsa yönetim yine çalışır', (tester) async {
    admin.riskListError = AdminError(AdminProblem.invalid);
    await pump(tester);
    expect(find.byKey(const Key('teacher-ayse')), findsOneWidget);
    expect(find.byKey(const Key('class-3-A')), findsOneWidget);
    expect(find.byKey(const Key('error')), findsNothing);
    expect(find.byKey(const Key('risk-error')), findsOneWidget);
    expect(find.byKey(const Key('risk-class-c1')), findsNothing);
  });
}
