import 'package:meta/meta.dart';

import '../risk/risk_models.dart';
import 'keys.dart';

/// Desteklenen bir arayüz dili.
///
/// Genel dil butonu (ADR-012) bu listeyi gösterir. Her dil **kendi dilindeki
/// adıyla** listelenir; böylece yanlışlıkla bilmediği bir dile geçen kullanıcı
/// kendi dilini tanıyıp geri dönebilir.
@immutable
class AppLocale {
  const AppLocale({
    required this.code,
    required this.nativeName,
    required this.isRtl,
    required this.decimalSeparator,
  });

  /// BCP-47 dil kodu (Flutter `Locale(code)` ile eşlenir).
  final String code;

  /// Dilin kendi dilindeki adı: "Türkçe", "العربية", "English".
  final String nativeName;

  /// Sağdan sola yazım (Arapça).
  final bool isRtl;

  /// Skor gösterimindeki ondalık ayırıcı (ör. Türkçe "1,33").
  final String decimalSeparator;

  @override
  String toString() => code;
}

const turkish = AppLocale(
  code: 'tr',
  nativeName: 'Türkçe',
  isRtl: false,
  decimalSeparator: ',',
);
const arabic = AppLocale(
  code: 'ar',
  nativeName: 'العربية',
  isRtl: true,
  decimalSeparator: '.',
);
const english = AppLocale(
  code: 'en',
  nativeName: 'English',
  isRtl: false,
  decimalSeparator: '.',
);

/// Faz 1 dilleri (ADR-012). Sıra, dil butonundaki sıradır.
const List<AppLocale> supportedLocales = [turkish, arabic, english];

/// Varsayılan dil. Eksik çeviriler de bu dile düşer.
const AppLocale defaultLocale = turkish;

/// Koda göre dil; bilinmeyen kod varsayılan dile düşer.
AppLocale localeFor(String? code) {
  if (code == null) return defaultLocale;
  final base = code.split(RegExp('[-_]')).first.toLowerCase();
  for (final l in supportedLocales) {
    if (l.code == base) return l;
  }
  return defaultLocale;
}

/// Unicode "ilk güçlü yön yalıtımı" (FSI) ve kapanışı (PDI).
const String _fsi = '\u2068';
const String _pdi = '\u2069';

/// Anahtarı çevirir. Sıra: istenen dil → Türkçe → anahtarın kendisi.
/// Böylece ekran hiçbir zaman boş kalmaz (§4).
///
/// Sağdan sola dillerde parametreler yön yalıtımına alınır: Arapça metnin
/// içindeki "3-A" gibi Latin bir sınıf adı, çevresindeki yazının yönüne
/// kapılıp "A-3" diye görünmez.
String translate(
  String key,
  String localeCode, {
  Map<String, Object> params = const {},
}) {
  final locale = localeFor(localeCode);
  var text = translations[locale.code]?[key] ??
      translations[defaultLocale.code]?[key] ??
      key;
  params.forEach((name, value) {
    final v = value.toString();
    text = text.replaceAll('{$name}', locale.isRtl ? '$_fsi$v$_pdi' : v);
  });
  return text;
}

/// Skoru iki ondalıkla, dilin ayırıcısıyla yazar: tr "1,33", en "1.33".
String formatScore(int numerator, int denominator, String localeCode) {
  final text = (numerator / denominator).toStringAsFixed(2);
  return text.replaceAll('.', localeFor(localeCode).decimalSeparator);
}

/// Işığın kelime karşılığı: "KIRMIZI", "RED", "أحمر".
String lightWord(Light light, String localeCode) => translate(
    switch (light) {
      Light.green => I18nKeys.riskLightGreen,
      Light.yellow => I18nKeys.riskLightYellow,
      Light.red => I18nKeys.riskLightRed,
    },
    localeCode);

/// Işığın düzey açıklaması: "yüksek risk", "high risk".
String levelWord(Light light, String localeCode) => translate(
    switch (light) {
      Light.green => I18nKeys.riskLevelGreen,
      Light.yellow => I18nKeys.riskLevelYellow,
      Light.red => I18nKeys.riskLevelRed,
    },
    localeCode);
