# apps/hub — Lumen Hub (Dart shelf)

Okul bilgisayarında (Windows, macOS, Linux) çalışan yerel sunucu; tüm verinin ana kaynağı.
İnternet gerektirmez.

## Komutlar
```bash
dart run bin/lumen_hub.dart setup     # ilk kurulum: okul adı, admin hesabı, anahtar deposu parolası
dart run bin/lumen_hub.dart serve     # parola sorar; HTTPS 8443, CA indirme sayfası HTTP 8080
dart run bin/lumen_hub.dart pairing   # cihaz eşleşmesi için QR içeriği (JSON)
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
state.enc           şifreli: hesaplar, oturumlar, sınıflar, imzalı roster'lar, davet kodları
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
| `GET /admin/teachers` | admin | öğretmen hesapları (özetsiz) |
| `POST /admin/teachers` | admin | öğretmen hesabı; kullanıcı adı alınmışsa 409 `username_taken` |
| `GET /classes` | oturum | admin hepsini, öğretmen kendi sınıflarını görür |
| `POST /classes` | admin | `name`, `teacherIds` (yalnızca öğretmen hesapları) |
| `POST /classes/{id}/teachers` | admin | `teacherId`; öğretmeni sınıfa ekler, yeni roster sürümü (ADR-017) |
| `GET /classes/{id}/roster` | sınıfın öğretmeni | Ed25519 imzalı roster |
| `POST /classes/{id}/members` | sınıfın öğretmeni | öğrenci/veli ekler; yeni roster sürümü; 6 haneli davet kodu |
| `DELETE /classes/{id}/members/{kişi}` | sınıfın öğretmeni | çıkarır; yeni roster sürümü |
| `POST /classes/{id}/events` | sınıfın öğretmeni | `{"events": [...]}`; aynı id farklı içerik: 409 |
| `GET /classes/{id}/events?since=<seq>` | sınıfın öğretmeni | geliş sırasıyla en fazla 1000 olay, `lastSeq`, `hasMore` |
| `GET /ai/status` | oturum | `{enabled, model, available}`: Katman 2a açık mı, model hazır mı (ADR-043) |
| `POST /classes/{id}/ai` | sınıfın öğretmeni | `{task, locale?, studentId?, title?, text?, targetLocale?}` → `{task, source, locale, data}`. Görevler: `examAnalysis`, `absenceChecklist`, `guardianDraft` (`studentId` gerekli), `lessonExplain`, `translate` (`text` ≤ 4000, `targetLocale`). `source`: `template` veya `hubModel`. Çıktı saklanmaz (ADR-043) |

Hatalar: `{"error": {"code", "message"}}`. Admin öğrenci verisini görmez (KVKK).
Üye belirteci yalnızca `/me/*` uç noktalarını açar; hesap belirteci `/me/*`'yi açmaz.

Düz HTTP portu (8080) yalnızca `/`, `/ca.pem`, `/ca.crt` ve `/health` sunar.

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
lib/src/auth/                giriş, kilit, oturumlar
lib/src/ai/                  Katman 2a yerel model istemcisi (Ollama), yapay zeka servisi
lib/src/hub_service.dart     sınıf, roster işlemleri, olay ekleme ve LAN eşitlemesi
lib/src/net/                 mDNS yanıtlayıcı (DNS kodlayıcı core'da)
lib/src/api/routes.dart      HTTP uç noktaları
```

Sonraki adımlar: animasyonlu QR ve `.lumen` dosyası (Adım 5b), web uygulamasını sunma (Adım 7).
