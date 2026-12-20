import 'dart:convert';

import 'package:lumen_core/lumen_core.dart';
import 'package:test/test.dart';

final term = Term.fromDays('2026-09-08', '2027-01-22');
final asOf = parseDay('2026-12-19');

Event absent(EventWriter w, String sid, String day) =>
    w.create(EventTypes.attendance, {
      'studentId': sid,
      'date': day,
      'status': 'absent',
    });

Event exam(EventWriter w, String sid, String id, String day, num score,
        {String? title}) =>
    w.create(EventTypes.examResult, {
      'studentId': sid,
      'examId': id,
      'date': day,
      'score': score,
      if (title != null) 'title': title,
    });

const members = [
  RosterMember(id: 't1', role: MemberRole.teacher, displayName: 'Ayşe Demir'),
  RosterMember(id: 's1', role: MemberRole.student, displayName: 'Ali Kaya'),
  RosterMember(id: 's2', role: MemberRole.student, displayName: 'Zeynep Ak'),
  RosterMember(
    id: 'g1',
    role: MemberRole.guardian,
    displayName: 'Fatma Kaya',
    linkedStudentIds: ['s1'],
  ),
];

EventLog sampleLog() {
  final w = EventWriter(deviceId: 'd', now: () => 1);
  return EventLog([
    exam(w, 's1', 'e1', '2026-10-05', 80, title: 'Kesirler'),
    exam(w, 's1', 'e2', '2026-11-05', 70, title: 'Ondalık sayılar'),
    exam(w, 's1', 'e3', '2026-12-05', 40, title: 'Geometri'),
    // Pazartesi yoğun, son iki haftada artan devamsızlık.
    absent(w, 's1', '2026-11-02'),
    absent(w, 's1', '2026-11-09'),
    absent(w, 's1', '2026-12-07'),
    absent(w, 's1', '2026-12-14'),
    absent(w, 's1', '2026-12-15'),
    absent(w, 's1', '2026-12-16'),
  ]);
}

void main() {
  group('Katman 1 şablonları', () {
    test('sınav analizi: eğilim, en iyi/en kötü, öneriler', () {
      final f = ExamFacts.fromLog(sampleLog(), 's1', term: term, asOf: asOf);
      expect(f.trend, ExamTrend.down);
      expect(f.average!.round(), 63);
      expect(f.strongest!.title, 'Kesirler');
      expect(f.weakest!.title, 'Geometri');
      expect(f.suggestions, contains('review_weak_topics'));
      expect(f.suggestions.length, lessThanOrEqualTo(3));
      for (final s in f.suggestions) {
        expect(examSuggestionCodes, contains(s));
      }
    });

    test('sınav yoksa eğilim yetersiz, metin "not yok"', () {
      final f =
          ExamFacts.fromLog(EventLog(const []), 's1', term: term, asOf: asOf);
      final r = examAnalysisTemplate(f, locale: 'tr');
      expect(r.data['trend'], 'insufficient');
      expect(r.data['teacherSummary'], translate(SmsAiKeys.aiExamNone, 'tr'));
    });

    test('devamsızlık: örüntüler ve sabit neden listesi', () {
      final f = AbsenceFacts.fromLog(sampleLog(), 's1', term: term, asOf: asOf);
      expect(f.absenceDays, 6);
      expect(f.patterns, containsAll(['rising', 'monday_cluster']));
      expect(f.patterns, contains('consecutive_days'));
      expect(f.reasons, isNotEmpty);
      for (final r in f.reasons) {
        expect(absenceReasonCodes, contains(r));
      }
      expect(f.weekdayCounts['mon'], 4);
    });

    test('neden listesinde sağlık ve aile yok', () {
      for (final code in absenceReasonCodes) {
        for (final l in supportedLocales) {
          final text = translate(SmsAiKeys.aiAbsenceReason(code), l.code);
          expect(forbiddenTermIn(text), isNull, reason: '$code/${l.code}');
        }
      }
      expect(absenceReasonCodes, isNot(contains('health')));
      expect(absenceReasonCodes, isNot(contains('family')));
    });

    test('devamsızlık yoksa neden önerilmez', () {
      final f = AbsenceFacts.fromLog(EventLog(const []), 's1',
          term: term, asOf: asOf);
      final r = absenceChecklistTemplate(f, locale: 'en');
      expect(r.data['possibleReasons'], isEmpty);
      expect(r.data['summary'], translate(SmsAiKeys.aiAbsenceNone, 'en'));
    });

    test('her görev üç dilde boş olmayan, anahtar sızdırmayan metin verir', () {
      final log = sampleLog();
      for (final l in supportedLocales) {
        final results = [
          examAnalysisTemplate(
              ExamFacts.fromLog(log, 's1', term: term, asOf: asOf),
              locale: l.code),
          absenceChecklistTemplate(
              AbsenceFacts.fromLog(log, 's1', term: term, asOf: asOf),
              locale: l.code),
          guardianDraftTemplate(
              GuardianFacts.fromLog(log, 's1', term: term, asOf: asOf),
              studentName: 'Ali Kaya',
              locale: l.code),
          lessonExplainTemplate(
              title: 'Kesirler', text: 'Pay ve payda.', locale: l.code),
          translateTemplate(text: 'Merhaba', targetLocale: l.code),
        ];
        for (final r in results) {
          expect(r.source, AiSource.template);
          final all = allStrings(r.data);
          expect(all.trim(), isNotEmpty, reason: '${r.task}/${l.code}');
          expect(all, isNot(contains('ai.')), reason: '${r.task}/${l.code}');
          expect(all, isNot(contains('{')), reason: '${r.task}/${l.code}');
          expect(forbiddenTermIn(all), isNull, reason: '${r.task}/${l.code}');
        }
      }
    });

    test('veli taslağı adı ve ışığı içerir; JSON gidiş-dönüş', () {
      final r = guardianDraftTemplate(
          GuardianFacts.fromLog(sampleLog(), 's1', term: term, asOf: asOf),
          studentName: 'Ali Kaya',
          locale: 'tr');
      final text = r.data['text']! as String;
      expect(text, contains('Ali Kaya'));
      expect(text, contains('6 gün'));
      final back = AiResult.fromJson(
          jsonDecode(jsonEncode(r.toJson())) as Map<String, Object?>);
      expect(back.task, AiTask.guardianDraft);
      expect(back.source.labelKey, I18nKeys.aiSourceTemplate);
    });

    test('Katman 1 çeviri yapmaz: "Çevrilmedi"', () {
      final r = translateTemplate(text: 'Merhaba', targetLocale: 'ar');
      expect(r.data['translated'], isFalse);
      expect(r.data['text'], 'Merhaba');
      expect(r.data['label'], translate(SmsAiKeys.aiNotTranslated, 'ar'));
    });
  });

  group('kimliksizleştirme', () {
    final p = Pseudonymizer.forRoster(members);

    test('ad, soyad, telefon, TC ve e-posta istemde kalmaz', () {
      const text = 'Ali Kaya bugün yoktu. Annesi Fatma Kaya aradı: '
          '+90 532 123 45 67, 05321234567. TC 12345678901, '
          'e-posta fatma.kaya@example.com. Ali ödevi Zeynep ile yaptı. '
          'Öğretmen ayşe demir.';
      final out = p.apply(text);
      for (final secret in [
        'Ali',
        'Kaya',
        'Fatma',
        'Zeynep',
        'Ayşe',
        'ayşe',
        '532',
        '12345678901',
        'example.com',
      ]) {
        expect(out, isNot(contains(secret)), reason: secret);
      }
      expect(out, contains('[STUDENT-1]'));
      expect(out, contains('[GUARDIAN-1]'));
      expect(out, contains('[TEACHER-1]'));
      expect(out, contains('[PHONE]'));
      expect(out, contains('[ID]'));
      expect(out, contains('[EMAIL]'));
    });

    test('kelime içindeki ad parçası değişmez', () {
      expect(p.apply('Alişan ve Kayalar'), 'Alişan ve Kayalar');
    });

    test('geri çevirme adları yerine koyar; uydurma kod reddedilir', () {
      expect(p.restore('[STUDENT-1] ile [GUARDIAN-1] görüşsün.'),
          'Ali Kaya ile Fatma Kaya görüşsün.');
      expect(p.restore('[STUDENT-9] gelmedi'), isNull);
    });

    test('model istemlerinde ad, id ve telefon yok', () {
      final log = sampleLog();
      final code = p.codeFor('Ali Kaya')!;
      final prompts = [
        examAnalysisPrompt(ExamFacts.fromLog(log, 's1', term: term, asOf: asOf),
            studentCode: code, locale: 'tr', pseudonymizer: p),
        absenceChecklistPrompt(
            AbsenceFacts.fromLog(log, 's1', term: term, asOf: asOf),
            studentCode: code,
            locale: 'ar'),
        guardianDraftPrompt(
            GuardianFacts.fromLog(log, 's1', term: term, asOf: asOf),
            studentCode: code,
            locale: 'en'),
        lessonExplainPrompt(
            title: 'Kesirler',
            text: 'Ali Kaya tahtada çözdü. Veli: 0532 123 45 67',
            locale: 'tr',
            pseudonymizer: p),
        translatePrompt(
            text: 'Fatma Hanım, Ali yarın gezide.',
            targetLocale: 'en',
            pseudonymizer: p),
      ];
      for (final pr in prompts) {
        final all = '${pr.system}\n${pr.user}';
        for (final secret in ['Ali', 'Kaya', 'Fatma', 's1', 'g1', '0532']) {
          expect(all, isNot(contains(secret)), reason: '${pr.task}: $secret');
        }
        expect(pr.schema['type'], 'object');
      }
    });
  });

  group('şema ve yasak içerik', () {
    final schema = aiSchemaFor(AiTask.absenceChecklist);

    test('geçerli ve geçersiz örnekler', () {
      expect(
          validateJson({
            'possibleReasons': ['transport'],
            'explanation': 'Pazartesi yoğun.',
          }, schema),
          isNull);
      expect(validateJson({'possibleReasons': <String>[]}, schema), isNotNull);
      expect(
          validateJson({
            'possibleReasons': ['health'],
            'explanation': 'x',
          }, schema),
          isNotNull,
          reason: 'liste dışı neden');
      expect(
          validateJson({
            'possibleReasons': ['transport'],
            'explanation': 'x',
            'extra': 1,
          }, schema),
          isNotNull);
      expect(
          validateJson({
            'possibleReasons': List.filled(5, 'other'),
            'explanation': 'x',
          }, schema),
          isNotNull);
      expect(
          validateJson({
            'possibleReasons': ['other'],
            'explanation': 'x' * 401,
          }, schema),
          isNotNull);
      expect(validateJson('[]', schema), isNotNull);
    });

    test('sağlık ve aile terimleri üç dilde yakalanır', () {
      expect(
          forbiddenTermIn('Hastalığı yüzünden gelmiyor olabilir.'), isNotNull);
      expect(forbiddenTermIn('Aile içi sorunlar olabilir.'), isNotNull);
      expect(forbiddenTermIn('ربما بسبب المرض'), isNotNull);
      expect(forbiddenTermIn('Possibly due to divorce at home.'), isNotNull);
      expect(forbiddenTermIn('Ulaşım sorunu olabilir.'), isNull);
      expect(forbiddenTermIn('Transport may be difficult.'), isNull);
    });

    test('öğretmenin kaynak metnindeki terim serbest', () {
      expect(
          forbiddenTermIn('A doctor visited the class.',
              allowedSource: 'Sınıfa doktor geldi. doctor'),
          isNull);
      expect(forbiddenTermIn('A doctor visited the class.'), isNotNull);
    });
  });

  group('model çıktısının kabulü', () {
    final p = Pseudonymizer.forRoster(members);
    final log = sampleLog();
    final facts = AbsenceFacts.fromLog(log, 's1', term: term, asOf: asOf);
    final template = absenceChecklistTemplate(facts, locale: 'tr');
    final prompt =
        absenceChecklistPrompt(facts, studentCode: '[STUDENT-1]', locale: 'tr');

    AiResult? accept(Object raw) => acceptModelOutput(
          template: template,
          prompt: prompt,
          rawOutput: raw is String ? raw : jsonEncode(raw),
          pseudonymizer: p,
        );

    test('geçerli çıktı: hubModel, adlar geri, sayılar şablondan', () {
      final r = accept({
        'possibleReasons': ['transport', 'seasonal_work'],
        'explanation': '[STUDENT-1] pazartesileri gelmiyor; ulaşım olabilir.',
      })!;
      expect(r.source, AiSource.hubModel);
      expect(r.data['explanation'], contains('Ali Kaya'));
      expect(r.data['absenceDays'], 6);
      expect(r.data['reasonTexts'], [
        translate('ai.absence.reason.transport', 'tr'),
        translate('ai.absence.reason.seasonal_work', 'tr')
      ]);
    });

    test('bozuk JSON, şema dışı, yasak terim, uydurma kod → null', () {
      expect(accept('not json'), isNull);
      expect(
          accept({
            'possibleReasons': ['health'],
            'explanation': 'x'
          }),
          isNull);
      expect(
          accept({
            'possibleReasons': ['other'],
            'explanation': 'Ailevi sorunlar olabilir.',
          }),
          isNull);
      expect(
          accept({
            'possibleReasons': ['other'],
            'explanation': '[STUDENT-4] gelmiyor.',
          }),
          isNull);
    });

    test('çeviri: "Çevrildi" etiketi', () {
      final tp = translatePrompt(
          text: 'Ali yarın gezide.', targetLocale: 'en', pseudonymizer: p);
      final r = acceptModelOutput(
        template:
            translateTemplate(text: 'Ali yarın gezide.', targetLocale: 'en'),
        prompt: tp,
        rawOutput: jsonEncode({'text': '[STUDENT-1] is on a trip tomorrow.'}),
        pseudonymizer: p,
      )!;
      expect(r.data['text'], 'Ali Kaya is on a trip tomorrow.');
      expect(r.data['translated'], isTrue);
      expect(r.data['label'], translate(SmsAiKeys.aiTranslated, 'en'));
    });
  });
}
