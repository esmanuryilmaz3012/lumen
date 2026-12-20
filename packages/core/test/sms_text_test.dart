import 'package:lumen_core/lumen_core.dart';
import 'package:test/test.dart';

/// SMS ve YZ metinlerinin üç dilde sayı biçimi, Arapça yön işaretleri ve
/// 70 karakter uyarısı (§6, ADR-045).
void main() {
  const fsi = '\u2068';
  const pdi = '\u2069';
  const rlm = '\u200F';

  String risk(String name, int days, Light light, String locale) =>
      buildRiskSms(RiskSmsInput(
        studentName: name,
        absenceDays: days,
        overall: light,
        localeCode: locale,
      ));

  group('countKey', () {
    test('Arapça CLDR kuralları', () {
      final cases = {
        0: 'other',
        1: 'one',
        2: 'two',
        3: 'few',
        10: 'few',
        11: 'many',
        99: 'many',
        100: 'other',
        101: 'other',
        103: 'few',
        111: 'many',
      };
      cases.forEach((n, cat) {
        expect(countKey('sms.count.days', n, 'ar'), 'sms.count.days.$cat',
            reason: '$n');
      });
    });

    test('İngilizce tekil/çoğul, Türkçe her zaman tek biçim', () {
      expect(countKey('x', 1, 'en'), 'x.one');
      expect(countKey('x', 2, 'en'), 'x.other');
      expect(countKey('x', 0, 'en'), 'x.other');
      for (final n in [0, 1, 2, 11]) {
        expect(countKey('x', n, 'tr'), 'x.other');
      }
      expect(countKey('x', 2, 'ar-SA'), 'x.two');
    });

    test('her sayılı ifade beş biçimle üç dilde var', () {
      for (final base in [SmsAiKeys.countDays, SmsAiKeys.countExams]) {
        for (final lang in ['tr', 'ar', 'en']) {
          for (final cat in countCategories) {
            expect(translations[lang]!['$base.$cat'], contains('{n}'),
                reason: '$lang/$base.$cat');
          }
        }
      }
    });
  });

  group('risk SMS\'i', () {
    test('sayı biçimi dile uygun', () {
      expect(risk('Ali', 1, Light.green, 'en'), contains('1 day absent.'));
      expect(risk('Ali', 3, Light.green, 'en'), contains('3 days absent.'));
      expect(risk('Ali', 1, Light.green, 'tr'), contains('Devamsızlık 1 gün.'));
      expect(risk('علي', 2, Light.red, 'ar'), contains('2 يومان'));
      expect(risk('علي', 3, Light.red, 'ar'), contains('3 أيام'));
      expect(risk('علي', 11, Light.red, 'ar'), contains('11 يومًا'));
    });

    test('Arapça metin sabit: FSI/PDI yok, her parametreden sonra RLM', () {
      expect(
        risk('Ayşe Yılmaz', 12, Light.red, 'ar'),
        'معلومات الفصل الدراسي عن Ayşe Yılmaz$rlm: '
        'الغياب 12 يومًا$rlm. '
        'حالة الخطر: أحمر$rlm (خطر مرتفع$rlm). '
        'يرجى التواصل مع المدرسة.',
      );
    });

    test('Türkçe ve İngilizce metinde yön işareti yok', () {
      for (final l in ['tr', 'en']) {
        final t = risk('Ayşe Yılmaz', 12, Light.red, l);
        expect(t, isNot(contains(rlm)));
        expect(t, isNot(contains(fsi)));
      }
      expect(
        risk('Ahmet Yılmaz', 14, Light.red, 'tr'),
        'Ahmet Yılmaz için dönem bilgisi: Devamsızlık 14 gün. '
        'Risk durumu: KIRMIZI (yüksek risk). Lütfen okulla görüşün.',
      );
    });

    test('70 karakter: Arapça ve Türkçe UCS-2, uyarı gösterilir', () {
      for (final name in ['Ali', 'Ayşe Nur Yılmaz', 'محمد عبد الرحمن']) {
        for (final light in Light.values) {
          for (final days in [0, 1, 2, 5, 12, 30]) {
            for (final l in ['ar', 'tr']) {
              final t = risk(name, days, light, l);
              expect(t, isNot(contains(fsi)));
              expect(t, isNot(contains(pdi)));
              final m = measureSms(t);
              expect(m.encoding, SmsEncoding.ucs2, reason: t);
              expect(m.singleSegmentLimit, 70);
              expect(m.units, t.length, reason: 'RLM de bir birim sayılır');
              expect(m.units, greaterThan(70), reason: t);
              expect(m.needsWarning, isTrue, reason: t);
              expect(m.segments, 2, reason: t);
            }
          }
        }
      }
    });

    test('Arapça mesaj FSI/PDI ile olacağından 4 birim kısa', () {
      final sms = risk('Ali', 12, Light.red, 'ar');
      expect(rlm.allMatches(sms).length, 4);
    });

    test('İngilizce, ASCII adla tek parça GSM-7; Türkçe adla UCS-2', () {
      for (final light in Light.values) {
        final m = measureSms(risk('Ali Kaya', 12, light, 'en'));
        expect(m.encoding, SmsEncoding.gsm7);
        expect(m.segments, 1);
        expect(m.needsWarning, isFalse);
      }
      expect(measureSms(risk('Ayşe', 12, Light.red, 'en')).encoding,
          SmsEncoding.ucs2);
    });

    test('SMS\'te sağlık ve aile terimi yok', () {
      for (final l in ['tr', 'ar', 'en']) {
        for (final light in Light.values) {
          expect(forbiddenTermIn(risk('Ali', 12, light, l)), isNull);
        }
      }
    });
  });

  test('YZ metinlerinde sayı biçimi', () {
    expect(countText(SmsAiKeys.countExams, 1, 'en'), '1 exam');
    expect(countText(SmsAiKeys.countExams, 4, 'en'), '4 exams');
    expect(countText(SmsAiKeys.countDays, 3, 'ar'), contains('أيام'));
    for (final key in [
      SmsAiKeys.aiAbsenceSummary,
      SmsAiKeys.aiGuardianDraft,
      SmsAiKeys.aiExamAverage,
    ]) {
      expect(translations['en']![key], isNot(contains('{days}')));
      expect(translations['en']![key], isNot(contains('{count}')));
    }
  });

  test('gateway hata nedeni çevrilir', () {
    expect(smsFailureKey('no_service'), 'sms.failed.no_service');
    expect(smsFailureKey('error_7'), 'sms.failed.other');
    expect(smsFailureKey(null), 'sms.failed.other');
    for (final code in smsFailureCodes) {
      for (final l in ['tr', 'ar', 'en']) {
        expect(translations[l]!['sms.failed.$code'], isNotNull);
      }
    }
    expect(
      translate(smsFailureKey('error_7'), 'tr', params: {'reason': 'error_7'}),
      'Gönderilemedi (error_7).',
    );
  });
}
