# apps/hub — Lumen Hub (Dart shelf)

Okul bilgisayarında (Windows, macOS, Linux) çalışan yerel sunucu; tüm verinin ana kaynağı.
İnternet gerektirmez.

## Komutlar
```bash
dart run bin/lumen_hub.dart setup     # ilk kurulum: okul adı, admin hesabı, anahtar deposu parolası
dart run bin/lumen_hub.dart serve     # parola sorar; HTTPS 8443, CA indirme sayfası HTTP 8080
                                      # çalışırken "gateway" yazın: SMS gateway eşleşme QR'ı (ADR-041)
dart run bin/lumen_hub.dart pairing   # cihaz eşleşmesi için QR içeriği (JSON)
dart run bin/lumen_hub.dart serve --backup-dir <klasör>   # sürekli şifreli yedek (ADR-044)
dart run bin/lumen_hub.dart backup --to <klasör>          # hub kapalıyken tek seferlik yedek
dart run bin/lumen_hub.dart restore --from <klasör>       # yedek hub: başka bilgisayara kur
dart test
```
Ortak seçenek: `--data-dir <klasör>`. Varsayılan veri klasörü:

| İşletim sistemi | Klasör |
|---|---|
| Windows | `%LOCALAPPDATA%\LumenHub` |
| macOS | `~/Library/Application Support/LumenHub` |
| Linux | `$XDG_DATA_HOME/lumen-hub` veya `~/.local/share/lumen-hub` |

`serve` ve `pairing` için `--advertise <ip>`: QR'da gösterilecek birincil LAN adresi (otomatik seçim
sanal bir bağdaştırıcıyı seçerse).

**Anahtar deposu parolası unutulursa veri açılamaz.** Parola diskte tutulmaz (ADR-014).
`LUMEN_HUB_PASSPHRASE` ortam değişkeni yalnızca geliştirme içindir.

## Veri klasörü
```
keystore.json       şifreli sırlar: roster imza tohumu, CA ve TLS anahtarları, veri anahtarı
hub.json            açık bilgiler: hub id, okul adı, CA parmak izi, roster ve eşitleme açık anahtarları
state.enc           şifreli: hesaplar, oturumlar, sınıflar, imzalı roster'lar, davet kodları,
                    veli telefonları, SMS kuyruğu, gateway'ler (ADR-040)
pki/ca.pem          CA sertifikası (açık; cihazlara dağıtılır)
pki/server.pem      sunucu sertifikası (397 gün; gerektiğinde açılışta yenilenir)
events/<sınıf>.log  şifreli, salt-eklemeli, hash zincirli olay günlüğü (ADR-013)
```
Bu klasör repoya girmez.

## API (`/api/v1`, yalnızca HTTPS)
| Uç nokta | Yetki | İş |
|---|---|---|
| `GET /health`, `GET /hub-info` | herkes | sürüm, okul, CA parmak izi, roster ve eşitleme (X25519) açık anahtarları |
| `POST /auth/login` | — | `username`, `password`, `pin` → belirteç (30 gün). Hatalı: 401; 5 hata sonrası: 423 |
| `POST /activate` | — | öğrenci/veli: `code`, `deviceId` → üye belirteci, imzalı roster kesiti, imzalı olay kesiti. Hatalı: 400; sınır aşımı: 429 (ADR-007) |
| `POST /me/sync` | üye oturumu | şifreli zarf (ADR-016). Yanıt: güncel imzalı roster kesiti ve olay kesiti; roster'dan çıkarılmışsa her istekte 403 `not_in_roster` |
| `POST /sync` | öğretmen | şifreli zarf (ADR-016). Bekleyen olayları gönderir, `sinceSeq` sonrasını alır; tüm sınıflar için imzalı roster; kurala uymayan olay tek başına reddedilir. İstek `devicePublicKey` (Ed25519) taşırsa yanıt hub imzalı cihaz sertifikası döner; QR ve `.lumen` göndermek için gerekir |
| `GET /me`, `POST /auth/logout` | oturum | |
| `GET /admin/classes` | admin | sınıf listesi: `id`, `name`, `studentCount` (ADR-042) |
| `GET /admin/classes/{id}/risk` | admin | müdür risk görünümü: `term`, `asOf`, öğrenci başına `studentId`, `displayName`, `inputs` (üç parametrenin girdileri). Ham olay ve veli bilgisi dönmez (ADR-042) |
| `GET /admin/teachers` | admin | öğretmen hesapları (özetsiz) |
| `POST /admin/teachers` | admin | öğretmen hesabı; kullanıcı adı alınmışsa 409 `username_taken` |
| `GET /classes` | oturum | admin hepsini, öğretmen kendi sınıflarını görür |
| `POST /classes` | admin | `name`, `teacherIds` (yalnızca öğretmen hesapları) |
| `POST /classes/{id}/teachers` | admin | `teacherId`; öğretmeni sınıfa ekler, yeni roster sürümü (ADR-017) |
| `GET /classes/{id}/roster` | sınıfın öğretmeni | Ed25519 imzalı roster |
| `POST /classes/{id}/members` | sınıfın öğretmeni | öğrenci/veli ekler; yeni roster sürümü; 6 haneli davet kodu |
| `DELETE /classes/{id}/members/{kişi}` | sınıfın öğretmeni | çıkarır; yeni roster sürümü |
| `PATCH /classes/{id}/members/{kişi}` | sınıfın öğretmeni | yalnızca veli: `language` (tr/ar/en) ve/veya `contactMode` (`app`/`sms`). Değişiklik varsa yeni roster sürümü; yanıt `member`, `roster`. SMS'e geçişte açık davet geçersiz olur (ADR-042) |
| `POST /classes/{id}/members/{kişi}/invite` | sınıfın öğretmeni | yeni davet kodu (`inviteCode`, `inviteExpiresAt`); eski açık kod geçersiz olur. SMS velisi ve öğretmen için 400 (ADR-042) |
| `POST /classes/{id}/events` | sınıfın öğretmeni | `{"events": [...]}`; aynı id farklı içerik: 409 |
| `GET /classes/{id}/events?since=<seq>` | sınıfın öğretmeni | geliş sırasıyla en fazla 1000 olay, `lastSeq`, `hasMore` |
| `GET /ai/status` | oturum | `{enabled, model, available}`: Katman 2a açık mı, model hazır mı (ADR-043) |
| `POST /classes/{id}/ai` | sınıfın öğretmeni | `{task, locale?, studentId?, title?, text?, targetLocale?}` → `{task, source, locale, data}`. Görevler: `examAnalysis`, `absenceChecklist`, `guardianDraft` (`studentId` gerekli), `lessonExplain`, `translate` (`text` ≤ 4000, `targetLocale`). `source`: `template` veya `hubModel`. Çıktı saklanmaz (ADR-043) |
| `POST /classes/{id}/recovery/roster` | sınıfın öğretmeni, yalnızca kurtarma döneminde | cihazın son imzalı roster'ı; hub'ın kendi anahtarıyla doğrulanır, sürüm büyükse benimsenir → `{rosterVersion, adopted}`. Başka anahtar: 400; kurtarma yoksa 409 `not_in_recovery` (ADR-044) |
| `POST /classes/{id}/recovery/events` | sınıfın öğretmeni, yalnızca kurtarma döneminde | `{"events": [...]}` (≤ 1000): cihazın tüm günlüğü; her olay ayrı değerlendirilir → `{added, duplicates, rejected, lastSeq}`. Hub kimliğiyle yalnızca `roster_change` ve `sms_approval` kabul edilir |
| `GET /admin/recovery`, `POST /admin/recovery/end` | admin | kurtarma dönemi durumu (`active`, `epoch`, `expiresAt`) ve bitirme |

### SMS (Adım 8, ADR-040, ADR-041)
| Uç nokta | Yetki | İş |
|---|---|---|
| `GET /classes/{id}/phones` | sınıfın öğretmeni | `{phones: {kişi: "+90 5** *** **67"}}`, yalnızca maskeli |
| `PUT /classes/{id}/members/{kişi}/phone` | sınıfın öğretmeni | `{phone}` (ör. `0532 123 45 67`) → `{phone: <maskeli>}`. Yalnızca veli; geçersizse 400 `invalid_phone` |
| `DELETE /classes/{id}/members/{kişi}/phone` | sınıfın öğretmeni | numarayı siler |
| `POST /classes/{id}/sms` | sınıfın öğretmeni | `{studentIds, term?: {start, end}}` → `{created: [mesaj], skipped: [{studentId, guardianId?, reason}]}`. Her öğrencinin SMS velisi için risk şablonundan taslak |
| `GET /classes/{id}/sms` | sınıfın öğretmeni | `{messages: [mesaj]}`, en yeni önce |
| `POST /classes/{id}/sms/{smsId}/approve` | sınıfın öğretmeni | onay → `pending`; rıza yoksa 409 `no_consent`; günlüğe `sms_approval` yazılır |
| `POST /classes/{id}/sms/{smsId}/cancel` | sınıfın öğretmeni | yalnızca `awaitingApproval` → `cancelled` |
| `POST /classes/{id}/sms/{smsId}/retry` | sınıfın öğretmeni | yalnızca `failed` → `pending` (onay geçerli kalır) |
| `GET /admin/gateways`, `DELETE /admin/gateways/{id}` | admin | eşleşmiş gateway'ler; silinince belirteci hemen geçersiz |
| `POST /gateway/pair` | — | `{code, deviceName}` (hub terminalindeki 8 haneli kod) → `{gatewayId, token, expiresAt}`. Hatalı: 400; sınır: 429 |
| `POST /gateway/queue` | gateway | şifreli zarf (ADR-016) → `{messages: [{id, phone, text}]}`; yalnızca onaylı, en fazla 10, 5 dk kiralı |
| `POST /gateway/sms/{smsId}/status` | gateway | `{status: "sent" \| "failed", reason?}`; kirası başka gateway'deyse 409 `not_leased` |

**Mesaj nesnesi:** `id, classId, studentId, guardianId, text, localeCode, status, createdBy,
createdAt, approvedBy?, approvedAt?, finishedAt?, failureReason?, phone (maskeli),
length {encoding, units, segments, needsWarning}`.

- `status`: `awaitingApproval | pending | sent | failed | cancelled`; ekranda
  `smsStatusKey(status)` ile çevrilir (`keys_sms_ai.dart`).
- `skipped[].reason`: `no_consent | no_phone | no_sms_guardian | already_queued`; ekranda `sms.skip.<kod>`.
- `failureReason`: iptal için `consent_withdrawn | not_in_roster | no_phone` (`sms.cancelled.<kod>`),
  gateway hatası için kod (ör. `no_service`, `generic_failure`); ekranda `smsFailureKey(kod)` ile
  çevrilir (`sms.failed.<kod>`, bilinmeyen kod için `sms.failed.other`; ADR-045).
- Metin yalnızca Katman 1 risk şablonundan üretilir; öğretmen metni değiştiremez (ADR-040).
- Risk SMS'i `sms.risk.message` şablonundan kurulur; gün sayısı dile göre biçimlenir ("1 day",
  "2 يومان"). Arapça SMS'te FSI/PDI yerine her parametreden sonra RLM (U+200F) konur; Arapça ve
  Türkçe risk SMS'i UCS-2'de 2 parçadır ve uzunluk uyarısı gösterilir (ADR-045).
- E (mobil) ve A (web) için: taslak → öğretmene metin ve uzunluk uyarısı gösterilir → onay.
  Onaysız hiçbir mesaj gateway'e gitmez.

Hatalar: `{"error": {"code", "message"}}`. Admin ham öğrenci verisini, SMS'leri ve numaraları görmez (KVKK);
yalnızca `/admin/classes/{id}/risk` ile risk girdilerini görür (ADR-018, ADR-042).
Üye belirteci yalnızca `/me/*` uç noktalarını açar; hesap belirteci `/me/*`'yi açmaz.
Gateway belirteci yalnızca `/gateway/*` uç noktalarını açar; başka belirteç `/gateway/*`'yi açmaz.

Düz HTTP portu (8080) yalnızca `/`, `/ca.pem`, `/ca.crt` ve `/health` sunar.

## Yedek hub (§16, ADR-044)
Hub bozulursa başka bir bilgisayar aynı kimlikle hub olur ve veri kaybolmaz.

1. **Yedek:** `serve --backup-dir <klasör>` (ör. USB bellek). Hub açılışta, her değişiklikten 30 sn
   sonra ve kapanırken `<klasör>/lumen-hub-backup/` altına yedek yazar; bir öncekini
   `lumen-hub-backup-prev/` olarak tutar. Yedekteki dosyalar zaten şifrelidir; hub parolası olmadan
   açılmaz. Sunucu sertifikası yedeklenmez, yeni bilgisayarda yeniden üretilir. Yedek yazılamazsa hub
   durmaz, uyarı yazar.
2. **Geri yükleme:** yeni bilgisayarda `restore --from <klasör>`, eski hub'ın parolasıyla. Hedef veri
   klasörü boş olmalıdır. Manifestteki SHA-256 özetleri doğrulanır; parola yanlışsa kopyalananlar
   silinir. Hub aynı hub id, CA ve anahtarlarla açılır: cihazlar yeniden eşleşmez, yalnızca yeni
   adresi mDNS ya da `pairing` QR'ı ile bulur.
3. **Kurtarma dönemi (30 gün ya da admin bitirene kadar):** `/hub-info` `restoreEpoch` döner.
   Öğretmen cihazları son imzalı roster'ı ve tüm günlüğü `recovery/*` uçlarına gönderir; yedekten
   sonraki olaylar böylece geri gelir.

**Eski hub bilgisayarını bir daha açmayın:** iki hub aynı kimlikle çalışmamalı. Yedekten sonra açılan
hesaplar, sınıflar, üye oturumları ve davet kodları kaybolur; sürekli yedek bu pencereyi ~30 sn'ye indirir.

## Yerel ağ duyurusu (mDNS)
`serve`, hub'ı UDP 5353'te `_lumen._tcp.local` olarak duyurur (PTR, SRV, TXT, A). TXT'de yalnızca
hub kimliği, CA parmak izinin ilk 16 hanesi ve okul adı vardır. Port açılamazsa uyarı yazılır ve hub
çalışmaya devam eder; cihazlar QR ile eşleşir. Kapatmak için `serve --no-mdns`. mDNS yalnızca adres
verir; cihazlar hub'ın kimliğini sabitlenmiş CA ile doğrular (ADR-016).

## Yapay zeka (ADR-005, ADR-043)
Katman 1 şablonları her zaman çalışır; internet ve model gerekmez. Katman 2a (yerel model) varsayılan
olarak **kapalıdır** ve yalnızca bayrakla açılır:

```
scripts/download-model.sh            # Ollama + gemma3:4b (isteğe bağlı)
lumen_hub serve --ai-model gemma3:4b [--ollama-url http://127.0.0.1:11434]
```

- Model yalnızca bu bilgisayarda çalışır; `--ollama-url` loopback değilse hub açılmaz.
- Modele yalnızca kimliksizleştirilmiş olgular gider: adlar `[STUDENT-1]` gibi kodlara, telefon, TC ve
  e-posta `[PHONE]`, `[ID]`, `[EMAIL]` işaretlerine çevrilir; kişi id'si gitmez.
- Çıktı JSON şemasıyla istenir ve doğrulanır. Sağlık veya aile terimi geçen, uydurma kod içeren ya da
  geç gelen çıktı atılır, şablon döner.
- Sonuç hub'da saklanmaz ve günlüğe yazılmaz. Öğretmen onayı olmadan öğrenci veya veliye gitmez.

## Kod
```
lib/hub.dart                 setupHub, HubRuntime, startHub
lib/src/pki/                 DER kodlayıcı, X.509 üreticisi, yerel CA (ADR-009)
lib/src/crypto/              anahtar deposu, AES-GCM yardımcıları, şifre/PIN özetleri
lib/src/store/               şifreli olay günlüğü, hub durumu
lib/src/backup/              sürekli yedek, doğrulama, geri yükleme (ADR-044)
lib/src/auth/                giriş, kilit, oturumlar
lib/src/ai/                  Katman 2a yerel model istemcisi (Ollama), yapay zeka servisi
lib/src/hub_service.dart     sınıf, roster işlemleri, olay ekleme ve LAN eşitlemesi
lib/src/net/                 mDNS yanıtlayıcı (DNS kodlayıcı core'da)
lib/src/sms/sms_service.dart veli telefonları, SMS kuyruğu, gateway eşleşmesi ve kira (Adım 8)
lib/src/api/routes.dart      HTTP uç noktaları
```

Sonraki adımlar: Android SMS gateway uygulaması (`apps/sms_gateway`), web uygulamasını sunma (Adım 7), Katman 2a hub modeli (Adım 9).
