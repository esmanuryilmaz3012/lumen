import 'package:meta/meta.dart';

import '../i18n/keys.dart';
import '../i18n/keys_sms_ai.dart';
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

/// Sağdan sola işareti (U+200F). Çok eski bir Unicode karakteridir; tuşlu
/// telefonlar da tanır (ADR-045).
const smsRlm = '\u200F';

/// Katman 1 risk SMS'i. Risk hem renk adıyla hem kelimeyle yazılır:
/// "Risk durumu: KIRMIZI (yüksek risk)".
///
/// Uygulama ekranlarındaki `translate()` Arapçada parametreleri FSI/PDI ile
/// yalıtır; bu karakterler eski telefonlarda kutu olarak görünebilir ve
/// mesajı uzatır. SMS'te bunun yerine her parametreden sonra tek bir RLM
/// konur. Devamsızlık, dile göre sayı biçimiyle yazılır ("1 day", "2 يومان").
String buildRiskSms(RiskSmsInput input) {
  final locale = localeFor(input.localeCode);
  final absence = _smsFill(
    _text(countKey(SmsAiKeys.countDays, input.absenceDays, locale.code),
        locale.code),
    {'n': '${input.absenceDays}'},
    rtl: false,
  );
  return _smsFill(
    _text(SmsAiKeys.riskMessage, locale.code),
    {
      'name': input.studentName,
      'absence': absence,
      'light': lightWord(input.overall, locale.code),
      'level': levelWord(input.overall, locale.code),
    },
    rtl: locale.isRtl,
  );
}

String _text(String key, String code) =>
    translations[code]?[key] ?? translations[defaultLocale.code]?[key] ?? key;

String _smsFill(String text, Map<String, String> params, {required bool rtl}) {
  var out = text;
  params.forEach((name, value) {
    out = out.replaceAll('{$name}', rtl ? '$value$smsRlm' : value);
  });
  return out;
}
