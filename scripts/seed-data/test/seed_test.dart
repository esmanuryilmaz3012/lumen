import 'dart:io';

import 'package:lumen_core/lumen_core.dart';
import 'package:lumen_hub/hub.dart';
import 'package:lumen_seed/seed_data.dart';
import 'package:test/test.dart';

void main() {
  final today = DateTime.utc(2026, 12, 18);

  test('her çalıştırmada aynı okul', () {
    final a = generateSchool(today: today);
    final b = generateSchool(today: today);
    expect(
      [
        for (final c in a.classes)
          for (final s in c.students) s.name
      ],
      [
        for (final c in b.classes)
          for (final s in c.students) s.name
      ],
    );
    expect(a.classes, hasLength(2));
    for (final c in a.classes) {
      expect(c.students, hasLength(25));
    }
    final names = {
      for (final c in a.classes)
        for (final s in c.students) s.name,
    };
    expect(names, hasLength(50), reason: 'adlar okulda tekil');
  });

  test('numaralar uydurma ve geçerli; rızasız SMS velisi de var', () {
    final s = generateSchool(today: today);
    final guardians = [
      for (final c in s.classes)
        for (final st in c.students) st.guardian,
    ];
    final sms = guardians.where((g) => g.phone != null).toList();
    expect(sms, isNotEmpty);
    for (final g in sms) {
      expect(g.phone, startsWith('0500 000'));
      expect(normalizePhone(g.phone!), isNotNull);
    }
    expect(sms.where((g) => !g.consent), isNotEmpty);
    expect(guardians.where((g) => g.phone == null && g.consent), isEmpty);
    expect(guardians.where((g) => g.language == 'ar'), isNotEmpty);
  });

  test('README demo giriş bilgilerini aynen yazar', () {
    final readme = File('../../README.md').readAsStringSync();
    for (final v in [
      demoPassphrase,
      demoAdminPassword,
      demoAdminPin,
      demoTeacherPassword,
      demoTeacherPin,
      ...demoInvites.keys,
      for (final (name, _) in demoInvites.values) name,
    ]) {
      expect(readme, contains(v));
    }
    expect(passphraseProblem(demoPassphrase), isNull);
    expect(passwordProblem(demoAdminPassword), isNull);
    expect(passwordProblem(demoTeacherPassword), isNull);
    expect(pinProblem(demoAdminPin), isNull);
    expect(pinProblem(demoTeacherPin), isNull);
  });

  test('hub kurulur ve her renk ile trend düzeltmesi görünür',
      timeout: const Timeout(Duration(minutes: 5)), () async {
    final dir = await Directory.systemTemp.createTemp('lumen_seed_');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } on FileSystemException {
        // Windows dosya kilidi; geçici klasör sonra temizlenir.
      }
    });
    final paths = HubPaths(Directory('${dir.path}/hub'));
    const secret = 'yalnizca-test-parolasi';
    await setupHub(
      paths: paths,
      schoolName: schoolName,
      adminUsername: adminUsername,
      adminDisplayName: adminDisplayName,
      adminPassword: secret,
      adminPin: '2468',
      passphrase: secret,
      kdfParams: KdfParams.testing,
    );
    final hub = await HubRuntime.open(
      paths,
      secret,
      kdfParams: KdfParams.testing,
    );
    final school = generateSchool(today: today);
    final summary = await seedHub(
      hub,
      school,
      teacherPassword: secret,
      teacherPin: '1357',
    );
    expect(summary.classes, 2);
    expect(summary.students, 50);
    expect(summary.guardians, 50);
    expect(summary.events, greaterThan(50 * 60));

    // `--demo`: README'deki her kod doğru kişiyi bir kez etkinleştirir.
    await openDemoInvites(hub, school);
    for (final MapEntry(key: code, value: (name, forGuardian))
        in demoInvites.entries) {
      final student = [
        for (final c in school.classes) ...c.students,
      ].singleWhere((s) => s.name == name);
      final grant = await hub.service.activate(code, clientIp: '127.0.0.1');
      expect(grant.member.id, forGuardian ? student.guardianId : student.id);
      await expectLater(
        hub.service.activate(code, clientIp: '127.0.0.1'),
        throwsException,
      );
    }

    for (final c in school.classes) {
      final log = hub.service.classLog(c.id!);
      final statuses = evaluateClass(
        log,
        [for (final s in c.students) s.id!],
        term: termFor(today),
        asOf: today,
      );
      final overall = {for (final s in statuses) s.overall};
      expect(overall, containsAll(Light.values), reason: c.name);
      final trendStudents = {
        for (final s in c.students)
          if (s.profile == Profile.trend) s.id,
      };
      for (final s
          in statuses.where((s) => trendStudents.contains(s.studentId))) {
        expect(s.result.exam.trendApplied, isTrue);
        expect(s.result.absence.trendApplied, isTrue);
      }
    }
  });
}
