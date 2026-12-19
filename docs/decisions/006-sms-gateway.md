# ADR-006: SMS: Android gateway ve iOS manuel yedeği

- **Durum:** Kabul edildi
- **Tarih:** 2026-12-19
- **İlgili spesifikasyon:** §6

## Karar
- Okulda SIM kartlı bir Android telefon gateway rolündedir; hub kuyruğunu LAN üzerinden alır ve
  `SmsManager` ile gönderir. Durum geri bildirimi: `pending`, `sent`, `failed`.
- iOS'ta otomatik SMS yoktur: öğretmen `sms:` bağlantısıyla mesajı hazırlar ve kendisi gönderir.
- **Öğretmen onayı olmadan hiçbir mesaj gönderilmez.**
- **Veli rızası kaydı olmayan öğrenci için kuyruğa girilemez** (`core` içinde `SmsPolicy` ile zorlanır).
- Şablon girdileri yalnızca öğrenci adı, devamsızlık günü ve genel risk ışığıdır. Sağlık, aile durumu
  veya sosyal bilgi alanı **tür düzeyinde yoktur**.
- Risk rengi hem renk adıyla hem kelimeyle yazılır (ör. "KIRMIZI (yüksek risk)").

## Uzunluk
GSM-7 dışı karakter (ı, ş, ğ, Arapça harfler vb.) içeren mesaj UCS-2 kodlanır: tek parça 70, çok
parçada 67 karakter. GSM-7 mesaj: 160 / 153. Çok parçalı mesajda uyarı gösterilir, mesaj engellenmez.
Spesifikasyondaki örnek mesaj ~120 karakterdir ve iki parça olur; bu kabul edilmiştir.
