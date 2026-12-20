/// Uçtan uca, gerçek hub ile: müdürün sınıf risk görünümü öğretmen
/// cihazındakiyle aynı ışıkları ve sırayı verir; öğretmen belirteci bu
/// uçlara giremez (ADR-022, ADR-042).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_mobile/src/app_controller.dart';
import 'package:lumen_mobile/src/auth/sign_in.dart';
import 'package:lumen_mobile/src/hub/hub_client.dart';
import 'package:lumen_mobile/src/hub/pairing.dart';

import 'support.dart';

void main() {
  late HubFixture hub;
  late String classId;
  final devices = <DeviceFixture>[];

  setUp(() async {
    hub = await HubFixture.start();
    classId = await hub.classWithTeacher();
    for (final (id, name) in [
      ('s-a', 'Ali'),
      ('s-b', 'Banu'),
      ('s-c', 'Cem'),
    ]) {
      await hub.addMember(classId, {
        'id': id,
        'role': 'student',
        'displayName': name,
      });
    }
  });

  tearDown(() async {
    for (final d in devices) {
      await d.dispose();
    }
    devices.clear();
    await hub.dispose();
  });

  Future<DeviceFixture> device() async {
    final d = await DeviceFixture.create();
    devices.add(d);
    d.store.savePairing(await pairWithHub(hub.code));
    return d;
  }

  test('müdürün ışıkları ve sırası öğretmen cihazıyla aynı', () async {
    final t = await device();
    final s = await t.access.teacherLogin('ayse', 'ogretmen-sifre', '1234');
    final term = termFor(DateTime.now().toUtc());
    String day(int i) => formatDay(term.start.add(Duration(days: i)));
    await t.access.recordEvents(s.account, classId, [
      for (var i = 0; i < 12; i++)
        (
          EventTypes.attendance,
          {'studentId': 's-b', 'date': day(i), 'status': 'absent'},
        ),
      (
        EventTypes.examResult,
        {
          'studentId': 's-c',
          'examId': 'x1',
          'date': day(3),
          'score': 45,
          'title': 'Matematik',
        },
      ),
    ]);
    await t.access.sync();
    final app = AppController(store: t.store, access: t.access)
      ..open(ActiveSession(s.account, TokenValid()));
    final teacherView = app.classRisk(classId);

    final m = await device();
    final admin = await m.access.adminLogin('mudur', 'admin-sifresi', '9876');
    addTearDown(admin.close);

    final classes = await admin.riskClasses();
    expect(classes.single.name, '3-A');
    expect(classes.single.studentCount, 3);

    final report = await admin.classRisk(classId);
    expect(report.term.start, term.start);
    expect(
      [for (final r in report.students) r.status.studentId],
      [for (final s in teacherView) s.studentId],
      reason: 'aynı sıra: en riskli önce',
    );
    expect(
      [for (final r in report.students) r.status.overall],
      [for (final s in teacherView) s.overall],
    );
    expect(
      {for (final r in report.students) r.status.studentId: r.displayName},
      {'s-a': 'Ali', 's-b': 'Banu', 's-c': 'Cem'},
    );
    expect(m.store.accounts(), isEmpty, reason: 'cihaza hesap yazılmaz');
  });

  test('öğretmen belirteciyle risk uçları reddedilir', () async {
    final t = await device();
    final s = await t.access.teacherLogin('ayse', 'ogretmen-sifre', '1234');
    final pairing = t.store.pairing!;
    final asTeacher = AdminSession(
      HubClient(pairing.url, caPem: pairing.caPem),
      s.account.token!,
      displayName: 'Ayşe',
    );
    addTearDown(asTeacher.close);
    final Matcher ended = throwsA(
      isA<AdminError>().having(
        (e) => e.problem,
        'problem',
        AdminProblem.sessionEnded,
      ),
    );
    await expectLater(asTeacher.riskClasses(), ended);
    await expectLater(asTeacher.classRisk(classId), ended);
  });
}
