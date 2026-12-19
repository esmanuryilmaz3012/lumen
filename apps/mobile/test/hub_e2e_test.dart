/// Uçtan uca: gerçek hub + gerçek şifreli veritabanı.
/// Eşleşme → öğretmen girişi → öğrenci aktivasyonu → çevrimdışı PIN →
/// roster'dan çıkarılınca erişimin kaybı.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_mobile/src/app_controller.dart';
import 'package:lumen_mobile/src/auth/local_auth.dart';
import 'package:lumen_mobile/src/auth/sign_in.dart';
import 'package:lumen_mobile/src/hub/pairing.dart';
import 'package:lumen_mobile/src/storage/local_store.dart';

import 'support.dart';

void main() {
  late HubFixture hub;
  late DeviceFixture dev;
  late DateTime now;
  late String classId;

  setUp(() async {
    now = DateTime.now().toUtc();
    hub = await HubFixture.start();
    dev = await DeviceFixture.create(clock: () => now);
    classId = await hub.classWithTeacher();
    dev.store.savePairing(await pairWithHub(hub.code));
  });

  tearDown(() async {
    await dev.dispose();
    await hub.dispose();
  });

  /// Hub kapalıyken (ağ yok) çalışan PIN girişi.
  Future<void> offline() => hub.servers.close();

  test('ağ durumu: hub kapanınca kendiliğinden "bağlı değil" olur', () async {
    final app = AppController(store: dev.store, access: dev.access);
    addTearDown(app.dispose);
    await app.checkHub();
    expect(app.hubReachable, isTrue);

    var notified = 0;
    app.addListener(() => notified++);
    await app.checkHub(); // değişiklik yok → ekran boşuna yenilenmez
    expect(notified, 0);

    await offline();
    await app.checkHub();
    expect(app.hubReachable, isFalse);
    expect(notified, 1);
  });

  test(
    'öğretmen: ilk giriş hub ile, sonrası çevrimdışı yalnızca PIN',
    () async {
      final s = await dev.access.teacherLogin('Ayse', 'ogretmen-sifre', '1234');
      expect(s.account.displayName, 'Ayşe Öğretmen');
      expect(s.account.classIds, [classId]);
      expect(s.tokenState, isA<TokenValid>());
      expect(dev.store.roster(classId), isNotNull);
      expect(dev.store.lastSync, now, reason: 'giriş bir eşitlemedir');
      expect(dev.store.account(s.account.id)!.pinHash, isNot(contains('1234')));

      await offline();
      final (ok, session) = await dev.access.signInWithPin(
        s.account.id,
        '1234',
      );
      expect(ok, isA<PinOk>());
      expect(session!.account.role, MemberRole.teacher);
      final (wrong, _) = await dev.access.signInWithPin(s.account.id, '9999');
      expect(wrong, isA<PinWrong>());
    },
  );

  test('öğretmen: yanlış şifre ve sınıfı olmayan öğretmen', () async {
    expect(
      () => dev.access.teacherLogin('ayse', 'yanlis-sifre', '1234'),
      throwsA(
        isA<SignInError>().having(
          (e) => e.problem,
          'p',
          SignInProblem.invalidCredentials,
        ),
      ),
    );
    await hub.runtime.service.createTeacher(
      username: 'sinifsiz',
      displayName: 'Sınıfsız',
      password: 'ogretmen-sifre',
      pin: '1111',
    );
    expect(
      () => dev.access.teacherLogin('sinifsiz', 'ogretmen-sifre', '1111'),
      throwsA(
        isA<SignInError>().having(
          (e) => e.problem,
          'p',
          SignInProblem.notInRoster,
        ),
      ),
    );
  });

  test('öğrenci: aktivasyon → kesit doğrulanır → çevrimdışı PIN', () async {
    await hub.addMember(classId, {
      'id': 'ogr-2',
      'role': 'student',
      'displayName': 'Zeynep',
    });
    final code = await hub.addMember(classId, {
      'id': 'ogr-1',
      'role': 'student',
      'displayName': 'Ali',
    });
    final s = await dev.access.activate(code!, '2468');
    expect(s.account.role, MemberRole.student);
    expect(s.account.className, '3-A');
    expect(dev.store.lastSync, now, reason: 'aktivasyon bir eşitlemedir');

    // Cihazda yalnızca kendi kesiti var (KVKK, ADR-010).
    final roster = dev.store.roster(classId)!;
    expect(roster.roster.member('ogr-2'), isNull);
    expect(jsonEncode(roster.toJson()), isNot(contains('Zeynep')));
    expect(dev.store.slice('ogr-1'), isNotNull);

    await offline();
    final (ok, _) = await dev.access.signInWithPin('ogr-1', '2468');
    expect(ok, isA<PinOk>());
  });

  test('SMS velisi uygulamaya giremez; kodu da yoktur', () async {
    await hub.addMember(classId, {
      'id': 'ogr-1',
      'role': 'student',
      'displayName': 'Ali',
    });
    final code = await hub.addMember(classId, {
      'id': 'veli-1',
      'role': 'guardian',
      'displayName': 'Hasan',
      'contactMode': 'sms',
      'linkedStudentIds': ['ogr-1'],
    });
    expect(code, isNull);
  });

  test('roster\'dan çıkarılan öğrenci eşitlemede erişimini kaybeder', () async {
    final code = await hub.addMember(classId, {
      'id': 'ogr-1',
      'role': 'student',
      'displayName': 'Ali',
    });
    await dev.access.activate(code!, '2468');
    await hub.runtime.service.removeMember(classId, 'ogr-1');

    final report = await dev.access.sync();
    expect(report.removedAccounts, ['ogr-1']);
    expect(dev.store.account('ogr-1'), isNull);
    expect(dev.store.slice('ogr-1'), isNull);
    expect(dev.store.roster(classId), isNull);
    expect(
      () => dev.access.signInWithPin('ogr-1', '2468'),
      throwsA(
        isA<SignInError>().having(
          (e) => e.problem,
          'p',
          SignInProblem.notInRoster,
        ),
      ),
    );
  });

  test(
    'öğretmen eşitlemesi: çıkarılan öğrenci öğretmen roster\'ından da gider',
    () async {
      await hub.addMember(classId, {
        'id': 'ogr-1',
        'role': 'student',
        'displayName': 'Ali',
      });
      final t = await dev.access.teacherLogin('ayse', 'ogretmen-sifre', '1234');
      expect(dev.store.roster(classId)!.roster.member('ogr-1'), isNotNull);
      await hub.runtime.service.removeMember(classId, 'ogr-1');
      final report = await dev.access.sync();
      expect(report.removedAccounts, isEmpty);
      expect(dev.store.roster(classId)!.roster.member('ogr-1'), isNull);
      expect(dev.store.account(t.account.id), isNotNull);
    },
  );

  test('imzası bozulmuş roster ile giriş yok (çevrimdışı)', () async {
    final s = await dev.access.teacherLogin('ayse', 'ogretmen-sifre', '1234');
    final signed = dev.store.roster(classId)!;
    final forged = Roster(
      classId: signed.roster.classId,
      version: signed.roster.version + 1,
      issuedAt: signed.roster.issuedAt,
      members: [
        ...signed.roster.members,
        const RosterMember(
          id: 'sahte',
          role: MemberRole.student,
          displayName: 'Sahte',
        ),
      ],
    );
    dev.store.saveRoster(
      SignedRoster(
        roster: forged,
        signature: signed.signature,
        keyId: signed.keyId,
      ),
    );
    dev.store.saveAccount(
      LocalAccount(
        id: 'sahte',
        role: MemberRole.student,
        displayName: 'Sahte',
        classIds: [classId],
        pinHash: await hashPin('1111', params: PinParams.testing),
      ),
    );
    expect(
      () => dev.access.signInWithPin('sahte', '1111'),
      throwsA(
        isA<SignInError>().having(
          (e) => e.problem,
          'p',
          SignInProblem.notInRoster,
        ),
      ),
    );
    expect(
      () => dev.access.signInWithPin(s.account.id, '1234'),
      throwsA(isA<SignInError>()),
      reason: 'bozuk roster öğretmene de izin vermez',
    );
  });

  test(
    'belirteç: 3 gün kala uyarı; süre dolunca PIN çalışır, eşitleme durur',
    () async {
      final s = await dev.access.teacherLogin('ayse', 'ogretmen-sifre', '1234');
      final exp = s.account.tokenExpiresAt!;

      now = exp.subtract(const Duration(days: 2, hours: 1));
      final (_, warn) = await dev.access.signInWithPin(s.account.id, '1234');
      expect(warn!.tokenState, isA<TokenExpiring>());
      expect((warn.tokenState as TokenExpiring).daysLeft, 3);

      now = exp.add(const Duration(minutes: 1));
      final (ok, expired) = await dev.access.signInWithPin(
        s.account.id,
        '1234',
      );
      expect(ok, isA<PinOk>());
      expect(expired!.tokenState, isA<TokenExpired>());
      final report = await dev.access.sync();
      expect(report.needsReauth, [s.account.id]);
      expect(
        dev.store.account(s.account.id),
        isNotNull,
        reason: 'veri silinmez',
      );
    },
  );
}
