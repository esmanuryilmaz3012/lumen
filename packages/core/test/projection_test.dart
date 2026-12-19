import 'package:lumen_core/lumen_core.dart';
import 'package:test/test.dart';

void main() {
  final roster = Roster(
    classId: '5A',
    version: 1,
    issuedAt: '2026-12-19T08:00:00Z',
    members: const [
      RosterMember(id: 't1', role: MemberRole.teacher, displayName: 'Öğretmen'),
      RosterMember(id: 's1', role: MemberRole.student, displayName: 'Ahmet'),
      RosterMember(id: 's2', role: MemberRole.student, displayName: 'Ayşe'),
      RosterMember(
        id: 'g1',
        role: MemberRole.guardian,
        displayName: 'Veli',
        linkedStudentIds: ['s1'],
      ),
    ],
  );

  final w = EventWriter(deviceId: 'ogretmen', now: () => 1);
  final s1Absent = w.create(EventTypes.attendance, {
    'studentId': 's1',
    'date': '2026-12-01',
    'status': 'absent',
  });
  final s2Absent = w.create(EventTypes.attendance, {
    'studentId': 's2',
    'date': '2026-12-01',
    'status': 'absent',
  });
  final s1Meeting = w.create(EventTypes.meeting, {
    'studentId': 's1',
    'guardianId': 'g1',
    'date': '2026-12-02',
    'note': 'Serbest metin: öğrenci ve veli hakkında notlar',
  });
  final s2Exam = w.create(EventTypes.examResult, {
    'studentId': 's2',
    'examId': 'e1',
    'date': '2026-12-03',
    'score': 30,
  });
  final note = w.create(EventTypes.lessonNote, {
    'classId': '5A',
    'title': 'Kesirler',
    'body': '...',
  });
  final sms = w.create(EventTypes.smsApproval, {
    'smsId': 'x',
    'studentId': 's1',
    'approvedBy': 't1',
  });
  final deleteS1 = w.create(EventTypes.delete, {'targetId': s1Absent.id});
  final deleteS2 = w.create(EventTypes.delete, {'targetId': s2Absent.id});
  final full = EventLog([
    s1Absent,
    s2Absent,
    s1Meeting,
    s2Exam,
    note,
    sms,
    deleteS1,
    deleteS2,
  ]);

  test('öğretmen tam günlüğü alır', () {
    expect(projectForMember(full, roster, 't1').length, full.length);
  });

  test('öğrenci yalnızca kendi verisini ve sınıf geneli içeriği alır', () {
    final slice = projectForMember(full, roster, 's1');
    expect(slice.ids, {s1Absent.id, s1Meeting.id, note.id, deleteS1.id});
    expect(slice.contains(s2Absent.id), isFalse);
    expect(slice.contains(s2Exam.id), isFalse);
    expect(slice.contains(sms.id), isFalse,
        reason: 'SMS onayı öğretmen içidir');
    expect(slice.contains(deleteS2.id), isFalse);
  });

  test('görüşme notu kesitte çıkarılır', () {
    final meeting = projectForMember(full, roster, 's1')[s1Meeting.id]!;
    expect(meeting.data.keys.toSet(), {'studentId', 'date'});
  });

  test('veli yalnızca bağlı öğrencisinin verisini alır', () {
    final slice = projectForMember(full, roster, 'g1');
    expect(slice.contains(s1Meeting.id), isTrue);
    expect(slice.contains(s2Exam.id), isFalse);
  });

  test('kesitteki risk sonucu tam günlükle aynıdır', () {
    final term = Term.fromDays('2026-09-01', '2027-01-31');
    final asOf = parseDay('2026-12-19');
    for (final viewer in ['s1', 'g1']) {
      final fromSlice = riskInputsFromLog(
        projectForMember(full, roster, viewer),
        's1',
        term: term,
        asOf: asOf,
      );
      final fromFull = riskInputsFromLog(full, 's1', term: term, asOf: asOf);
      expect(fromSlice.toJson(), fromFull.toJson(), reason: viewer);
    }
  });

  test('roster\'da olmayan kişi için kesit üretilmez', () {
    expect(
        () => projectForMember(full, roster, 'yabanci'), throwsArgumentError);
  });
}
