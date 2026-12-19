# ADR-016: LAN eşitlemesi, şifreli zarf ve mDNS ile hub bulma

- **Durum:** Kabul edildi (Adım 5a: LAN ve mDNS; Adım 5b: QR ve `.lumen`)
- **Tarih:** 2026-12-19
- **İlgili spesifikasyon:** §2.2, §2.3, §2.4, §16

## Bağlam
Cihazlar internet olmadan eşitlenir (§2.2). §2.4 cihaz–hub yüklerinin X25519 + AES-GCM ile
şifrelenmesini ister. HTTPS zaten var (ADR-009), ama yükü ayrıca şifrelemenin iki faydası var:
- Aynı zarf QR ve dosya yollarında da kullanılır (Adım 5b).
- TLS yanlış yapılandırılsa bile öğrenci verisi açıkta kalmaz.

Telefon hub'ın adresini eşleşmede öğrenir. Okul modemi bu adresi (DHCP) değiştirebilir; o zaman telefonun
hub'ı yeniden bulması gerekir.

## Karar

### Şifreli zarf (`packages/core/lib/src/sync/sealed.dart`)
- **Hub eşitleme anahtarı:** uzun ömürlü bir X25519 anahtarıdır.
  - Tohumu hub'ın anahtar deposundadır (`HubSecrets.syncKey`).
  - Açık anahtarı `/hub-info`'da yayınlanır ve eşleşmede telefona sabitlenir. Hub'ın kimliği CA
    parmak izinden gelir, bu yüzden açık anahtar da güvenilirdir.
- **Her istek için tek kullanımlık gönderen anahtarı** üretilir:
  - Ortak sır = X25519(tek kullanımlık özel anahtar, hub açık anahtarı).
  - Ortak sırdan HKDF-SHA256 ile **iki ayrı anahtar** türetilir: istek ve yanıt. Tuz = gönderen
    açık anahtarı ‖ alıcı açık anahtarı; bilgi alanı = `lumen-sync-v1|req` veya `lumen-sync-v1|res`.
  - Yanıt yalnızca o isteği yapan cihaz tarafından açılabilir; istek zarfı yanıt yerine kullanılamaz.
- **Şifre:** AES-256-GCM. Başlık (`v`, `kdf`, `dir`, `epk`, `rcpt`) kanonik JSON olarak AAD'ye
  bağlanır; başlıkla oynanırsa zarf açılmaz.
- **Eski anahtar depoları:** Adım 4'te kurulmuş bir hub'ın deposunda eşitleme anahtarı yoktur. İlk
  açılışta anahtar üretilir, depo aynı parola ve Argon2id parametreleriyle yeniden yazılır ve `hub.json`
  güncellenir.
- **Eski eşleşmeler:** Adım 4'te eşleşmiş telefonlar açık anahtarı ilk eşitlemede, sabitlenmiş TLS
  üzerinden `/hub-info`'dan alır ve hub kimliğini denetler.

### LAN eşitlemesi
- **Öğretmen: `POST /api/v1/sync`.** Gövde ve yanıt şifreli zarftadır. Tek istek hem gönderir hem alır:
  - **İstek:** sınıf başına bekleyen olaylar ve hub'dan alınan son sıra numarası (`sinceSeq`).
  - **Yanıt:** öğretmenin **şu anki** her sınıfı için şunlar:
    - imzalı roster;
    - `sinceSeq`'ten sonraki olaylar (sınıf başına en fazla 1000, devamı `hasMore` ile);
    - kabul edilen olay id'leri ve reddedilenler.
  - Öğretmeni olunmayan sınıflar `dropped` listesinde döner; telefon bu sınıfların verisini siler
    (ADR-010).
- **Olay kuralları tek yerdedir** (`core/sync/event_rules.dart`):
  - Kurallar: izinli tür, öğrenci roster'da, tarih biçimi, not aralığı, silme hedefi.
  - Hub, telefon (kayıt yazarken) ve Adım 5b'deki içe aktarma bu kuralları kullanır.
- **Olay başına ret:**
  - Eski `/classes/{id}/events` ucu hep-ya-hiç çalışır. `/sync` ise kurala uymayan olayı tek başına
    reddeder.
  - **Varsayım (en güvenli seçenek):** çevrimdışıyken sınıftan çıkarılan öğrenci için girilmiş yoklama,
    o telefonun bütün eşitlemelerini kilitlememelidir.
  - Reddedilen olay hub'a hiç yazılmaz, telefonda da silinir. Kullanıcıya "N kayıt kabul edilmedi"
    gösterilir.
- **Çakışan id:** aynı id ile farklı içerik reddedilir ve hub'daki ilk kayıt korunur.
- **Hub geriye düşerse:** hub yedekten geri dönmüş olabilir; o durumda telefonun `sinceSeq` değeri
  hub'ınkinden büyük olur. Hub o zaman baştan gönderir. Birleştirme küme birleşimi olduğu için yinelenen
  olay oluşmaz.
- **Öğrenci ve veli: `POST /api/v1/me/sync`** (önceden `GET`). İstek boş bir şifreli zarftır;
  yalnızca yanıt anahtarını kurar. Yanıt (roster kesiti, olay kesiti) zarf içinde gelir.

### mDNS (`_lumen._tcp.local`)
- **Hub tarafı:**
  - Saf Dart, en küçük bir yanıtlayıcı. PTR, SRV, TXT ve A kayıtlarını duyurur; açılışta iki kez
    duyurur, kapanışta TTL 0 ile veda eder.
  - TXT kaydı: `v`, `id` (hub kimliği), `fp` (CA parmak izinin ilk 16 hanesi), `school`. Kişisel veri
    içermez.
  - Hub'ın `.local` adı hub kimliğinden türer (`hub-….local`); okulda birden çok hub olabilir.
  - Geri döngü adresi duyurulmaz.
  - UDP 5353 açılamazsa uyarı verilir ve hub mDNS olmadan çalışır. Kapatmak için `--no-mdns`.
  - Windows 11'de, işletim sisteminin kendi mDNS hizmeti açıkken de port paylaşımlı açıldı
    (SO_REUSEADDR) ve yanıt verdi; elle doğrulandı.
- **Telefon tarafı:**
  - Sorguyu mDNS grubuna, 5353 dışı bir porttan gönderir ("eski tip tek noktaya sorgu", RFC 6762 §6.7).
  - Yanıtlayıcı bu sorguya doğrudan telefona yanıt verir. Böylece Android'de çok noktaya yayın kilidi
    ve yerel eklenti gerekmez.
  - DNS kodlayıcı `core`'dadır ve `dart:io` kullanmaz.
- **Güven modeli: mDNS yalnızca adres verir, kimlik vermez.** Ağdaki herkes aynı adla yanıt verebilir.
  - **Adres değişince:** telefon bulduğu adrese yalnızca sabitlenmiş CA ile TLS kurulursa ve `/hub-info`
    aynı hub kimliğini ve CA parmak izini söylerse geçer. Bu, hem eşitlemede hem ağ durumu
    denetiminde (en fazla dakikada bir) yapılır.
  - **İlk eşleşmede:** "Ağdaki hub'ları ara" yalnızca adresi doldurur. Parmak izini kullanıcı hub
    ekranıyla karşılaştırıp girer. Listedeki kısa parmak izi yalnızca doğru satırı seçmeye yarar.

### Hub olmadan aktarım: animasyonlu QR ve `.lumen` (Adım 5b)
Yalnızca **öğretmen telefonları** arasında çalışır: paket sınıfın tam günlüğünü taşır (ADR-010).
Öğretmen ana ekranındaki "Hub olmadan eşitle" dört seçenek sunar: QR ile al, QR ile gönder, dosyaya
aktar, dosyadan al. Kurallar `packages/core/lib/src/sync/` içindedir (`device_cert`, `transfer`,
`qr_frames`, `lumen_file`).

- **Gönderen kim? Cihaz sertifikası.** Her LAN eşitlemesinde telefon Ed25519 açık anahtarını gönderir;
  hub `{deviceId, accountId, ad, sınıflar, anahtar, süre}` belgesini roster anahtarıyla imzalar.
  Süre belirteç ömrüdür (30 gün). Anahtarın tohumu telefonun şifreli veritabanında durur (ADR-015).
  Plan `flutter_secure_storage` diyordu; veritabanı anahtarı zaten orada olduğundan tek bir sır
  yeterli görüldü. Sertifikası olmayan ya da süresi dolmuş telefon **gönderemez**, alabilir.
- **Paket:** `{v, cert, sig, data}`. `data` = zlib(kanonik JSON); `sig` gönderen telefonun `data`
  üzerindeki imzası. Alıcı açmadan önce sertifikayı (hub imzası, süre) ve imzayı doğrular; böylece
  sertifikasız biri sıkıştırma bombası gönderemez. Açılmış boyut en fazla 32 MiB.
- **Alıcının kuralları:**
  - Yalnızca alıcının da sınıfı olan sınıflar alınır.
  - Gelen roster yereldekinden yeniyse doğrulanıp uygulanır; eskiyse yereldeki kalır (geri alma yok).
    Yeni roster'da alıcı öğretmen yoksa o sınıfın verisi silinir (§3.2).
  - Gönderen, kullanılan roster'da o sınıfın öğretmeni olmalı ve sınıf sertifikasında yazmalı.
    Sınıftan çıkarılmış öğretmenin paketi, yeni roster'ı bilen telefonda reddedilir.
  - Olaylar hub ile aynı kurallarla (`clientEventProblem`) tek tek denetlenir; uymayan atlanır.
    Aynı id farklı içerik sessizce ezilmez. Hub'ın kendi olayları (`roster_change`) pakete girmez.
  - Alıcı ekranda göndereni ve yeni kayıt sayısını görür, onaylarsa alınır. Alınan olaylar
    "bekliyor" işaretlenir ve ilk LAN eşitlemesinde hub'a gider.
- **Yalnızca eksikler: sürüm özeti.** Alıcının QR'ı tek kullanımlık X25519 anahtarının yanında sınıf
  başına `{cihaz: en büyük HLC}` özetini taşır; gönderen yalnızca bunlardan sonraki olayları yollar.
  QR metni 1800 karakteri aşarsa özet atılır ve tam paket gider. Dosya her zaman tam pakettir.
- **QR:** paket alıcının anahtarına şifreli zarfla (yukarıdaki X25519 zarfı) kapatılır ve 400 baytlık
  karelere bölünür: `LMN1:<paketId>:<sıra>/<toplam>:<crc32>:<base64>`. Gönderen saniyede ~5 kare
  döngüyle gösterir; alıcı sıradan bağımsız toplar, bozuk ve başka pakete ait kareyi atar. 150 kareyi
  (~30 sn) aşınca ekran dosya yolunu önerir. QR'ı `qr` paketiyle uygulama kendisi çizer:
  `qr_flutter`, hub'ın kullandığı `qr` 4 sürümüyle çakışıyor.
- **`.lumen`:** `LUMEN1\n` + parolalı zarf: Argon2id (64 MiB, 3 tur; parametreler başlıkta) +
  AES-256-GCM. Bilgisayarda ~0,8 sn sürer; telefonda ekran donmasın diye ayrı isolate'te çalışır.
  Açarken 256 MiB'tan fazla bellek ya da 10'dan çok tur isteyen dosya reddedilir. Parola en az 10
  karakter (kullanıcı kararı); tek karakter tekrarı ve `1234567890`, `qwertyuiop` gibi diziler
  reddedilir. Ekran parolanın dosyayla aynı yoldan gönderilmemesini söyler. Paylaşım işletim
  sisteminin menüsüyle (`share_plus`), seçim dosya seçiciyle (`file_picker`) yapılır.

## Sonuçlar
- Telefonun yerel veritabanı sürüm 2'ye geçer:
  - `events` tablosu; hub'a gitmemiş olaylar `pending` ile işaretlenir.
  - `sync_state` tablosu: sınıf başına hub sıra numarası.
  - Son eşitleme yolu (`lastSyncPath`).
- Ekranda "Son eşitleme: <tarih> (<yol>)" artık gerçek yolu gösterir.
- `GET /me/sync` kaldırıldı. Adım 4 sürümündeki uygulamalar güncellenene kadar öğrenci/veli
  eşitlemesi yapamaz, ama PIN ile çevrimdışı girişleri sürer. Proje henüz dağıtılmadığı için kabul
  edildi.
- **Hub adresi çalışırken değişirse:** sunucu sertifikası yalnızca açılışta yenilenir (ADR-009).
  Sertifikada yeni IP olmadığı için TLS kurulmaz ve hub yeniden başlatılana kadar eşitleme yapılamaz.
  Bu yüzden `setup.md` hub'a modemde sabit IP verilmesini önerir.
- **iOS:** `NSLocalNetworkUsageDescription` ve `NSBonjourServices` eklendi. iOS 14+ çok noktaya yayın
  *gönderimi* için `com.apple.developer.networking.multicast` hakkını ister. iOS derlemesi
  (Adım 12) bu hakkı ya da Bonjour (`NSNetServiceBrowser`) tabanlı bir arama ister. O zamana kadar
  iOS'ta eşleşme QR ile yapılır.

## Değerlendirilen alternatifler
- **`nsd` paketi** (Android NSD / iOS Bonjour). Plan bunu öngörüyordu; uygulamada bırakıldı:
  - Yerel kod ve platform izni ekler.
  - Testte gerçek hub yanıtlayıcısıyla birlikte çalıştırılamaz.
  - Eski tip sorgu Android'de çok noktaya yayın kilidi olmadan aynı işi görür.
  - iOS için Adım 12'de yeniden değerlendirilecek.
- **Yalnızca TLS, ayrı zarf yok.** §2.4 açıkça X25519 + AES-GCM istiyor. Ayrıca QR ve dosya yolları
  TLS'siz çalışır; tek bir zarf biçimi üç yolu da kapsar.
- **Statik–statik X25519** (telefonun da kalıcı anahtarı olsun). Her istekte tek kullanımlık anahtar,
  ileri gizlilik sağlar ve telefonda ek bir sır saklamayı gerektirmez. Göndereni doğrulama ise oturum
  belirteciyle yapılıyor; QR ve dosya yolunda cihaz sertifikasıyla (yukarıda).
- **QR ve dosyada göndereni doğrulamamak** (yalnızca şifreleme). Parolayı ya da QR'ı ele geçiren
  herkes sınıfa sahte yoklama yazabilirdi; kullanıcı sorusu üzerine sertifika eklendi.
- **Telefonun çalınması** sertifikayla tam çözülmez: kilit açılırsa telefon 30 gün gönderebilir.
  Karşı önlemler PIN, 5 hatada kilit ve öğretmenin roster'dan çıkarılması (alıcı yeni roster'ı
  bildiği anda paket reddedilir).
