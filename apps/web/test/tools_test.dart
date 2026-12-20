// A-2 araçları gerçek hub API'siyle (süreç içinde): SMS kuyruğu, cihaz
// sertifikası ve `.lumen` aktarımı, içe aktarılan sınav notları.
import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_web/src/attendance_sheet.dart';
import 'package:lumen_web/src/auth/web_access.dart';
import 'package:lumen_web/src/exams/exam_import.dart';
import 'package:lumen_web/src/platform/platform.dart';
import 'package:lumen_web/src/sms/sms_queue.dart';
import 'package:lumen_web/src/storage/local_data.dart';
import 'package:lumen_web/src/transfer/lumen_transfer.dart';

import 'support.dart';

void main() {
  late HubFixture hub;
  late String classId;
  late String ali;
  late String zeynep;

  setUp(() async {
    hub = await HubFixture.start();
    classId = await hub.classWithTeacher();
    ali = await hub.addStudent(classId, 'Ali Kaya');
    zeynep = await hub.addStudent(classId, 'Zeynep Yıldız');
  });
  tearDown(() async => hub.dispose());

  Future<(Browser, WebAccount)> signedIn() async {
    final b = await Browser.open(hub);
    final s = await b.access.teacherLogin(
      teacherUser,
      teacherPassword,
      teacherPin,
    );
    return (b, s.account);
  }

  group('SMS kuyruğu', () {
    late String aliGuardian;
    late String zeynepGuardian;

    setUp(() async {
      final s = hub.runtime.service;
      Future<String> guardian(String student, String name) async =>
          (await s.addMember(classId, {
            'role': 'guardian',
            'displayName': name,
            'contactMode': 'sms',
            'linkedStudentIds': [student],
          })).member.id;
      aliGuardian = await guardian(ali, 'Ayşe Kaya');
      zeynepGuardian = await guardian(zeynep, 'Can Yıldız');
      // Yalnızca Ali'nin velisi rıza verdi.
      await s.appendEvents(classId, [
        EventWriter(deviceId: 'test').create(EventTypes.consent, {
          'studentId': ali,
          'guardianId': aliGuardian,
          'granted': true,
        }),
      ]);
    });

    /// Numaraları öğretmen kaydeder (hub API'si; uydurma numaralar).
    Future<(Browser, WebAccount)> signedInWithPhones() async {
      final (b, a) = await signedIn();
      for (final (g, phone) in [
        (aliGuardian, '0500 000 00 01'),
        (zeynepGuardian, '0500 000 00 02'),
      ]) {
        final res = await hub.transport(
          'PUT',
          '/api/v1/classes/$classId/members/$g/phone',
          headers: {
            'authorization': 'Bearer ${a.token}',
            'content-type': 'application/json',
          },
          body: '{"phone": "$phone"}',
        );
        expect(res.status, 200, reason: res.body);
      }
      return (b, a);
    }

    test('taslak, rızasız atlanır, onay ve iptal', () async {
      final (b, a) = await signedInWithPhones();
      final q = SmsQueue(b.access);
      expect(await q.list(a, classId), isEmpty);

      final r = await q.createDrafts(a, classId, [ali, zeynep]);
      expect(r.created, hasLength(1));
      final draft = r.created.single;
      expect(draft.studentId, ali);
      expect(draft.status, 'awaitingApproval');
      expect(draft.phone, isNot(contains('000 00 01')), reason: 'maskeli');
      expect(draft.text, isNotEmpty);
      expect(
        [for (final s in r.skipped) (s.studentId, s.reason)],
        [(zeynep, 'no_consent')],
      );

      // Aynı veliye ikinci taslak açılmaz.
      final again = await q.createDrafts(a, classId, [ali]);
      expect(again.skipped.single.reason, 'already_queued');

      // Onaysız hiçbir mesaj gateway'e gitmez; onay → `pending`.
      final approved = await q.act(a, classId, draft.id, SmsAction.approve);
      expect(approved.status, 'pending');
      // Onaylanmış mesaj iptal ya da yeniden deneme kabul etmez.
      await expectLater(
        q.act(a, classId, draft.id, SmsAction.cancel),
        throwsA(isA<SmsRejected>()),
      );
      await expectLater(
        q.act(a, classId, draft.id, SmsAction.retry),
        throwsA(isA<SmsRejected>()),
      );

      final list = await q.list(a, classId);
      expect(list.single.status, 'pending');
    });

    test('taslak iptal edilir', () async {
      final (b, a) = await signedInWithPhones();
      final q = SmsQueue(b.access);
      final draft = (await q.createDrafts(a, classId, [ali])).created.single;
      final cancelled = await q.act(a, classId, draft.id, SmsAction.cancel);
      expect(cancelled.status, 'cancelled');
      expect(cancelled.canApprove, isFalse);
    });

    test('hub kapalıyken açık hata', () async {
      final (b, a) = await signedIn();
      hub.online = false;
      await expectLater(
        SmsQueue(b.access).list(a, classId),
        throwsA(
          isA<SignInError>().having(
            (e) => e.problem,
            'problem',
            SignInProblem.unreachable,
          ),
        ),
      );
    });
  });

  group('.lumen', () {
    final files = MemoryFiles(kdf: PasswordKdfParams.testing);

    test('eşitlemede cihaz sertifikası alınır ve saklanır', () async {
      final (b, a) = await signedIn();
      expect(a.certificate, isNotNull);
      expect(a.certificate!.certificate.deviceId, b.data.deviceId);
      expect(a.certificate!.certificate.classIds, [classId]);
      final again = await b.reopen(hub);
      expect(again.data.account(a.id)!.certificate, isNotNull);
      // Tohum korunur: aynı imza anahtarı.
      expect(
        (await again.data.deviceSigner()).publicKeyBase64,
        (await b.data.deviceSigner()).publicKeyBase64,
      );
    });

    test(
      'iki tarayıcı arasında: hub kapalıyken yoklama dosyayla gider',
      () async {
        final (b1, a1) = await signedIn();
        final (b2, a2) = await signedIn();
        hub.online = false;
        await b1.access.recordEvents(a1, classId, [
          (
            EventTypes.attendance,
            {'studentId': ali, 'date': '2026-11-02', 'status': 'absent'},
          ),
        ]);
        final t1 = LumenTransfer(b1.access, files);
        final file = await t1.export(a1, 'uzun-bir-dosya-parolasi');
        expect(isLumenFile(file), isTrue);

        final t2 = LumenTransfer(b2.access, files);
        await expectLater(
          t2.open(a2, file, 'yanlis-dosya-parolasi'),
          throwsA(isA<LumenCodecError>().having((e) => e.reason, 'r', 'seal')),
        );
        final imp = await t2.open(a2, file, 'uzun-bir-dosya-parolasi');
        expect(imp.sender.displayName, 'Ayşe Öğretmen');
        expect(imp.newEvents, 1);
        final applied = await t2.apply(a2, imp);
        expect(applied.added, 1);
        final cd = b2.data.classData(classId)!;
        expect(
          attendanceOn(cd.log, [ali], '2026-11-02')[ali],
          AttendanceStatus.absent,
        );
        expect(cd.pending, hasLength(1), reason: 'hub\'a ilk bağlantıda gider');
        expect(b2.data.lastSyncPath, SyncPath.file);

        // Aynı dosya ikinci kez: yeni kayıt yok.
        expect(
          (await t2.open(a2, file, 'uzun-bir-dosya-parolasi')).newEvents,
          0,
        );

        // Hub geri gelince olay hub'a ulaşır.
        hub.online = true;
        await b2.access.sync();
        expect(b2.data.classData(classId)!.pending, isEmpty);
        expect(
          hub.runtime.service.classLog(classId).live(EventTypes.attendance),
          hasLength(1),
        );
      },
    );

    test('sertifikasız gönderilemez, sınıfı olmayan öğretmen alamaz', () async {
      final (b1, a1) = await signedIn();
      final t1 = LumenTransfer(b1.access, files);
      final file = await t1.export(a1, 'uzun-bir-dosya-parolasi');

      a1.certificate = null;
      expect(t1.canSend(a1), isFalse);
      await expectLater(
        t1.export(a1, 'uzun-bir-dosya-parolasi'),
        throwsA(isA<NeedsHubSync>()),
      );

      // Başka sınıfın öğretmeni.
      final s = hub.runtime.service;
      final other = await s.createTeacher(
        username: 'mehmet',
        displayName: 'Mehmet Öğretmen',
        password: teacherPassword,
        pin: teacherPin,
      );
      await s.createClass('4-B', [other.id]);
      final b3 = await Browser.open(hub);
      final a3 = (await b3.access.teacherLogin(
        'mehmet',
        teacherPassword,
        teacherPin,
      )).account;
      await expectLater(
        LumenTransfer(
          b3.access,
          files,
        ).open(a3, file, 'uzun-bir-dosya-parolasi'),
        throwsA(
          isA<TransferError>().having(
            (e) => e.problem,
            'problem',
            TransferProblem.noCommonClass,
          ),
        ),
      );
    });

    test('lumen olmayan dosya', () async {
      await expectLater(
        files.decodeLumen([1, 2, 3], 'uzun-bir-dosya-parolasi'),
        throwsA(
          isA<LumenCodecError>().having((e) => e.reason, 'r', 'not_lumen'),
        ),
      );
    });
  });

  test(
    'içe aktarılan notlar olay kurallarına uyar ve hub kabul eder',
    () async {
      final (b, a) = await signedIn();
      final students = [
        for (final m in (await b.access.verifiedRoster(
          classId,
        ))!.roster.withRole(MemberRole.student))
          m,
      ];
      final table = detectColumns([
        ['Öğrenci', 'Puan'],
        ['ali kaya', '40'],
        ['ZEYNEP YILDIZ', '35'],
      ]);
      final rows = matchRows(table, students);
      await b.access.recordEvents(
        a,
        classId,
        examEvents(
          rows: rows,
          examId: newExamId(),
          title: '1. Yazılı',
          date: '2026-11-20',
          maxScore: 50,
        ),
      );
      final report = await b.access.sync();
      expect(report.rejected, isEmpty);
      expect(report.sent, 2);
      final view = ExamView.fromLog(hub.runtime.service.classLog(classId));
      expect(view.exams().single.title, '1. Yazılı');
      expect(view.scoresOf(view.exams().single.examId), {
        ali: 40.0,
        zeynep: 35.0,
      });
      // Risk motoru yüzdeyi görür: 40/50 = %80.
      expect(view.scoresFor(ali), [80.0]);
    },
  );
}
