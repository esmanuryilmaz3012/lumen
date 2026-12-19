import 'package:meta/meta.dart';

import '../i18n/keys.dart';
import '../i18n/locales.dart';
import '../risk/risk_models.dart';

/// Risk SMS'inin girdileri.
///
/// Bilinçli olarak **yalnızca** öğrenci adı, devamsızlık günü ve genel ışık
/// vardır. Sağlık, aile durumu veya ayrıntılı sosyal bilgi için alan yoktur;
/// böylece bu bilgilerin SMS'e girmesi tür düzeyinde engellenir (§6, ADR-006).
@immutable
class RiskSmsInput {
  const RiskSmsInput({
    required this.studentName,
    required this.absenceDays,
    required this.overall,
    required this.localeCode,
  });

  final String studentName;
  final int absenceDays;
  final Light overall;

  /// Velinin roster'daki dili (§8).
  final String localeCode;
}

/// Katman 1 risk SMS'i. Risk hem renk adıyla hem kelimeyle yazılır:
/// "Risk durumu: KIRMIZI (yüksek risk)".
String buildRiskSms(RiskSmsInput input) => translate(
      I18nKeys.smsTemplateRisk,
      input.localeCode,
      params: {
        'name': input.studentName,
        'days': input.absenceDays,
        'light': lightWord(input.overall, input.localeCode),
        'level': levelWord(input.overall, input.localeCode),
      },
    );
