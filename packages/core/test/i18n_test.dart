import 'package:lumen_core/lumen_core.dart';
import 'package:test/test.dart';

void main() {
  test('dil butonu: üç dil, kendi adlarıyla, Türkçe varsayılan', () {
    expect([for (final l in supportedLocales) l.code], ['tr', 'ar', 'en']);
    expect([
      for (final l in supportedLocales) l.nativeName
    ], [
      'Türkçe',
      'العربية',
      'English',
    ]);
    expect(defaultLocale.code, 'tr');
  });

  test('yalnızca Arapça sağdan sola', () {
    expect(localeFor('ar').isRtl, isTrue);
    expect(localeFor('tr').isRtl, isFalse);
    expect(localeFor('en').isRtl, isFalse);
  });

  test('her dilin çeviri tablosu var ve fazladan dil yok', () {
    expect(translations.keys.toSet(), {
      for (final l in supportedLocales) l.code,
    });
  });

  test('metin dosyaları birleşik tabloya eksiksiz girer', () {
    // CODEOWNERS: E keys.dart'a, A keys_web.dart'a, Ş
    // keys_sms_ai.dart'a yazar. Aynı anahtar iki dosyada olursa sabit
    // harita zaten derlenmez; burada her dosyanın tabloya girdiği denetlenir.
    for (final (lang, parts) in [
      ('tr', [webTr, smsAiTr]),
      ('ar', [webAr, smsAiAr]),
      ('en', [webEn, smsAiEn]),
    ]) {
      for (final part in parts) {
        for (final e in part.entries) {
          expect(translations[lang]![e.key], e.value, reason: '$lang/${e.key}');
        }
      }
    }
  });

  test('her anahtar üç dilde de var ve boş değil', () {
    final reference = translations['tr']!.keys.toSet();
    for (final l in supportedLocales) {
      final table = translations[l.code]!;
      expect(
        table.keys.toSet(),
        reference,
        reason: '${l.code} anahtar kümesi Türkçe ile aynı olmalı',
      );
      for (final entry in table.entries) {
        expect(entry.value.trim(), isNotEmpty,
            reason: '${l.code}/${entry.key}');
      }
    }
  });

  test('parametre yer tutucuları her dilde aynı', () {
    final placeholder = RegExp(r'\{(\w+)\}');
    Set<String> params(String s) => {
          for (final m in placeholder.allMatches(s)) m.group(1)!,
        };
    for (final key in translations['tr']!.keys) {
      final expected = params(translations['tr']![key]!);
      for (final l in supportedLocales) {
        expect(
          params(translations[l.code]![key]!),
          expected,
          reason: '${l.code}/$key',
        );
      }
    }
  });

  test('bilinmeyen dil ve bölge kodu', () {
    expect(localeFor('ar-SA').code, 'ar');
    expect(localeFor('en_US').code, 'en');
    expect(localeFor('ku').code, 'tr'); // Kürtçe kaldırıldı → varsayılan
    expect(localeFor(null).code, 'tr');
  });

  test('eksik çeviri Türkçeye, o da yoksa anahtara düşer', () {
    expect(translate(I18nKeys.sync, 'xx'), 'Eşitle');
    expect(translate('yok.boyle.bir.anahtar', 'en'), 'yok.boyle.bir.anahtar');
  });

  test('parametreli çeviri', () {
    expect(
      translate(
        I18nKeys.syncLast,
        'tr',
        params: {'date': '19.12.2026', 'path': 'QR'},
      ),
      'Son eşitleme: 19.12.2026 (QR)',
    );
  });

  test('sağdan sola dilde parametre yön yalıtımına alınır', () {
    final ar = translate(I18nKeys.roleClass, 'ar', params: {'name': '3-A'});
    expect(ar, contains('\u20683-A\u2069'));
    // Soldan sağa dillerde metin olduğu gibi kalır.
    final tr = translate(I18nKeys.roleClass, 'tr', params: {'name': '3-A'});
    expect(tr, 'Sınıf: 3-A');
  });

  test('skor biçimi dile göre', () {
    expect(formatScore(4, 3, 'tr'), '1,33');
    expect(formatScore(4, 3, 'en'), '1.33');
    expect(formatScore(1, 2, 'ar'), '0.50');
  });
}
