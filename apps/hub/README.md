# apps/hub — Lumen Hub (Dart shelf)

Okul bilgisayarında (Windows, macOS, Linux) çalışan yerel sunucu; tüm verinin ana kaynağı.
İnternet gerektirmez. Öğretmen telefonları, öğrenci/veli uygulamaları, web öğretmen masaüstü ve SMS
gateway telefonu hub'a okulun yerel ağı üzerinden bağlanır.

## Hızlı başlangıç
Repo kökünden (`flutter pub get` yapılmış olmalı):

1. **Kur:** `dart run apps/hub/bin/lumen_hub.dart setup`. Okul adı, admin kullanıcısı, admin şifresi ve PIN
   ile **anahtar deposu parolası** sorulur. Parolayı güvenli bir yere yazın: unutulursa veri açılamaz.
2. **Çalıştır:** `dart run apps/hub/bin/lumen_hub.dart serve --backup-dir <USB bellek>`. Parola sorulur;
   ekranda API adresi, CA parmak izi, yapay zekâ ve yedek durumu ile eşleşme QR'ı görünür.
3. **Öğretmen telefonu:** mobil uygulamada "Okul kurulumu (Hub)" → QR'ı okutun.
4. **SMS gateway telefonu:** hub penceresine `gateway` yazıp Enter'a basın; gateway uygulamasıyla
   çıkan QR'ı okutun (`apps/sms_gateway/README.md`).
5. **Web masaüstü:** tarayıcıda `https://<hub-ip>:8443/` (derleme ve CA güveni: `scripts/setup.md`, Web (A)).

Hub kurulduktan sonra internet bağlantısı gerekmez.

## Komutlar
```
lumen_hub [--data-dir <klasör>] <komut> [seçenekler]
```
Geliştirmede `lumen_hub` yerine `dart run apps/hub/bin/lumen_hub.dart` yazılır. Tek dosyalık program
için: `dart compile exe apps/hub/bin/lumen_hub.dart -o lumen_hub`.

| Komut | İş |
|---|---|
| `setup` | İlk kurulum: anahtarlar, yerel CA, admin hesabı. Seçenekler: `--school`, `--admin-user`, `--admin-name` (verilmezse sorulur). Şifre, PIN ve parola her zaman gizli sorulur |
| `serve` | Hub'ı başlatır. Parola her açılışta sorulur |
| `pairing` | Cihaz eşleşmesi için QR'ı ve içeriğini (JSON) yazdırır; hub'ın açık olması gerekmez |
| `backup --to <klasör>` | Hub **kapalıyken** tek seferlik şifreli yedek; önce parolayla açılabildiği denetlenir |
| `restore --from <klasör>` | Yedeği bu bilgisayara kurar (yedek hub). Veri klasörü boş olmalıdır |

`serve` seçenekleri:

| Seçenek | Varsayılan | İş |
|---|---|---|
| `--host` | `0.0.0.0` | Dinlenecek adres |
| `--https-port` | `8443` | API ve web masaüstü (HTTPS) |
| `--http-port` | `8080` | CA indirme sayfası (düz HTTP) |
| `--advertise <ip>` | otomatik | QR'da gösterilecek birincil LAN adresi (otomatik seçim sanal bir bağdaştırıcıyı seçerse). `pairing` de kabul eder |
| `--no-mdns` | açık | Yerel ağ duyurusunu kapatır |
| `--backup-dir <klasör>` | kapalı | Sürekli şifreli yedek (ADR-044) |
| `--ai-model <ad>` | kapalı | Katman 2a yerel model, ör. `gemma3:4b` (ADR-043) |
| `--ollama-url <url>` | `http://127.0.0.1:11434` | Yalnızca bu bilgisayarın adresi kabul edilir |

**Hub konsolu:** `serve` çalışırken pencereye `gateway` yazıp Enter'a basmak SMS gateway eşleşme QR'ını
ve elle giriş bilgilerini (adres, parmak izi, 8 haneli tek kullanımlık kod, 10 dk) gösterir. Yeni kod
istemek öncekini geçersiz kılar. Komutlar yalnızca okul bilgisayarının önündeki kişiden gelir.

Varsayılan veri klasörü:

| İşletim sistemi | Klasör |
|---|---|
| Windows | `%LOCALAPPDATA%\LumenHub` |
| macOS | `~/Library/Application Support/LumenHub` |
| Linux | `$XDG_DATA_HOME/lumen-hub` veya `~/.local/share/lumen-hub` |

**Anahtar deposu parolası unutulursa veri açılamaz.** Parola diskte tutulmaz (ADR-014).
`LUMEN_HUB_PASSPHRASE` ortam değişkeni yalnızca geliştirme içindir; kullanıldığında hub uyarı yazar.

## Ağ ve güvenlik duvarı
| Port | Ne için |
|---|---|
| TCP 8443 | HTTPS: API, web masaüstü, gateway kuyruğu |
| TCP 8080 | Düz HTTP: yalnızca CA indirme sayfası, `/ca.pem`, `/ca.crt`, `/health` |
| UDP 5353 | mDNS duyurusu (`_lumen._tcp`) |

- Güvenlik duvarında bu portlara yalnızca **özel ağ** için izin verin (Windows ilk açılışta sorar).
- Modemin DHCP ayarlarından hub bilgisayarına **sabit IP** ayırın. Adres değişirse telefonlar hub'ı
  mDNS ile yeniden bulur; sunucu sertifikası yeni adresi hub yeniden başlatılınca içerir.
- Konuk Wi-Fi'ları çoğunlukla cihazların birbirini görmesini engeller; hub ve telefonlar aynı iç ağda
  olmalıdır.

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
Bu klasör repoya girmez. `--backup-dir` ile alınan yedek bu dosyaların kopyasıdır (sunucu sertifikası
hariç) ve `backup.json` manifestini içerir.

## API (`/api/v1`, yalnızca HTTPS)
Hatalar her zaman `{"error": {"code", "message"}}` biçimindedir. Kök adres (`/`) web öğretmen masaüstünü sunar
(A, ADR-030); `api/` ve `health` dışındaki yollar oradadır.

### Genel, giriş ve eşitleme
| Uç nokta | Yetki | İş |
|---|---|---|
| `GET /health`, `GET /hub-info` | herkes | sürüm, okul, CA parmak izi, roster ve eşitleme (X25519) açık anahtarları; yedekten açılan hub'da `restoreEpoch` (ADR-044) |
| `POST /auth/login` | — | `username`, `password`, `pin` → belirteç (30 gün). Hatalı: 401; 5 hata sonrası: 423 |
| `POST /activate` | — | öğrenci/veli: `code`, `deviceId` → üye belirteci, imzalı roster kesiti, imzalı olay kesiti. Hatalı: 400; sınır aşımı: 429 (ADR-007) |
| `POST /me/sync` | üye oturumu | şifreli zarf (ADR-016). Yanıt: güncel imzalı roster kesiti ve olay kesiti; roster'dan çıkarılmışsa her istekte 403 `not_in_roster` |
| `POST /sync` | öğretmen | şifreli zarf (ADR-016). Bekleyen olayları gönderir, `sinceSeq` sonrasını alır; tüm sınıflar için imzalı roster; kurala uymayan olay tek başına reddedilir. İstek `devicePublicKey` (Ed25519) taşırsa yanıt hub imzalı cihaz sertifikası döner; QR ve `.lumen` göndermek için gerekir |
| `GET /me`, `POST /auth/logout` | oturum | |

### Admin (müdür)
| Uç nokta | Yetki | İş |
|---|---|---|
| `GET /admin/classes` | admin | sınıf listesi: `id`, `name`, `studentCount` (ADR-042) |
| `GET /admin/classes/{id}/risk` | admin | müdür risk görünümü: `term`, `asOf`, öğrenci başına `studentId`, `displayName`, `inputs` (üç parametrenin girdileri). Ham olay ve veli bilgisi dönmez (ADR-042) |
| `GET /admin/teachers` | admin | öğretmen hesapları (özetsiz) |
| `POST /admin/teachers` | admin | öğretmen hesabı; kullanıcı adı alınmışsa 409 `username_taken` |

### Sınıf, roster ve olaylar
| Uç nokta | Yetki | İş |
|---|---|---|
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

### Yapay zeka (ADR-043)
| Uç nokta | Yetki | İş |
|---|---|---|
| `GET /ai/status` | oturum | `{enabled, model, available}`: Katman 2a açık mı, model hazır mı (ADR-043) |
| `POST /classes/{id}/ai` | sınıfın öğretmeni | `{task, locale?, studentId?, title?, text?, targetLocale?}` → `{task, source, locale, data}`. Görevler: `examAnalysis`, `absenceChecklist`, `guardianDraft` (`studentId` gerekli), `lessonExplain`, `translate` (`text` ≤ 4000, `targetLocale`). `source`: `template` veya `hubModel`. Çıktı saklanmaz (ADR-043) |

### Kurtarma (yedek hub, ADR-044)
| Uç nokta | Yetki | İş |
|---|---|---|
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

**Yetki sınırları.** Admin ham öğrenci verisini, SMS'leri ve numaraları görmez (KVKK);
yalnızca `/admin/classes/{id}/risk` ile risk girdilerini görür (ADR-018, ADR-042).
Üye belirteci yalnızca `/me/*` uç noktalarını açar; hesap belirteci `/me/*`'yi açmaz.
Gateway belirteci yalnızca `/gateway/*` uç noktalarını açar; başka belirteç `/gateway/*`'yi açmaz.

Düz HTTP portu (8080) yalnızca `/`, `/ca.pem`, `/ca.crt` ve `/health` sunar.

## Yedek hub (§16, ADR-044)
Hub bozulursa başka bir bilgisayar aynı kimlikle hub olur ve veri kaybolmaz.

**Hub bozuldu, ne yapılır?**
```
# Yeni bilgisayarda, USB bellek takılıyken:
lumen_hub restore --from <USB bellek>          # eski hub'ın parolası sorulur
lumen_hub serve --backup-dir <yeni yedek yeri>
# Öğretmenler uygulamayı açıp eşitler; yedekten sonraki veri geri gelir.
# Herkes eşitledikten sonra admin kurtarma dönemini bitirir: POST /admin/recovery/end
```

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

## Yapay zekâ (ADR-005, ADR-043)
Katman 1 şablonları her zaman çalışır; internet ve model gerekmez. Katman 2a (yerel model) varsayılan
olarak **kapalıdır** ve yalnızca bayrakla açılır:

```
scripts/download-model.sh            # Ollama + gemma3:4b (isteğe bağlı; Windows: .ps1)
lumen_hub serve --ai-model gemma3:4b [--ollama-url http://127.0.0.1:11434]
```

- Model yalnızca bu bilgisayarda çalışır; `--ollama-url` loopback değilse hub açılmaz.
- Modele yalnızca kimliksizleştirilmiş olgular gider: adlar `[STUDENT-1]` gibi kodlara, telefon, TC ve
  e-posta `[PHONE]`, `[ID]`, `[EMAIL]` işaretlerine çevrilir; kişi id'si gitmez.
- Çıktı JSON şemasıyla istenir ve doğrulanır. Sağlık veya aile terimi geçen, uydurma kod içeren ya da
  geç gelen çıktı atılır, şablon döner.
- Sonuç hub'da saklanmaz ve günlüğe yazılmaz. Öğretmen onayı olmadan öğrenci veya veliye gitmez.

- Ollama yoksa betik hiçbir şey indirmez ve hata vermeden çıkar; hub açılışta "yerel model bulunamadı"
  yazar ve şablonlarla çalışır. Modelin Türkçe, Arapça ve İngilizce kalitesi gerçek donanımda denenir.
- Görev çıktıları ve metinler üç dildedir; sayılar dile göre biçimlenir (ADR-045).

## Güvenlik özeti
- **Sırlar:** anahtar deposu, durum ve olay günlükleri parolayla türetilen anahtarla şifrelidir; parola
  diskte yoktur (ADR-013, ADR-014). Yedek de yalnızca bu şifreli dosyalardan oluşur.
- **Bağlantı:** cihazlar hub'a yalnızca eşleşmede parmak iziyle doğrulanan okul CA'sı üzerinden HTTPS ile
  bağlanır; eşitleme ve gateway kuyruğu ayrıca şifreli zarf içindedir (ADR-009, ADR-016).
- **Roster:** her sürüm hub'ın Ed25519 anahtarıyla imzalıdır; cihazlar eski ya da imzasız roster'ı reddeder.
- **SMS:** öğretmen onayı olmadan hiçbir mesaj gönderilmez; veli rızası olmayan öğrenci kuyruğa girmez;
  metin yalnızca şablondan üretilir ve sağlık, aile ya da ayrıntılı sosyal bilgi içermez (ADR-040).
- **Yapay zekâ:** model yalnızca bu bilgisayarda çalışır, modele kimliksizleştirilmiş olgular gider,
  çıktı saklanmaz; hiçbir istemcide API anahtarı yoktur (ADR-043).
- **Admin:** ham öğrenci verisini, SMS'leri ve numaraları görmez; yalnızca risk girdilerini görür
  (ADR-018, ADR-042).
- Repoya veri klasörü, yedek, `.lumen` dosyası, model dosyası ya da parola girmez.

## Sorun giderme
| Belirti | Neden ve çözüm |
|---|---|
| `Hata: parola yanlış veya anahtar deposu bozulmuş` | Parola yanlış. Parola kurtarılamaz; yedek varsa da aynı parola gerekir |
| `hub kurulmamış: önce "lumen_hub setup" çalıştırın` | `--data-dir` yanlış klasörü gösteriyor ya da kurulum yapılmadı |
| `Hata: port 8443 kullanımda` | Başka bir hub ya da program portu tutuyor. Onu kapatın ya da `--https-port`/`--http-port` verin (HTTPS portu değişirse telefonlar yeniden eşleşmeli) |
| `Hata: port 80 açılamadı (Permission denied)` | 1024'ün altındaki portlar yönetici yetkisi ister; varsayılan 8443/8080'i kullanın |
| mDNS uyarısı (port açılamadı) | UDP 5353 açılamadı. Hub çalışır; telefonlar QR ile eşleşir. Güvenlik duvarına özel ağ izni verin |
| Telefon hub'ı bulamıyor | Aynı Wi-Fi'da mı? Konuk ağı mı? QR'daki adres doğru mu (değilse `--advertise <ip>`)? Emülatörde `adb reverse` kullanın (`scripts/setup.md`) |
| Tarayıcıda sertifika uyarısı | Okul CA'sı bu bilgisayara eklenmemiş (`http://<hub-ip>:8080/`, ADR-009) |
| `Yedek: kapalı` | `--backup-dir` verilmedi. Hub bozulursa veri yalnızca cihazlardan toplanabilir |
| `Uyarı: yedek alınamadı (...)` | USB çıkarılmış ya da dolu. Hub çalışmaya devam eder; bir sonraki değişiklikte yeniden dener |
| `yerel model ... bulunamadı` | Ollama çalışmıyor ya da model indirilmemiş. Şablonlar çalışır; `scripts/download-model.sh` |
| `--ollama-url bu bilgisayarı göstermeli` | Model başka bir makinede; buna izin verilmez (veri dışarı çıkmaz) |
| Geri yüklemede `hedef veri klasörü boş değil` | Kurulu bir hubın üzerine geri yükleme yapılmaz; boş bir `--data-dir` verin |

## Kod
```
bin/lumen_hub.dart           komut satırı: setup, serve, pairing, backup, restore; hub konsolu
lib/hub.dart                 setupHub, HubRuntime, startHub
lib/src/pki/                 DER kodlayıcı, X.509 üreticisi, yerel CA (ADR-009)
lib/src/crypto/              anahtar deposu, AES-GCM yardımcıları, şifre/PIN özetleri
lib/src/store/               şifreli olay günlüğü, hub durumu
lib/src/backup/              sürekli yedek, doğrulama, geri yükleme (ADR-044)
lib/src/auth/                giriş, kilit, oturumlar, aktivasyon
lib/src/ai/                  Katman 2a yerel model istemcisi (Ollama), yapay zekâ servisi
lib/src/hub_service.dart     sınıf ve roster işlemleri, olay ekleme, LAN eşitlemesi, kurtarma
lib/src/net/                 mDNS yanıtlayıcı (DNS kodlayıcı core'da)
lib/src/sms/sms_service.dart veli telefonları, SMS kuyruğu, gateway eşleşmesi ve kira (Adım 8)
lib/src/api/routes.dart      HTTP uç noktaları
lib/src/web/                 web masaüstünü sunma (A, ADR-030)
```
Şablonlar, kimliksizleştirme, risk ve SMS uzunluğu `packages/core`'dadır (`src/ai/`, `src/sms/`).

## Test
```bash
cd apps/hub
dart test                    # gerçek HTTPS hub'larıyla uçtan uca
dart test test/backup_test.dart
dart analyze --fatal-infos
```
`test/mdns_test.dart`'taki "gerçek UDP" testi, çok noktaya yayını engelleyen ağlarda (bazı macOS ve
VPN kurulumları) düşebilir; bu ortamdandır.
