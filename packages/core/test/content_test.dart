/// İçerik (ödev, ders notu, YouTube linki) ve veli rızası kuralları
/// (Adım 6, ADR-018).
library;

import 'package:lumen_core/lumen_core.dart';
import 'package:test/test.dart';

void main() {
  group('isYoutubeUrl', () {
    test('kabul edilen YouTube adresleri', () {
      for (final u in [
        'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
        'https://youtube.com/watch?v=dQw4w9WgXcQ&t=42',
        'https://m.youtube.com/watch?v=dQw4w9WgXcQ',
        'https://youtu.be/dQw4w9WgXcQ',
        'https://www.youtube.com/shorts/abcDEF12345',
        'https://www.youtube.com/embed/dQw4w9WgXcQ',
        'https://www.youtube.com/playlist?list=PLabcdefghijKLM',
        '  https://youtu.be/dQw4w9WgXcQ  ',
      ]) {
        expect(isYoutubeUrl(u), isTrue, reason: u);
      }
    });

    test('reddedilen adresler', () {
      for (final u in [
        '',
        'youtube',
        'https://example.com/watch?v=dQw4w9WgXcQ',
        'https://youtube.com.example.com/watch?v=dQw4w9WgXcQ',
        'https://www.youtube.com/watch',
        'https://www.youtube.com/@kanal',
        'https://youtu.be/',
        'https://user:pw@youtube.com/watch?v=dQw4w9WgXcQ',
        'https://youtube.com:8443/watch?v=dQw4w9WgXcQ',
        'javascript:alert(1)',
        'ftp://youtu.be/dQw4w9WgXcQ',
      ]) {
        expect(isYoutubeUrl(u), isFalse, reason: u);
      }
    });
  });

  group('olay kuralları', () {
    final roster = Roster(
      classId: '3-A',
      version: 1,
      issuedAt: '2026-12-20T00:00:00Z',
      members: const [
        RosterMember(id: 't', role: MemberRole.teacher, displayName: 'T'),
        RosterMember(id: 's1', role: MemberRole.student, displayName: 'Ali'),
        RosterMember(id: 's2', role: MemberRole.student, displayName: 'Banu'),
        RosterMember(
          id: 'v1',
          role: MemberRole.guardian,
          displayName: 'Veli',
          linkedStudentIds: ['s1'],
        ),
      ],
    );
    final w = EventWriter(deviceId: 'd', now: () => 1);
    String? problem(String type, Map<String, Object?> data) =>
        clientEventProblem(roster, w.create(type, data), exists: (_) => false);

    test('ders notu: YouTube dışı link ve başka sınıf reddedilir', () {
      final ok = {'classId': '3-A', 'title': 'Kesirler', 'body': 'Özet'};
      expect(problem(EventTypes.lessonNote, ok), isNull);
      expect(
        problem(EventTypes.lessonNote, {
          ...ok,
          'youtubeUrl': 'https://youtu.be/dQw4w9WgXcQ',
        }),
        isNull,
      );
      expect(
        problem(EventTypes.lessonNote, {
          ...ok,
          'youtubeUrl': 'https://example.com/x',
        }),
        isNotNull,
      );
      expect(
          problem(EventTypes.lessonNote, {...ok, 'classId': '4-B'}), isNotNull);
      expect(problem(EventTypes.lessonNote, {...ok, 'title': ' '}), isNotNull);
    });

    test('ödev: teslim tarihi gün biçiminde', () {
      final ok = {
        'classId': '3-A',
        'title': 'Sayfa 12',
        'dueDate': '2026-12-25'
      };
      expect(problem(EventTypes.assignment, ok), isNull);
      expect(
        problem(EventTypes.assignment, {...ok, 'dueDate': '25.12.2026'}),
        isNotNull,
      );
    });

    test('rıza: veli o öğrenciye bağlı olmalı', () {
      Map<String, Object?> c(String sid, String gid) => {
            'studentId': sid,
            'guardianId': gid,
            'granted': true,
          };
      expect(problem(EventTypes.consent, c('s1', 'v1')), isNull);
      expect(problem(EventTypes.consent, c('s2', 'v1')), isNotNull);
      expect(problem(EventTypes.consent, c('s1', 't')), isNotNull);
      expect(
        problem(EventTypes.consent, {...c('s1', 'v1'), 'granted': 'evet'}),
        isNotNull,
      );
    });
  });

  test('içerik listeleri: silinen düşer; ödev teslim sırasıyla', () {
    final w = EventWriter(deviceId: 'd', now: () => 1);
    final a1 = w.create(EventTypes.assignment, {
      'classId': '3-A',
      'title': 'geç',
      'dueDate': '2026-12-30',
    });
    final a2 = w.create(EventTypes.assignment, {
      'classId': '3-A',
      'title': 'erken',
      'dueDate': '2026-12-22',
    });
    final n1 = w.create(EventTypes.lessonNote, {
      'classId': '3-A',
      'title': 'eski',
      'body': '',
    });
    final n2 = w.create(EventTypes.lessonNote, {
      'classId': '3-A',
      'title': 'yeni',
      'body': '',
    });
    final log = EventLog([
      a1,
      a2,
      n1,
      n2,
      w.create(EventTypes.delete, {'targetId': n1.id}),
    ]);
    expect([for (final e in assignmentsOf(log)) e.id], [a2.id, a1.id]);
    expect([for (final e in lessonNotesOf(log)) e.id], [n2.id]);
  });
}
