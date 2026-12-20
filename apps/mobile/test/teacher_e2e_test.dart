/// Öğretmen ekranlarının veri yolu (Adım 6), gerçek hub ile: sınıf adı,
/// toplu yazma, eşitleme ve sınır değerlerde risk ışıkları (ADR-018).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_mobile/src/app_controller.dart';
import 'package:lumen_mobile/src/auth/sign_in.dart';
import 'package:lumen_mobile/src/hub/pairing.dart';
import 'package:lumen_mobile/src/storage/local_store.dart';

import 'support.dart';

void main() {
  late HubFixture hub;
  late String classId;
  final devices = <DeviceFixture>[];
  final base = DateTime.now().toUtc().add(const Duration(hours: 1));

  setUp(() async {
    hub = await HubFixture.start();
    classId = await hub.classWithTeacher();
    for (final (id, name) in [
      ('s-a', 'Ali'),
      ('s-b', 'Banu'),
      ('s-c', 'Cem'),
      ('s-d', 'Deniz'),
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

  Future<(DeviceFixture, LocalAccount)> teacherDevice(int minutes) async {
    final d = await DeviceFixture.create(
      clock: () => base.add(Duration(minutes: minutes)),
    );
    devices.add(d);
    d.store.savePairing(await pairWithHub(hub.code));
    final s = await d.access.teacherLogin('ayse', 'ogretmen-sifre', '1234');
    return (d, s.account);
  }

  (String, Map<String, Object?>) absent(String sid, String day) => (
    EventTypes.attendance,
    {'studentId': sid, 'date': day, 'status': 'absent'},
  );

  test('girişte sınıf adı saklanır', () async {
    final (d, _) = await teacherDevice(0);
    expect(d.store.className(classId), '3-A');
  });

  test(
    'toplu yazma tek işlem: hepsi eşitlenir, ikinci cihaza ulaşır',
    () async {
      final (a, ta) = await teacherDevice(0);
      final written = await a.access.recordEvents(ta, classId, [
        for (final s in ['s-a', 's-b', 's-c', 's-d'])
          (
            EventTypes.attendance,
            {'studentId': s, 'date': '2026-12-18', 'status': 'present'},
          ),
      ]);
      expect(
        written.map((e) => e.hlc).toSet(),
        hasLength(4),
        reason: 'artan HLC',
      );
      expect(a.store.pendingEvents(classId), hasLength(4));
      expect((await a.access.sync()).sent, 4);

      final (b, _) = await teacherDevice(1);
      expect(
        AttendanceView.fromLog(b.store.eventLog(classId))
            .dayStatuses('2026-12-18'),
        hasLength(4),
      );
    },
  );

  test('toplu yazmada bir olay kurala uymazsa hiçbiri yazılmaz', () async {
    final (a, ta) = await teacherDevice(0);
    await expectLater(
      a.access.recordEvents(ta, classId, [
        absent('s-a', '2026-12-18'),
        absent('yok-boyle-ogrenci', '2026-12-18'),
      ]),
      throwsA(
        isA<SignInError>().having(
          (e) => e.problem,
          'problem',
          SignInProblem.invalidEvent,
        ),
      ),
    );
    expect(a.store.pendingEvents(classId), isEmpty);
  });

  test(
    'sınır değerler: 10/11 gün, 75/74,5 ve 50/49 ortalama, 5/4 görüşme',
    () async {
      final (a, ta) = await teacherDevice(0);
      // Ekim günleri: trend pencerelerinin (son 28 gün) dışında kalır.
      List<String> octoberDays(int n) => [
        for (var i = 1; i <= n; i++) '2026-10-${i.toString().padLeft(2, '0')}',
      ];
      (String, Map<String, Object?>) exam(String sid, num score) => (
        EventTypes.examResult,
        {
          'studentId': sid,
          'examId': 'x1',
          'date': '2026-11-02',
          'score': score,
          'title': 'Matematik',
        },
      );
      (String, Map<String, Object?>) meeting(String sid, String day) =>
          (EventTypes.meeting, {'studentId': sid, 'date': day});
      await a.access.recordEvents(ta, classId, [
        for (final d in octoberDays(10)) absent('s-a', d),
        for (final d in octoberDays(11)) absent('s-b', d),
        exam('s-a', 75),
        exam('s-b', 74.5),
        exam('s-c', 50),
        exam('s-d', 49),
        for (final d in octoberDays(5)) meeting('s-a', d),
        for (final d in octoberDays(4)) meeting('s-b', d),
      ]);

      final app = AppController(
        store: a.store,
        access: a.access,
        now: () => DateTime(2026, 12, 20, 10),
      )..open(ActiveSession(ta, TokenValid()));
      final byId = {for (final s in app.classRisk(classId)) s.studentId: s};

      expect(byId['s-a']!.absenceLight, Light.green);
      expect(byId['s-b']!.absenceLight, Light.yellow);
      expect(byId['s-a']!.examLight, Light.green);
      expect(byId['s-b']!.examLight, Light.yellow);
      expect(byId['s-c']!.examLight, Light.yellow);
      expect(byId['s-d']!.examLight, Light.red);
      expect(byId['s-a']!.meetingLight, Light.yellow);
      expect(byId['s-b']!.meetingLight, Light.red);
      expect(
        app.classRisk(classId).first.studentId,
        's-b',
        reason: 'en riskli öğrenci üstte',
      );
      final exams = ExamView.fromLog(app.eventLog(classId)).exams();
      expect(exams.single.title, 'Matematik');
      expect(exams.single.resultCount, 4);
    },
  );

  group('öğrenci/veli yönetimi (çevrimiçi)', () {
    test(
      'öğrenci ekle → davet kodu → öğrenci kendi cihazında etkinleşir',
      () async {
        final (a, ta) = await teacherDevice(0);
        final added = await a.access.addMember(
          ta,
          classId,
          role: MemberRole.student,
          displayName: 'Ece',
        );
        expect(added.inviteCode, matches(RegExp(r'^\d{6}$')));
        expect(added.inviteExpiresAt, isNotNull);
        expect(
          a.store.roster(classId)!.roster.member(added.member.id)?.displayName,
          'Ece',
          reason: 'güncel roster hemen indirildi',
        );

        final phone = await DeviceFixture.create();
        devices.add(phone);
        phone.store.savePairing(await pairWithHub(hub.code));
        final s = await phone.access.activate(added.inviteCode!, '2468');
        expect(s.account.id, added.member.id);
        expect(s.account.role, MemberRole.student);
      },
    );

    test(
      'SMS velisine kod üretilmez; bağlı öğrencisiz veli reddedilir',
      () async {
        final (a, ta) = await teacherDevice(0);
        final sms = await a.access.addMember(
          ta,
          classId,
          role: MemberRole.guardian,
          displayName: 'Ali\'nin annesi',
          language: 'ar',
          contactMode: ContactMode.sms,
          linkedStudentIds: ['s-a'],
        );
        expect(sms.inviteCode, isNull);
        final m = a.store.roster(classId)!.roster.member(sms.member.id)!;
        expect(m.language, 'ar');
        expect(m.contactMode, ContactMode.sms);

        await expectLater(
          a.access.addMember(
            ta,
            classId,
            role: MemberRole.guardian,
            displayName: 'Bağsız veli',
          ),
          throwsA(
            isA<SignInError>().having(
              (e) => e.problem,
              'problem',
              SignInProblem.rosterChangeRejected,
            ),
          ),
        );
      },
    );

    test('çıkarılan öğrenci listeden düşer', () async {
      final (a, ta) = await teacherDevice(0);
      await a.access.removeMember(ta, classId, 's-d');
      expect(a.store.roster(classId)!.roster.member('s-d'), isNull);
      final app = AppController(store: a.store, access: a.access)
        ..open(ActiveSession(ta, TokenValid()));
      expect(
        [for (final s in app.students(classId)) s.id],
        ['s-a', 's-b', 's-c'],
      );
    });

    test('hub oturumu bitmişse roster değişikliği istenmez', () async {
      final (a, ta) = await teacherDevice(0);
      ta
        ..token = null
        ..tokenExpiresAt = null;
      await expectLater(
        a.access.removeMember(ta, classId, 's-d'),
        throwsA(
          isA<SignInError>().having(
            (e) => e.problem,
            'problem',
            SignInProblem.tokenExpired,
          ),
        ),
      );
      expect(a.store.roster(classId)!.roster.member('s-d'), isNotNull);
    });
  });
}
