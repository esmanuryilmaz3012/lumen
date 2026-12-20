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
        displayName: 'Veli 1',
        linkedStudentIds: ['s1'],
      ),
      RosterMember(
        id: 'g2',
        role: MemberRole.guardian,
        displayName: 'Veli 2',
        linkedStudentIds: ['s2'],
      ),
    ],
  );

  Map<String, Object?> data({
    String studentId = 's1',
    AiTask task = AiTask.examAnalysis,
    String text = 'Son sınavlarda düzenli bir artış var.',
    String approvedBy = 't1',
    String audience = AiNoteAudience.studentGuardian,
    String locale = 'tr',
  }) =>
      aiNoteData(
        studentId: studentId,
        task: task,
        source: AiSource.template,
        locale: locale,
        text: text,
        approvedBy: approvedBy,
        audience: audience,
      );

  String? problem(Map<String, Object?> d) {
    final e = EventWriter(deviceId: 'd', now: () => 1).create(
      EventTypes.aiNote,
      d,
    );
    return clientEventProblem(roster, e, exists: (_) => false);
  }

  group('kurallar', () {
    test('geçerli not kabul edilir', () {
      expect(problem(data()), isNull);
      expect(
        problem(data(
            task: AiTask.guardianDraft, audience: AiNoteAudience.guardian)),
        isNull,
      );
    });

    test('devamsızlık kontrol listesi öğrenciye veya veliye gönderilemez', () {
      expect(problem(data(task: AiTask.absenceChecklist)),
          contains('gönderilemez'));
      expect(
        problem(data(
            task: AiTask.absenceChecklist, audience: AiNoteAudience.guardian)),
        contains('gönderilemez'),
      );
    });

    test('veli taslağı öğrenciye gönderilemez', () {
      expect(problem(data(task: AiTask.guardianDraft)),
          contains('yalnızca veliye'));
    });

    test('sağlık veya aile ifadesi içeren metin reddedilir', () {
      expect(problem(data(text: 'Ahmet hasta olduğu için gelmedi.')),
          contains('hasta'));
      expect(problem(data(text: 'The student was sick.', locale: 'en')),
          contains('sick'));
    });

    test('diğer ret nedenleri', () {
      expect(problem({...data(), 'task': 'tahmin'}), contains('görev'));
      expect(problem({...data(), 'source': 'insan'}), contains('kaynak'));
      expect(problem(data(locale: 'ku')), contains('dil'));
      expect(problem(data(audience: 'herkes')), contains('hedef kitle'));
      expect(problem(data(approvedBy: 'g1')), contains('öğretmen'));
      expect(problem(data(text: '   ')), contains('gerekli'));
      expect(problem(data(text: 'a' * (aiNoteMaxLength + 1))),
          contains('en fazla'));
      expect(problem(data(studentId: 'g1')), contains('öğrenci'));
    });

    test('metin onayda kırpılır', () {
      expect(data(text: '  merhaba \n')['text'], 'merhaba');
    });
  });

  group('kesit ve okuma', () {
    final w = EventWriter(deviceId: 'ogretmen', now: () => 1000);
    final forBoth = w.create(EventTypes.aiNote, data());
    final forGuardian = w.create(
      EventTypes.aiNote,
      data(task: AiTask.guardianDraft, audience: AiNoteAudience.guardian),
    );
    final otherStudent = w.create(EventTypes.aiNote, data(studentId: 's2'));
    final removed = w.create(EventTypes.aiNote, data(text: 'Geri alınan not'));
    final undo = w.create(EventTypes.delete, {'targetId': removed.id});
    final log = EventLog([forBoth, forGuardian, otherStudent, removed, undo]);

    test('veli kendi çocuğunun bütün notlarını alır', () {
      final slice = projectForMember(log, roster, 'g1');
      expect(slice.ids, {forBoth.id, forGuardian.id, removed.id, undo.id});
    });

    test('öğrenci yalnızca kendisine de yazılmış notu alır', () {
      final slice = projectForMember(log, roster, 's1');
      expect(slice.ids, {forBoth.id, removed.id, undo.id});
    });

    test('başka öğrencinin velisi notları görmez', () {
      final slice = projectForMember(log, roster, 'g2');
      expect(slice.ids, {otherStudent.id});
    });

    test('aiNotesFor en yeni önce, silinenler hariç', () {
      final notes = aiNotesFor(log, 's1');
      expect(notes.map((n) => n.id), [forGuardian.id, forBoth.id]);
      expect(notes.last.task, AiTask.examAnalysis);
      expect(notes.last.source, AiSource.template);
      expect(notes.last.audience, AiNoteAudience.studentGuardian);
      expect(notes.last.approvedBy, 't1');
      expect(
          aiNotesFor(projectForMember(log, roster, 's1'), 's1')
              .map((n) => n.id),
          [forBoth.id]);
    });
  });
}
