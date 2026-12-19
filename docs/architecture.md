# Lumen Mimarisi

> Tek kaynak gerçek proje spesifikasyonudur. Bu belge onun teknik özetidir; sapmalar ADR'lerde kayıtlıdır.

## 1. Bileşenler

```mermaid
flowchart LR
  subgraph Okul[Okul — internet yok]
    HUB[Lumen Hub<br/>Dart shelf<br/>olay deposu, roster, CA]
    GW[SMS Gateway<br/>Android + SIM]
    T1[Öğretmen telefonu<br/>Flutter]
    W[Öğretmen masaüstü<br/>Flutter Web PWA]
    LLM[(Hub modeli<br/>Katman 2a, opsiyonel)]
  end
  S[Öğrenci cihazı]
  V[Veli cihazı]
  VS[Veli — yalnızca SMS]

  T1 <-- HTTPS/LAN --> HUB
  W <-- HTTPS/LAN --> HUB
  HUB -- SMS kuyruğu --> GW
  GW -- SMS --> VS
  HUB --- LLM
  S <-- LAN / QR / .lumen --> HUB
  V <-- LAN / QR / .lumen --> HUB
  T1 <-. QR / .lumen .-> S
```

| Bileşen | Görev | Veri |
|---|---|---|
| Hub | Verinin ana kaynağı, roster imzalayıcı, HTTPS sunucusu, web uygulamasını sunar | Tam olay günlüğü (şifreli) |
| Öğretmen cihazı | Yoklama, sınav, görüşme, SMS onayı; yedek hub olabilir | Tam olay günlüğü (şifreli) |
| Öğrenci / veli cihazı | Kendi durumunu görür | Hub imzalı **süzülmüş kesit** (ADR-010) |
| SMS gateway | Onaylı mesajları `SmsManager` ile gönderir | Yalnızca gönderim kuyruğu |

## 2. `packages/core` — ortak çekirdek

Saf Dart paketidir; Flutter'a bağımlı değildir, bu yüzden hub, mobil ve web aynı kodu çalıştırır
(ADR-001). Aynı olay seti her platformda aynı risk sonucunu üretir.

| Modül | Sorumluluk |
|---|---|
| `events/` | Olay modeli, HLC, salt-eklemeli günlük, birleştirme, KVKK kesiti |
| `attendance/`, `exams/`, `meetings/` | Olaylardan devamsızlık, sınav ortalaması, görüşme sayısı |
| `risk/` | Trafik ışığı motoru, `risk.json` yapılandırması, Öğrenci Risk Durumu |
| `roster/` | Roster modeli, Ed25519 imza ve doğrulama, giriş kontrolü |
| `sms/` | Şablonlar (tr/ar/en), GSM-7 / UCS-2 uzunluk hesabı, rıza kuralı |
| `i18n/` | Ortak anahtarlar, dil listesi (genel dil butonu), RTL bilgisi |

## 3. Olay günlüğü ve eşitleme

```mermaid
sequenceDiagram
  participant A as Cihaz A
  participant H as Hub
  participant B as Cihaz B
  A->>A: yoklama olayı (HLC_a)
  B->>B: aynı öğrenci/tarih yoklaması (HLC_b)
  A->>H: eşitle (LAN, QR veya .lumen)
  B->>H: eşitle
  H->>H: günlükleri birleştir (küme birleşimi — hiçbir olay silinmez)
  H->>H: yoklama görünümü: büyük HLC kazanır, eşitlikte cihaz id
  H-->>A: eksik olaylar
  H-->>B: eksik olaylar
```

- Olaylar yalnızca eklenir; silme de bir olaydır (`delete`, hedef olay id'si ile).
- Birleştirme küme birleşimidir: değişmeli, birleşmeli ve idempotenttir. Hangi sırayla
  eşitlenirse eşitlensin sonuç aynıdır.
- Yoklama çakışmasında son HLC kazanır; eşitlikte cihaz id'si karar verir. Not, görüşme ve SMS
  kayıtları birleşir.
- Üç eşitleme yolu (LAN, animasyonlu QR, `.lumen` dosyası) aynı `core` birleştirme kodunu kullanır (ADR-004).
- Olay kuralları (izinli tür, öğrenci roster'da, tarih, not aralığı) `core/sync/event_rules.dart`'ta
  tek yerdedir; hub ve cihaz aynı kuralı uygular. LAN eşitlemesinde kurala uymayan olay tek başına
  reddedilir ve cihazdan silinir (ADR-016).
- Cihaz hub'ı mDNS (`_lumen._tcp.local`) ile bulabilir; mDNS yalnızca adres verir, kimliği sabitlenmiş
  CA ve hub kimliği doğrular (ADR-016).

## 4. Güven modeli

| Varlık | Algoritma | Nerede |
|---|---|---|
| Roster imzası | Ed25519 | Hub özel anahtarı; cihazlar açık anahtarla doğrular |
| HTTPS | Yerel CA, ECDSA P-256 sertifikalar | Hub; CA ilk eşleşmede QR ile yüklenir (ADR-009) |
| Hub deposu | Şifreli, salt-eklemeli, hash zincirli dosyalar | Hub (ADR-013) |
| Hub anahtarları | Her açılışta parola → Argon2id → AES-256-GCM | Hub (ADR-014) |
| Cihaz–hub eşitleme zarfı | Tek kullanımlık X25519 → HKDF-SHA256 (istek/yanıt ayrı) → AES-256-GCM | `/sync`, `/me/sync`; QR ve dosya da aynı zarfı kullanır (ADR-016) |
| `.lumen` dosyası | Argon2id (64 MiB, 3 tur) → AES-GCM | Parola tabanlı, en az 10 karakter (ADR-016) |
| QR / `.lumen` göndereni | Ed25519 cihaz imzası + hub imzalı cihaz sertifikası | Yalnızca öğretmen telefonları (ADR-016) |
| Yerel veritabanı | SQLite3MultipleCiphers, anahtar Keystore/Keychain'de (mobil, ADR-015); IndexedDB + WebCrypto AES-GCM (web) | Her cihaz |
| Çevrimdışı PIN | Argon2id özeti, 5 hata → 5 dk kilit | Mobil (ADR-015) |
| Öğrenci/veli kesiti | Ed25519 imzalı `MemberSlice` | Hub imzalar, cihaz doğrular (ADR-010) |

Giriş kuralı: **roster'da olmayan kişi giriş yapamaz** (çevrimdışı dahil). `core` bunu tür düzeyinde
zorlar: giriş kontrolü yalnızca imzası doğrulanmış `VerifiedRoster` nesnesi kabul eder (ADR-007).

## 5. Risk trafik ışığı

Girdiler yalnızca üç parametredir: devamsızlık, sınav ortalaması, veli görüşme sayısı (ADR-008).
Her öğrenci için bir **Öğrenci Risk Durumu** üretilir: üç ayrı ışık, genel ışık, skor ve açıklama anahtarları.
Ekranda gerçek bir trafik ışığı olarak çizilir: yalnızca bulunulan rengin lambası yanar, altında renk
kelimesi ve değer yazar. Öğretmen, veli ve müdür aynı bileşeni (`packages/lumen_ui`) görür; dönem
tarihleri MEB takvimi varsayımıyla `termFor` ile seçilir (ADR-018).

## 6. Yapay zeka katmanları

Katman 1 (şablon) her zaman çalışır; Katman 2a (hub modeli) varsa çıktıyı zenginleştirir. Her çıktı
kaynak etiketi taşır ve öğretmen onayı olmadan öğrenciye ya da veliye gitmez (ADR-005).

## 7. Diller

Türkçe (varsayılan), Arapça (sağdan sola), İngilizce. Her ekranın üst çubuğunda genel dil butonu bulunur (ADR-012).
