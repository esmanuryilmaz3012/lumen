/// Veli telefon numarası biçimi (ADR-040).
///
/// Numara yalnızca hub'da saklanır; öğretmen ve web ekranları maskeli hâlini
/// görür. Burada kişisel veri saklanmaz, yalnızca biçim kuralları vardır.
library;

final _separators = RegExp(r'[\s\-().]');
final _e164 = RegExp(r'^\+[1-9]\d{7,14}$');

/// Numarayı E.164 biçimine (`+905321234567`) çevirir; geçersizse `null`.
///
/// Türkiye için yerel yazımlar kabul edilir: `0532 123 45 67`,
/// `532 123 45 67`, `0090 532…`. Diğer ülkeler `+` ile ya da `00` ile yazılır.
String? normalizePhone(String input) {
  var s = input.trim().replaceAll(_separators, '');
  if (s.startsWith('00')) s = '+${s.substring(2)}';
  if (!s.startsWith('+')) {
    if (RegExp(r'^0\d{10}$').hasMatch(s)) {
      s = '+90${s.substring(1)}';
    } else if (RegExp(r'^5\d{9}$').hasMatch(s)) {
      s = '+90$s';
    } else {
      return null;
    }
  }
  if (!_e164.hasMatch(s)) return null;
  // Türkiye numaraları 10 hanedir (+90 dahil 13 karakter).
  if (s.startsWith('+90') && s.length != 13) return null;
  return s;
}

/// Ekranlarda gösterilecek maskeli numara: `+90 5** *** **67`.
///
/// Yalnızca ülke kodu, ilk hane (Türkiye) ve son iki hane görünür; böylece
/// öğretmen doğru veliyi seçtiğini anlar ama numara ekrandan okunamaz.
String maskPhone(String e164) {
  final digits = e164.startsWith('+') ? e164.substring(1) : e164;
  if (digits.length < 4) return '***';
  final last2 = digits.substring(digits.length - 2);
  if (digits.startsWith('90') && digits.length == 12) {
    return '+90 ${digits[2]}** *** **$last2';
  }
  final cc = digits.substring(0, 2);
  return '+$cc ${'*' * (digits.length - 4)}$last2';
}
