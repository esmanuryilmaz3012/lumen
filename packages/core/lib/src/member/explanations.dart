/// Katman 1 açıklama şablonları (§4, ADR-019): devamsızlık analizi ve sınav
/// özeti. Model değil kuraldır; aynı girdi her cihazda aynı metni verir.
/// Ekranda kaynak etiketi "Şablon" ile gösterilir.
///
/// Metinler yalnızca sayıları anlatır: sağlık, aile durumu ya da kesin neden
/// çıkarımı yapmaz (§4, §10). Dil "öneri" dilidir.
library;

import '../attendance/attendance.dart';
import '../i18n/keys.dart';
import '../i18n/locales.dart';

/// Bir açıklamanın ya da YZ çıktısının kaynağı (§4). Ekranda her zaman
/// gösterilir. Model kaynakları (hub, cihaz, bulut) öğrenciye ve veliye
/// yalnızca öğretmen onayından sonra gider (Ş-2 ile, ADR-019).
enum OutputSource {
  template(I18nKeys.sourceTemplate),
  hubModel(I18nKeys.sourceHubModel),
  deviceModel(I18nKeys.sourceDeviceModel),
  cloud(I18nKeys.sourceCloud);

  const OutputSource(this.labelKey);

  final String labelKey;
}

/// Sınavda "belirgin değişim" eşiği (puan); risk trend kuralıyla aynı (§7).
const examChangeThreshold = 10;

/// Devamsızlık analizi: dönem günü, kalan hak ve iki haftalık eğilim.
String absenceExplanation(AttendanceSummary s, String localeCode) {
  final parts = [
    translate(
      I18nKeys.explainAbsenceSummary,
      localeCode,
      params: {'days': s.absenceDays, 'left': s.remainingAllowance},
    ),
    if (s.last2Weeks > s.prev2Weeks)
      translate(I18nKeys.explainAbsenceRising, localeCode)
    else if (s.last2Weeks < s.prev2Weeks)
      translate(I18nKeys.explainAbsenceFalling, localeCode)
    else if (s.absenceDays > 0)
      translate(I18nKeys.explainAbsenceSteady, localeCode),
  ];
  return parts.join(' ');
}

/// Sınav özeti: dönem ortalaması ve son sınavın bir öncekine göre değişimi.
/// [termScores] dönem içi yüzdeler, kronolojik.
String examExplanation(List<double> termScores, String localeCode) {
  if (termScores.isEmpty) {
    return translate(I18nKeys.explainExamNone, localeCode);
  }
  final avg = termScores.reduce((a, b) => a + b) / termScores.length;
  final parts = [
    translate(
      I18nKeys.explainExamAverage,
      localeCode,
      params: {'count': termScores.length, 'avg': avg.round()},
    ),
  ];
  if (termScores.length >= 2) {
    final diff = (termScores.last - termScores[termScores.length - 2]).round();
    parts.add(
      diff < -examChangeThreshold
          ? translate(
              I18nKeys.explainExamDrop,
              localeCode,
              params: {'points': -diff},
            )
          : diff > examChangeThreshold
              ? translate(
                  I18nKeys.explainExamRise,
                  localeCode,
                  params: {'points': diff},
                )
              : translate(I18nKeys.explainExamStable, localeCode),
    );
  }
  return parts.join(' ');
}
