// A-3: okul kurulum sihirbazı (müdür) ve sınıf üyeleri (öğretmen), gerçek hub
// API'siyle (süreç içinde). Bütün ad ve numaralar uydurmadır.
import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_web/src/app.dart';
import 'package:lumen_web/src/app_controller.dart';
import 'package:lumen_web/src/auth/web_access.dart';
import 'package:lumen_web/src/members/class_members.dart';
import 'package:lumen_web/src/platform/platform.dart';
import 'package:lumen_web/src/school/school_setup.dart';
import 'package:lumen_web/src/storage/local_data.dart';
import 'package:lumen_web/src/ui/common.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  late HubFixture hub;

  setUp(() async => hub = await HubFixture.start());
  tearDown(() async => hub.dispose());

  group('okul kurulumu', () {
    test('müdür öğretmen ve sınıf kurar; öğretmen sınıfıyla girer', () async {
      final b = await Browser.open(hub);
      final session = await b.access.adminLogin(
        adminUser,
        adminPassword,
        adminPin,
      );
      expect(session.schoolName, 'Deneme Okulu');
      final setup = SchoolSetup(b.access.client, session);

      final t = await setup.createTeacher(
        username: ' Ayse ',
        displayName: 'Ayşe Öğretmen',
        password: teacherPassword,
        pin: teacherPin,
      );
      expect(t.username, teacherUser);
      await expectLater(
        setup.createTeacher(
          username: teacherUser,
          displayName: 'Başka',
          password: teacherPassword,
          pin: teacherPin,
        ),
        throwsA(
          isA<SetupError>().having(
            (e) => e.problem,
            'problem',
            SetupProblem.usernameTaken,
          ),
        ),
      );
      final ikinci = await setup.createTeacher(
        username: 'mehmet',
        displayName: 'Mehmet Öğretmen',
        password: 'baska-sifre-1',
        pin: '4321',
      );

      final c = await setup.createClass('4-B', [t.id]);
      expect(c.teacherIds, [t.id]);
      final assigned = await setup.addTeacher(c.id, ikinci.id);
      expect(assigned.teacherIds, containsAll([t.id, ikinci.id]));
      expect((await setup.teachers()).length, 2);
      expect([for (final k in await setup.classes()) k.name], ['4-B']);

      // Müdür girişi tarayıcıya hesap kaydetmez.
      expect(b.data.accounts, isEmpty);

      final s = await b.access.teacherLogin(
        teacherUser,
        teacherPassword,
        teacherPin,
      );
      expect(s.account.classIds, [c.id]);
    });

    test('öğretmen hesabı müdür girişinden giremez', () async {
      await hub.classWithTeacher();
      final b = await Browser.open(hub);
      await expectLater(
        b.access.adminLogin(teacherUser, teacherPassword, teacherPin),
        throwsA(
          isA<SignInError>().having(
            (e) => e.problem,
            'problem',
            SignInProblem.wrongRole,
          ),
        ),
      );
      await expectLater(
        b.access.adminLogin(adminUser, 'yanlis-sifre', adminPin),
        throwsA(isA<SignInError>()),
      );
    });

    test('kullanıcı adı ve şifre kuralı', () {
      expect(isValidUsername('ayse.kaya'), isTrue);
      expect(isValidUsername('ay'), isFalse);
      expect(isValidUsername('ayşe'), isFalse);
      expect(isValidPassword('1234567'), isFalse);
      expect(isValidPassword('12345678'), isTrue);
    });
  });

  group('sınıf üyeleri', () {
    late String classId;
    late Browser b;
    late WebAccount a;
    late ClassMembers members;

    setUp(() async {
      classId = await hub.classWithTeacher();
      b = await Browser.open(hub);
      a = (await b.access.teacherLogin(
        teacherUser,
        teacherPassword,
        teacherPin,
      )).account;
      members = ClassMembers(b.access, classId);
    });

    Roster roster() => b.data.classData(classId)!.roster!.roster;

    test('öğrenci ve veli eklenir; kod, numara, dil, çıkarma', () async {
      final code = await members.addStudent(a, 'Deniz Ak');
      expect(code!.code, matches(RegExp(r'^\d{6}$')));
      await b.access.sync();
      final student = roster().members.firstWhere(
        (m) => m.displayName == 'Deniz Ak',
      );

      final appCode = await members.addGuardian(
        a,
        name: 'Ece Ak',
        studentIds: [student.id],
        language: 'ar',
        contactMode: ContactMode.app,
      );
      expect(appCode, isNotNull);

      final smsCode = await members.addGuardian(
        a,
        name: 'Can Ak',
        studentIds: [student.id],
        language: 'tr',
        contactMode: ContactMode.sms,
        phone: '0500 000 00 07',
      );
      expect(smsCode, isNull);
      await b.access.sync();

      final guardians = {
        for (final m in roster().members)
          if (m.role == MemberRole.guardian) m.displayName: m,
      };
      expect(guardians['Ece Ak']!.language, 'ar');
      final can = guardians['Can Ak']!;
      final phones = await members.phones(a);
      expect(phones[can.id], isNot(contains('00 07')));
      expect(phones[can.id], endsWith('07'));

      await expectLater(
        members.setPhone(a, can.id, '123'),
        throwsA(
          isA<MemberRejected>().having((e) => e.code, 'code', 'invalid_phone'),
        ),
      );
      await members.deletePhone(a, can.id);
      expect((await members.phones(a))[can.id], isNull);

      final renewed = await members.renewInvite(a, student);
      expect(renewed.code, isNot(code.code));

      await members.updateGuardian(a, can.id, contactMode: ContactMode.app);
      await members.remove(a, guardians['Ece Ak']!.id);
      await b.access.sync();
      final after = {for (final m in roster().members) m.displayName: m};
      expect(after.containsKey('Ece Ak'), isFalse);
      expect(after['Can Ak']!.contactMode, ContactMode.app);
    });
  });

  group('ekran', () {
    Future<AppController> pump(WidgetTester tester) async {
      final b = (await tester.runAsync(() => Browser.open(hub)))!;
      final app = AppController(access: b.access, files: MemoryFiles());
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(LumenWebApp(controller: app));
      await tester.pumpAndSettle();
      return app;
    }

    /// Gerçek async iş (hub, PIN özeti) biterken bekleme göstergesi döner;
    /// `pumpAndSettle` sonsuz animasyonda takılmasın diye süreli pompalanır.
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 12; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    /// [finder] görünene kadar (en çok ~6 sn) bekler.
    Future<void> waitFor(WidgetTester tester, Finder finder) async {
      for (var i = 0; i < 40 && finder.evaluate().isEmpty; i++) {
        await settle(tester);
      }
      expect(finder, findsOneWidget);
    }

    Future<void> enter(WidgetTester tester, String key, String text) async {
      await tester.ensureVisible(find.byKey(Key(key)));
      await tester.enterText(find.byKey(Key(key)), text);
    }

    Future<void> tap(WidgetTester tester, String key) async {
      await tester.ensureVisible(find.byKey(Key(key)));
      await tester.tap(find.byKey(Key(key)));
      await settle(tester);
    }

    testWidgets('sihirbaz: öğretmen ekle, sınıf aç, özet', (tester) async {
      await pump(tester);
      await tap(tester, 'setup-link');
      await enter(tester, 'admin-username', adminUser);
      await enter(tester, 'admin-password', adminPassword);
      await enter(tester, 'admin-pin', adminPin);
      await tap(tester, 'admin-sign-in');
      await waitFor(tester, find.byKey(const Key('setup-stepper')));

      // Kural dışı kullanıcı adı ekranda yakalanır.
      await enter(tester, 'setup-teacher-name', 'Ayşe Öğretmen');
      await enter(tester, 'setup-teacher-username', 'a');
      await tap(tester, 'setup-teacher-add');
      expect(find.byKey(const Key('setup-teacher-error')), findsOneWidget);

      await enter(tester, 'setup-teacher-username', teacherUser);
      await enter(tester, 'setup-teacher-password', teacherPassword);
      await enter(tester, 'setup-teacher-pin', teacherPin);
      await tap(tester, 'setup-teacher-add');
      await waitFor(tester, find.byKey(const Key('setup-teacher-ayse')));

      await tap(tester, 'setup-next-0');
      await enter(tester, 'setup-class-name', '4-B');
      await tap(tester, 'setup-class-teacher-ayse');
      await tap(tester, 'setup-class-add');
      final err = find.byKey(const Key('setup-class-error'));
      if (err.evaluate().isNotEmpty) fail(tester.widget<Text>(err).data!);
      await waitFor(tester, find.byKey(const Key('setup-class-4-B')));

      await tap(tester, 'setup-next-1');
      expect(find.text('1 öğretmen, 1 sınıf'), findsOneWidget);
      await tap(tester, 'setup-finish');
      expect(find.byKey(const Key('setup-link')), findsOneWidget);
    });

    testWidgets('Üyeler sekmesi: öğrenci ekle, davet kodu görünür', (
      tester,
    ) async {
      final classId = (await tester.runAsync(hub.classWithTeacher))!;
      final app = await pump(tester);
      final session = (await tester.runAsync(
        () => app.access.teacherLogin(teacherUser, teacherPassword, teacherPin),
      ))!;
      app.openSession(session);
      await tester.pumpAndSettle();
      await tester.tap(find.text(isolated('3-A')));
      await settle(tester);
      // Öğrencisiz sınıf: boş tablo yerine Üyeler sekmesine yönlendirir.
      expect(find.byKey(const Key('class-no-students')), findsOneWidget);
      expect(find.byKey(const Key('risk-table')), findsNothing);
      await tap(tester, 'tab-members');

      await tap(tester, 'member-add-student');
      await enter(tester, 'member-name', 'Deniz Ak');
      await tap(tester, 'member-name-ok');
      await waitFor(tester, find.byKey(const Key('invite-code')));
      await tap(tester, 'invite-done');
      final roster = app.data.classData(classId)!.roster!.roster;
      final id = roster.members
          .firstWhere((m) => m.displayName == 'Deniz Ak')
          .id;
      expect(find.byKey(Key('member-$id')), findsOneWidget);

      // Öğrenci eklenince risk tablosu çıkar.
      await tap(tester, 'tab-risk');
      expect(find.byKey(const Key('class-no-students')), findsNothing);
      expect(find.byKey(Key('student-$id')), findsOneWidget);
    });
  });
}
