/// SMS kuyruğu, gateway ve yapay zeka metinleri (Adım 8–9).
///
/// Sahibi: Ş bilgisayarı (bkz. CODEOWNERS). Bu alandaki yeni metinler
/// yalnızca bu dosyaya, üç dilde birden eklenir; `i18n_test.dart` denetler.
/// Adım 1–5'ten kalan `sms.` ve `ai.` anahtarları `keys.dart`'ta kalır; aynı
/// anahtar burada yeniden tanımlanırsa derleme hata verir.
library;

abstract final class SmsAiKeys {}

const Map<String, String> smsAiTr = {};

const Map<String, String> smsAiAr = {};

const Map<String, String> smsAiEn = {};
