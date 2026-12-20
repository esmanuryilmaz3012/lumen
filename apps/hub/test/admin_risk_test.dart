/// Müdür için salt-okunur sınıf listesi ve risk girdileri (#8, ADR-042).
library;

import 'package:lumen_core/lumen_core.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  late TestHub hub;
  late String admin;
  late String teacher;
  late String classId;
  late DateTime now;

  setUp(() async {
    // Sertifika gerçek saatle üretilir; sonra dönem hesabı sabit güne geçer.
    now = DateTime.now().toUtc();
    hub = await TestHub.create(clock: () => now);
    now = DateTime.utc(2026, 12, 20, 10);
    (teacher: teacher, classId: classId) = await hub.classWithTeacher();
    admin = await hub.api.login('mudur', 'admin-sifresi', '9876');
    for (final m in [
      {'id': 'ogr-z', 'role': 'student', 'displayName': 'Zeynep'},
      {'id': 'ogr-a', 'role': 'student', 'displayName': 'Ali'},
      {
        'id': 'veli-1',
        'role': 'guardian',
        'displayName': 'Ayşe Veli',
        'language': 'ar',
        'linkedStudentIds': ['ogr-a'],
      },
    ]) {
      final (s, b) = await hub.api.call(
        'POST',
        '/api/v1/classes/$classId/members',
        token: teacher,
        body: m,
      );
      expect(s, 201, reason: '$b');
    }
    final w = EventWriter(deviceId: 'tablet');
    final (s, b) = await hub.api.call(
      'POST',
      '/api/v1/classes/$classId/events',
      token: teacher,
      body: {
        'events': [
          for (final day in ['2026-12-01', '2026-12-02', '2026-12-15'])
            w.create(EventTypes.attendance, {
              'studentId': 'ogr-a',
              'date': day,
              'status': 'absent',
            }).toJson(),
          w.create(EventTypes.examResult, {
            'studentId': 'ogr-a',
            'examId': 'sinav-1',
            'date': '2026-11-10',
            'score': 45,
            'maxScore': 100,
          }).toJson(),
          w.create(EventTypes.meeting, {
            'studentId': 'ogr-a',
            'guardianId': 'veli-1',
            'date': '2026-12-10',
            'note': 'özel not: müdüre gitmemeli',
          }).toJson(),
        ],
      },
    );
    expect(s, 200, reason: '$b');
  });

  tearDown(() => hub.dispose());

  test('admin sınıf listesini ve öğrenci sayısını görür', () async {
    final (s, b) =
        await hub.api.call('GET', '/api/v1/admin/classes', token: admin);
    expect(s, 200);
    expect(b['classes'], [
      {'id': classId, 'name': '3-A', 'studentCount': 2},
    ]);
  });

  test('risk girdileri olaylara uyar; ham olay ve veli bilgisi yok', () async {
    final (s, b) = await hub.api
        .call('GET', '/api/v1/admin/classes/$classId/risk', token: admin);
    expect(s, 200, reason: '$b');
    expect(b['term'], {'start': '2026-09-01', 'end': '2027-01-31'});
    expect(b['asOf'], '2026-12-20');
    final students = (b['students']! as List).cast<Map<String, Object?>>();
    expect(students.map((x) => x['displayName']), ['Ali', 'Zeynep']);

    final ali =
        RiskInputs.fromJson(students.first['inputs']! as Map<String, Object?>);
    expect(ali.absenceDays, 3);
    expect(ali.examScores, [45.0]);
    expect(ali.meetingCount, 1);
    final zeynep =
        RiskInputs.fromJson(students.last['inputs']! as Map<String, Object?>);
    expect(zeynep.absenceDays, 0);
    expect(zeynep.examScores, isEmpty);

    // Yalnızca bu alanlar; veli, not veya olay yok (KVKK, ADR-010).
    expect(b.keys.toSet(), {'classId', 'term', 'asOf', 'students'});
    for (final st in students) {
      expect(st.keys.toSet(), {'studentId', 'displayName', 'inputs'});
    }
    final text = '$b';
    for (final leak in ['veli-1', 'Ayşe Veli', 'özel not', 'events']) {
      expect(text, isNot(contains(leak)));
    }
  });

  test('öğretmen 403 alır, olmayan sınıf 404 döner', () async {
    for (final path in [
      '/api/v1/admin/classes',
      '/api/v1/admin/classes/$classId/risk',
    ]) {
      final (s, _) = await hub.api.call('GET', path, token: teacher);
      expect(s, 403, reason: path);
    }
    final (s, _) =
        await hub.api.call('GET', '/api/v1/admin/classes', token: null);
    expect(s, 401);
    final (nf, _) = await hub.api
        .call('GET', '/api/v1/admin/classes/yok/risk', token: admin);
    expect(nf, 404);
  });
}
