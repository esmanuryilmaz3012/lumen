/// Uçtan uca, gerçek hub ile: okul yöneticisi telefondan öğretmen ekler,
/// sınıf açar, sınıfa öğretmen atar; yeni öğretmen kendi cihazında girer
/// (ADR-017).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_mobile/src/auth/sign_in.dart';
import 'package:lumen_mobile/src/hub/pairing.dart';

import 'support.dart';

void main() {
  late HubFixture hub;
  late DeviceFixture dev;
  late String classId;

  setUp(() async {
    hub = await HubFixture.start();
    dev = await DeviceFixture.create();
    classId = await hub.classWithTeacher();
    dev.store.savePairing(await pairWithHub(hub.code));
  });

  tearDown(() async {
    await dev.dispose();
    await hub.dispose();
  });

  test('yönetici öğretmen ekler, sınıf açar, atar; öğretmen girer', () async {
    final admin = await dev.access.adminLogin('Mudur', 'admin-sifresi', '9876');
    addTearDown(admin.close);
    expect(dev.store.accounts(), isEmpty, reason: 'cihaza hesap yazılmaz');

    expect((await admin.teachers()).map((t) => t.username), ['ayse']);
    final mehmet = await admin.createTeacher(
      username: ' Mehmet.Kaya ',
      displayName: 'Mehmet Kaya',
      password: 'ogretmen-sifre',
      pin: '5678',
    );
    expect(mehmet.username, 'mehmet.kaya');

    final created = await admin.createClass('4-B', [mehmet.id]);
    final assigned = await admin.addTeacher(classId, mehmet.id);
    expect(assigned.teacherIds, hasLength(2));

    final classes = await admin.classes();
    expect(classes.map((c) => c.name), ['3-A', '4-B']);
    expect(classes.every((c) => c.teacherIds.contains(mehmet.id)), isTrue);

    final s = await dev.access.teacherLogin(
      'mehmet.kaya',
      'ogretmen-sifre',
      '5678',
    );
    expect(s.account.classIds, unorderedEquals([classId, created.id]));

    await admin.close();
    await expectLater(
      admin.teachers(),
      throwsA(
        isA<AdminError>().having(
          (e) => e.problem,
          'problem',
          AdminProblem.sessionEnded,
        ),
      ),
    );
  });

  test('alınmış kullanıcı adı ayrı hatayla bildirilir', () async {
    final admin = await dev.access.adminLogin('mudur', 'admin-sifresi', '9876');
    addTearDown(admin.close);
    await expectLater(
      admin.createTeacher(
        username: 'ayse',
        displayName: 'Başka Ayşe',
        password: 'ogretmen-sifre',
        pin: '1234',
      ),
      throwsA(
        isA<AdminError>().having(
          (e) => e.problem,
          'problem',
          AdminProblem.usernameTaken,
        ),
      ),
    );
  });

  test('yanlış giriş kartı: anlaşılır hata, cihaza bir şey yazılmaz', () async {
    final Matcher wrongRole = throwsA(
      isA<SignInError>().having(
        (e) => e.problem,
        'problem',
        SignInProblem.wrongRole,
      ),
    );
    await expectLater(
      dev.access.teacherLogin('mudur', 'admin-sifresi', '9876'),
      wrongRole,
    );
    await expectLater(
      dev.access.adminLogin('ayse', 'ogretmen-sifre', '1234'),
      wrongRole,
    );
    await expectLater(
      dev.access.adminLogin('mudur', 'yanlis-sifre', '9876'),
      throwsA(
        isA<SignInError>().having(
          (e) => e.problem,
          'problem',
          SignInProblem.invalidCredentials,
        ),
      ),
    );
    expect(dev.store.accounts(), isEmpty);
  });
}
