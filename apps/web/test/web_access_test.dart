// Web girişi, roster kuralı, PIN kilidi, toplu yoklama ve hub eşitlemesi:
// gerçek hub API'siyle (süreç içinde) uçtan uca.
import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_web/src/attendance_sheet.dart';
import 'package:lumen_web/src/auth/pin.dart';
import 'package:lumen_web/src/auth/web_access.dart';
import 'package:lumen_web/src/class_overview.dart';
import 'package:lumen_web/src/storage/local_data.dart';

import 'support.dart';

void main() {
  late HubFixture hub;

  setUp(() async => hub = await HubFixture.start());
  tearDown(() async => hub.dispose());

  Future<(Browser, ActiveSession, String)> signedIn() async {
    final classId = await hub.classWithTeacher();
    final b = await Browser.open(hub);
    final s = await b.access.teacherLogin(
      teacherUser,
      teacherPassword,
      teacherPin,
    );
    return (b, s, classId);
  }

  test('ilk giriş: hub sabitlenir, roster doğrulanır, sınıf gelir', () async {
    final (b, s, classId) = await signedIn();
    expect(s.account.classIds, [classId]);
    expect(s.tokenState, isA<TokenValid>());
    expect(b.data.hub!.hubId, hub.runtime.info.hubId);
    expect(b.data.classData(classId)!.name, '3-A');
    expect(await b.access.rosterDecision(s.account), SignInDecision.allowed);
    expect(b.data.lastSyncAt, isNotNull);
  });

  test('sonraki giriş hub kapalıyken yalnızca PIN ile yapılır', () async {
    final (b, s, _) = await signedIn();
    hub.online = false;
    final again = await b.reopen(hub);
    final (result, session) = await again.access.signInWithPin(
      s.account.id,
      teacherPin,
    );
    expect(result, isA<PinOk>());
    expect(session!.account.id, s.account.id);
  });

  test('hiçbir sınıfın roster\'ında olmayan öğretmen giremez', () async {
    await hub.runtime.service.createTeacher(
      username: 'sinifsiz',
      displayName: 'Sınıfsız',
      password: 'sinifsiz-sifre',
      pin: '4321',
    );
    final b = await Browser.open(hub);
    await expectLater(
      b.access.teacherLogin('sinifsiz', 'sinifsiz-sifre', '4321'),
      throwsA(
        isA<SignInError>().having(
          (e) => e.problem,
          'problem',
          SignInProblem.notInRoster,
        ),
      ),
    );
    expect(b.data.accounts, isEmpty);
  });

  test('imzası bozulmuş roster ile çevrimdışı giriş reddedilir', () async {
    final (b, s, classId) = await signedIn();
    final cd = b.data.classData(classId)!;
    final signed = cd.roster!;
    final forged = Roster(
      classId: signed.roster.classId,
      version: signed.roster.version,
      issuedAt: signed.roster.issuedAt,
      members: [
        ...signed.roster.members,
        const RosterMember(
          id: 'sahte',
          role: MemberRole.teacher,
          displayName: 'Sahte',
        ),
      ],
    );
    cd.roster = SignedRoster(
      roster: forged,
      signature: signed.signature,
      keyId: signed.keyId,
    );
    await b.data.saveClass(cd);
    await expectLater(
      b.access.signInWithPin(s.account.id, teacherPin),
      throwsA(isA<SignInError>()),
    );
  });

  test('yönetici hesabı web öğretmen girişini kullanamaz', () async {
    await hub.classWithTeacher();
    final b = await Browser.open(hub);
    await expectLater(
      b.access.teacherLogin('mudur', 'admin-sifresi', '9876'),
      throwsA(
        isA<SignInError>().having(
          (e) => e.problem,
          'problem',
          SignInProblem.wrongRole,
        ),
      ),
    );
  });

  test('başka bir hub\'a bağlanmaya çalışınca giriş reddedilir', () async {
    final (b, _, _) = await signedIn();
    final other = await HubFixture.start(school: 'Başka Okul');
    addTearDown(other.dispose);
    await other.classWithTeacher();
    final moved = await b.reopen(other);
    await expectLater(
      moved.access.teacherLogin(teacherUser, teacherPassword, teacherPin),
      throwsA(
        isA<SignInError>().having(
          (e) => e.problem,
          'problem',
          SignInProblem.hubChanged,
        ),
      ),
    );
  });

  test('5 hatalı PIN 5 dakika kilitler; sayfa yenilense de sürer', () async {
    var now = DateTime.utc(2026, 12, 21, 9);
    final classId = await hub.classWithTeacher();
    expect(classId, isNotEmpty);
    final b = await Browser.open(hub, clock: () => now);
    final s = await b.access.teacherLogin(
      teacherUser,
      teacherPassword,
      teacherPin,
    );
    for (var i = 0; i < pinLockThreshold - 1; i++) {
      final (r, _) = await b.access.signInWithPin(s.account.id, '0000');
      expect(r, isA<PinWrong>());
    }
    final (last, _) = await b.access.signInWithPin(s.account.id, '0000');
    expect(last, isA<PinLocked>());

    final reloaded = await b.reopen(hub, clock: () => now);
    final (r1, _) = await reloaded.access.signInWithPin(
      s.account.id,
      teacherPin,
    );
    expect(r1, isA<PinLocked>(), reason: 'doğru PIN de kilitte reddedilir');

    now = now.add(pinLockDuration + const Duration(seconds: 1));
    final (r2, _) = await reloaded.access.signInWithPin(
      s.account.id,
      teacherPin,
    );
    expect(r2, isA<PinOk>());
  });

  test('toplu yoklama çevrimdışı yazılır, eşitlemede hub\'a gider', () async {
    final classId = await hub.classWithTeacher();
    final ali = await hub.addStudent(classId, 'Ali');
    final zeynep = await hub.addStudent(classId, 'Zeynep');
    final b = await Browser.open(hub);
    final s = await b.access.teacherLogin(
      teacherUser,
      teacherPassword,
      teacherPin,
    );

    hub.online = false;
    const day = '2026-12-21';
    final cd = b.data.classData(classId)!;
    final saved = attendanceOn(cd.log, [ali, zeynep], day);
    final edited = {...allPresent(saved.keys), zeynep: AttendanceStatus.absent};
    final events = await b.access.recordEvents(
      s.account,
      classId,
      attendanceChanges(saved, edited, day),
    );
    expect(events, hasLength(2));
    expect(b.data.classData(classId)!.pending, hasLength(2));
    await expectLater(
      b.access.sync(),
      throwsA(
        isA<SignInError>().having(
          (e) => e.problem,
          'problem',
          SignInProblem.unreachable,
        ),
      ),
    );

    hub.online = true;
    final report = await b.access.sync();
    expect(report.sent, 2);
    expect(
      report.received,
      0,
      reason: 'kendi olaylarımız geri gelir, yeni değildir',
    );
    expect(b.data.classData(classId)!.pending, isEmpty);
    final onHub = [
      for (final e in hub.runtime.service.eventsSince(classId, 0)) e.event,
    ];
    // Hub kendi roster_change kayıtlarını da tutar; yoklamalar bizimkiler.
    expect({
      for (final e in onHub)
        if (e.type == EventTypes.attendance) e.id,
    }, events.map((e) => e.id).toSet());

    // Aynı olay seti hub'da ve web'de aynı risk sonucunu verir (§16).
    final roster = (await b.access.verifiedRoster(classId))!.roster;
    final asOf = DateTime.utc(2026, 12, 21);
    final web = classRiskRows(
      roster,
      b.data.classData(classId)!.log,
      asOf: asOf,
    );
    final fromHub = classRiskRows(roster, EventLog(onHub), asOf: asOf);
    expect(
      [
        for (final r in web)
          (r.member.id, r.status.overall, r.status.scoreText('tr')),
      ],
      [
        for (final r in fromHub)
          (r.member.id, r.status.overall, r.status.scoreText('tr')),
      ],
    );
    expect(
      web.firstWhere((r) => r.member.id == zeynep).status.inputs.absenceDays,
      1,
    );
  });

  test('ikinci tarayıcı diğerinin yoklamasını eşitlemeyle alır', () async {
    final classId = await hub.classWithTeacher();
    final ali = await hub.addStudent(classId, 'Ali');
    final first = await Browser.open(hub);
    final s1 = await first.access.teacherLogin(
      teacherUser,
      teacherPassword,
      teacherPin,
    );
    await first.access.recordEvents(s1.account, classId, [
      (
        EventTypes.attendance,
        {'studentId': ali, 'date': '2026-12-21', 'status': 'absent'},
      ),
    ]);
    await first.access.sync();

    final second = await Browser.open(hub);
    await second.access.teacherLogin(teacherUser, teacherPassword, teacherPin);
    final log = second.data.classData(classId)!.log;
    expect(
      attendanceOn(log, [ali], '2026-12-21')[ali],
      AttendanceStatus.absent,
    );
  });

  test('roster\'da olmayan öğrenci için yoklama yazılamaz', () async {
    final (b, s, classId) = await signedIn();
    await expectLater(
      b.access.recordEvents(s.account, classId, [
        (
          EventTypes.attendance,
          {'studentId': 'yok', 'date': '2026-12-21', 'status': 'present'},
        ),
      ]),
      throwsA(
        isA<SignInError>().having(
          (e) => e.problem,
          'problem',
          SignInProblem.invalidEvent,
        ),
      ),
    );
    expect(b.data.classData(classId)!.pending, isEmpty);
  });

  test('sınıftan çıkarılan öğrencinin bekleyen yoklaması hub\'da reddedilir '
      've tarayıcıdan silinir', () async {
    final classId = await hub.classWithTeacher();
    final ali = await hub.addStudent(classId, 'Ali');
    final b = await Browser.open(hub);
    final s = await b.access.teacherLogin(
      teacherUser,
      teacherPassword,
      teacherPin,
    );
    await b.access.recordEvents(s.account, classId, [
      (
        EventTypes.attendance,
        {'studentId': ali, 'date': '2026-12-21', 'status': 'absent'},
      ),
    ]);
    await hub.runtime.service.removeMember(classId, ali);
    final report = await b.access.sync();
    expect(report.rejected, hasLength(1));
    final cd = b.data.classData(classId)!;
    expect(cd.pending, isEmpty);
    expect(cd.log.live(EventTypes.attendance), isEmpty);
  });

  test('belirteç bitişine 3 gün kala uyarı, bitince eşitleme durur ama PIN '
      'girişi sürer', () async {
    var now = DateTime.now().toUtc();
    final classId = await hub.classWithTeacher();
    expect(classId, isNotEmpty);
    final b = await Browser.open(hub, clock: () => now);
    final s = await b.access.teacherLogin(
      teacherUser,
      teacherPassword,
      teacherPin,
    );
    final exp = s.account.tokenExpiresAt!;
    now = exp.subtract(const Duration(days: 2));
    expect(b.access.tokenState(s.account), isA<TokenExpiring>());
    now = exp.add(const Duration(minutes: 1));
    expect(b.access.tokenState(s.account), isA<TokenExpired>());
    final report = await b.access.sync();
    expect(report.needsReauth, [s.account.id]);
    final (r, _) = await b.access.signInWithPin(s.account.id, teacherPin);
    expect(r, isA<PinOk>());
  });

  test(
    'yerel veri şifreli: depoda okunabilir öğrenci veya okul adı yok',
    () async {
      final classId = await hub.classWithTeacher();
      await hub.addStudent(classId, 'Zeynep Yıldız');
      final (b, _, _) = await (() async {
        final br = await Browser.open(hub);
        final s = await br.access.teacherLogin(
          teacherUser,
          teacherPassword,
          teacherPin,
        );
        return (br, s, classId);
      })();
      final all = b.raw.raw.values.join();
      expect(all, isNot(contains('Zeynep')));
      expect(all, isNot(contains('Deneme Okulu')));
      expect(all, isNot(contains(teacherUser)));
      expect(b.data.lastSyncPath, SyncPath.lan);
    },
  );
}
