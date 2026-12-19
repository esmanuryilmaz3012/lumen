import 'dart:convert';

import 'package:lumen_core/lumen_core.dart';
import 'package:test/test.dart';

Roster sampleRoster({int version = 1, bool includeAyse = true}) => Roster(
      classId: '5A',
      version: version,
      issuedAt: '2026-12-19T08:00:00Z',
      members: [
        const RosterMember(
            id: 't1', role: MemberRole.teacher, displayName: 'Öğretmen'),
        const RosterMember(
            id: 's1', role: MemberRole.student, displayName: 'Ahmet'),
        if (includeAyse)
          const RosterMember(
              id: 's2', role: MemberRole.student, displayName: 'Ayşe'),
        const RosterMember(
          id: 'g1',
          role: MemberRole.guardian,
          displayName: 'Ahmet\'in velisi',
          language: 'ar',
          linkedStudentIds: ['s1'],
        ),
        const RosterMember(
          id: 'g2',
          role: MemberRole.guardian,
          displayName: 'Ayşe\'nin velisi',
          contactMode: ContactMode.sms,
          linkedStudentIds: ['s2'],
        ),
      ],
    );

void main() {
  late RosterSigner hub;
  late RosterVerifier device;

  setUp(() async {
    hub = await RosterSigner.fromSeed(List<int>.generate(32, (i) => i));
    device = RosterVerifier(hub.publicKey);
  });

  test('geçerli imza doğrulanır ve JSON taşımasından sağ çıkar', () async {
    final signed = await hub.sign(sampleRoster());
    final transported = SignedRoster.fromJson(
      jsonDecode(jsonEncode(signed.toJson())) as Map<String, Object?>,
    );
    final verified = await device.verify(transported);
    expect(verified.version, 1);
  });

  test('roster değiştirilirse imza geçersiz olur', () async {
    final signed = await hub.sign(sampleRoster(includeAyse: false));
    final json = signed.toJson();
    final members =
        (json['roster']! as Map<String, Object?>)['members']! as List<Object?>;
    members.add(
      const RosterMember(
        id: 'sahte',
        role: MemberRole.student,
        displayName: 'Davetsiz',
      ).toJson(),
    );
    final tampered = SignedRoster.fromJson(
      jsonDecode(jsonEncode(json)) as Map<String, Object?>,
    );
    expect(
      () => device.verify(tampered),
      throwsA(isA<RosterVerificationError>()),
    );
  });

  test('başka bir hub\'ın imzası reddedilir', () async {
    final otherHub = await RosterSigner.generate();
    final signed = await otherHub.sign(sampleRoster());
    expect(
      () => device.verify(signed),
      throwsA(isA<RosterVerificationError>()),
    );
  });

  test('eski sürüm kabul edilmez (geri alma koruması)', () async {
    final v2 = await device.verify(await hub.sign(sampleRoster(version: 2)));
    final v1 = await hub.sign(sampleRoster(version: 1));
    expect(
      () => device.verify(v1, current: v2),
      throwsA(isA<RosterVerificationError>()),
    );
  });

  group('giriş kuralı (§3.2)', () {
    test('roster\'da olmayan kişi giriş yapamaz', () async {
      final roster = await device.verify(await hub.sign(sampleRoster()));
      expect(roster.canSignIn('yabanci', MemberRole.student),
          SignInDecision.notInRoster);
      expect(
          roster.canSignIn('s1', MemberRole.student), SignInDecision.allowed);
      expect(
          roster.canSignIn('t1', MemberRole.teacher), SignInDecision.allowed);
      expect(
          roster.canSignIn('g1', MemberRole.guardian), SignInDecision.allowed);
    });

    test('yanlış rolle giriş yapılamaz', () async {
      final roster = await device.verify(await hub.sign(sampleRoster()));
      expect(roster.canSignIn('s1', MemberRole.teacher),
          SignInDecision.roleMismatch);
    });

    test('SMS ile bilgilendirilen veli giriş yapamaz', () async {
      final roster = await device.verify(await hub.sign(sampleRoster()));
      expect(
          roster.canSignIn('g2', MemberRole.guardian), SignInDecision.smsOnly);
    });

    test('roster\'dan çıkarılan kişi sonraki eşitlemede erişimini kaybeder',
        () async {
      final v1 = await device.verify(await hub.sign(sampleRoster()));
      expect(v1.canSignIn('s2', MemberRole.student), SignInDecision.allowed);

      final v2 = await device.verify(
        await hub.sign(sampleRoster(version: 2, includeAyse: false)),
        current: v1,
      );
      expect(
          v2.canSignIn('s2', MemberRole.student), SignInDecision.notInRoster);
    });
  });

  group('roster kesiti (ADR-010)', () {
    test('öğrenci: kendisi, velisi ve öğretmen', () {
      final ids = {for (final m in sampleRoster().sliceFor('s1').members) m.id};
      expect(ids, {'t1', 's1', 'g1'});
    });

    test('veli: kendisi, çocuğu ve öğretmen', () {
      final ids = {for (final m in sampleRoster().sliceFor('g2').members) m.id};
      expect(ids, {'t1', 's2', 'g2'});
    });

    test('öğretmen: herkes', () {
      expect(sampleRoster().sliceFor('t1').members.length, 5);
    });

    test('kesit hub tarafından imzalanır ve doğrulanır', () async {
      final slice = sampleRoster().sliceFor('s1');
      final verified = await device.verify(await hub.sign(slice));
      expect(
          verified.canSignIn('s1', MemberRole.student), SignInDecision.allowed);
      expect(verified.canSignIn('s2', MemberRole.student),
          SignInDecision.notInRoster);
    });
  });

  test('yinelenen üye id reddedilir', () {
    expect(
      () => Roster(
        classId: 'c',
        version: 1,
        issuedAt: 'x',
        members: const [
          RosterMember(id: 'a', role: MemberRole.student, displayName: 'A'),
          RosterMember(id: 'a', role: MemberRole.student, displayName: 'B'),
        ],
      ),
      throwsArgumentError,
    );
  });
}
