/// SMS uzunluk metninin sayılı ifadeleri (#24, ADR-045, ADR-019).
library;

import 'package:lumen_core/lumen_core.dart';
import 'package:test/test.dart';

String counted(String base, int n, String lang) =>
    translate(countKey(base, n, lang), lang, params: {'n': n})
        .replaceAll(RegExp('[\u2068\u2069]'), '');

void main() {
  test('her sayılı ifade üç dilde beş biçimle yazılı', () {
    for (final base in [I18nKeys.smsCountParts, I18nKeys.smsCountChars]) {
      for (final lang in ['tr', 'ar', 'en']) {
        for (final c in countCategories) {
          expect(translations[lang]!['$base.$c'], isNotNull,
              reason: '$lang $base.$c');
        }
      }
    }
  });

  test('Arapça: 2 parça ikil, 3–10 çoğul, 11–99 ve 100+ doğru', () {
    expect(counted(I18nKeys.smsCountParts, 2, 'ar'), '2 جزأين');
    expect(counted(I18nKeys.smsCountParts, 3, 'ar'), '3 أجزاء');
    expect(counted(I18nKeys.smsCountChars, 67, 'ar'), '67 حرفًا');
    expect(counted(I18nKeys.smsCountChars, 101, 'ar'), '101 حرف');
    expect(counted(I18nKeys.smsCountChars, 7, 'ar'), '7 أحرف');
  });

  test('Türkçe ve İngilizce', () {
    expect(counted(I18nKeys.smsCountParts, 2, 'tr'), '2 parça');
    expect(counted(I18nKeys.smsCountChars, 1, 'en'), '1 character');
    expect(counted(I18nKeys.smsCountParts, 3, 'en'), '3 SMS parts');
    expect(
      translate(I18nKeys.smsLengthWarning, 'tr', params: {
        'segments': counted(I18nKeys.smsCountParts, 2, 'tr'),
        'units': counted(I18nKeys.smsCountChars, 85, 'tr'),
      }),
      'Mesaj 2 parça SMS olarak gidecek (85 karakter).',
    );
  });

  test('kullanılmayan eski risk şablonu silindi', () {
    for (final lang in ['tr', 'ar', 'en']) {
      expect(translations[lang]!['sms.template.risk'], isNull);
    }
  });
}
