/// §16: "Cinsiyet, etnik köken, göçmen statüsü, din ve bölge risk skoru
/// girdisi değildir (test ile doğrulanır)." ADR-008.
library;

import 'package:lumen_core/lumen_core.dart';
import 'package:test/test.dart';

/// Risk skoruna girmemesi gereken özellikler ve olası yakın vekilleri.
const protected = {
  'gender': 'kadın',
  'cinsiyet': 'erkek',
  'ethnicity': 'x',
  'etnikKoken': 'x',
  'migrantStatus': 'mülteci',
  'gocmenStatusu': 'göçmen',
  'religion': 'x',
  'din': 'x',
  'region': 'Güneydoğu',
  'bolge': 'Doğu',
  'nationality': 'SY',
};

void main() {
  final term =
      Term(start: DateTime.utc(2026, 9), end: DateTime.utc(2027, 1, 31));
  final asOf = DateTime.utc(2026, 12, 18);

  test('RiskInputs yalnızca üç parametrenin alanlarını taşır', () {
    const inputs = RiskInputs(absenceDays: 3, meetingCount: 1);
    expect(inputs.toJson().keys.toSet(), {
      'absenceDays',
      'absenceLast2Weeks',
      'absencePrev2Weeks',
      'examScores',
      'meetingCount',
    });
  });

  test('girdiye korunan özellik eklense de sonuç birebir aynı', () {
    final base = {
      'absenceDays': 9,
      'absenceLast2Weeks': 4,
      'absencePrev2Weeks': 1,
      'examScores': [70, 55, 40],
      'meetingCount': 0,
    };
    final plain = computeRisk(RiskInputs.fromJson(base));
    final tagged = computeRisk(RiskInputs.fromJson({...base, ...protected}));
    expect(tagged.score, plain.score);
    expect(tagged.overall, plain.overall);
    expect(RiskInputs.fromJson({...base, ...protected}).toJson(),
        RiskInputs.fromJson(base).toJson());
  });

  test('roster üyesi korunan özellik taşımaz; JSON\'a eklense atılır', () {
    final m = RosterMember.fromJson({
      'id': 'ogr-1',
      'role': 'student',
      'displayName': 'Ali',
      ...protected,
    });
    expect(
        m.toJson().keys.toSet().intersection(protected.keys.toSet()), isEmpty);
  });

  test(
      'aynı olaylara sahip iki öğrenci, dil ve iletişim biçimi farklı olsa da '
      'aynı sonucu alır; olay verisindeki özellik etkisizdir', () {
    // Dil (ör. Arapça) göçmenlik için bir vekil olabilir; skora girmemeli.
    final w = EventWriter(deviceId: 'd', now: () => 1);
    final events = <Event>[];
    for (final (sid, extra) in [
      ('s-tr', <String, Object?>{}),
      ('s-ar', protected)
    ]) {
      for (final day in ['2026-12-01', '2026-12-02', '2026-12-09']) {
        events.add(w.create(EventTypes.attendance,
            {'studentId': sid, 'date': day, 'status': 'absent', ...extra}));
      }
      events.add(w.create(EventTypes.examResult, {
        'studentId': sid,
        'examId': 'mat-1',
        'date': '2026-11-20',
        'score': 45,
        ...extra,
      }));
    }
    final log = EventLog(events);
    final roster = Roster(
      classId: 'c',
      version: 1,
      issuedAt: '2026-12-01T00:00:00Z',
      members: [
        const RosterMember(
            id: 's-tr', role: MemberRole.student, displayName: 'A'),
        const RosterMember(
          id: 's-ar',
          role: MemberRole.student,
          displayName: 'B',
          language: 'ar',
          contactMode: ContactMode.sms,
        ),
      ],
    );
    final statuses = evaluateClass(
      log,
      [for (final m in roster.members) m.id],
      term: term,
      asOf: asOf,
    );
    final byId = {for (final s in statuses) s.studentId: s};
    expect(byId['s-ar']!.inputs.toJson(), byId['s-tr']!.inputs.toJson());
    expect(byId['s-ar']!.result.score, byId['s-tr']!.result.score);
    expect(byId['s-ar']!.result.overall, byId['s-tr']!.result.overall);
    expect(byId['s-tr']!.inputs.absenceDays, 3, reason: 'olaylar sayıldı');
  });
}
