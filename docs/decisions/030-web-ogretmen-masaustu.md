# ADR-030: Web öğretmen masaüstü (Flutter Web PWA)

- **Durum:** Kabul edildi (Adım 7, A-1)
- **Tarih:** 2026-12-20
- **İlgili spesifikasyon:** §5.5, §2.4, §3.1–3.3, §10, §16

## Bağlam
Öğretmenler okuldaki bilgisayardan geniş tablolarla çalışmak istiyor: sınıf listesi, toplu yoklama,
risk ışıkları. Okulda internet olmayabilir, hub da her an açık olmayabilir. Web uygulaması bu yüzden:
- hub'dan sunulmalı ve internete hiç istek atmamalı;
- hub kapalıyken de açılmalı ve PIN ile giriş yapılabilmeli;
- tarayıcıda tuttuğu öğrenci verisini şifreli saklamalı;
- mobil ile aynı olayları aynı risk sonucuna çevirmeli (§16).

## Karar

### Sunum: aynı köken
- Web, hub'ın HTTPS adresinden sunulur (`https://<hub>:8443/`). API `/api/v1/` altındadır. Köken
  aynı olduğu için CORS gerekmez ve tarayıcı yalnızca hub'a bağlanır.
- Hub'da `apps/hub/lib/src/web/web_handler.dart` vardır; kayıt `routes.dart`'ta tek satırdır: kök
  router'ın `notFoundHandler`'ı web işleyicisidir.
  - Yalnızca `GET`/`HEAD` isteklerine bakar. `api/` ve `health` yolları hiçbir zaman web'e düşmez;
    bulunamazlarsa JSON 404 döner.
  - Yol geçişi (`..`, `\`, `:`, nokta ile başlayan adlar, sembolik bağlar) reddedilir.
  - Web klasörü şu sırayla aranır: `LUMEN_WEB_DIR`, `apps/web/build/web`, `../web/build/web`.
    Bulunamazsa "web arayüzü derlenmemiş" diyen kısa bir sayfa (503) gösterilir.
  - Tüm dosyalar `cache-control: no-cache` ile gider; tazeliği service worker yönetir.
  - HTML yanıtlarında CSP: `default-src 'self'`, `script-src 'self' 'wasm-unsafe-eval'`,
    `connect-src 'self'`, `frame-ancestors 'none'`, `object-src 'none'`. Uygulama dışarıya bağlanamaz.

### Derleme: CDN'siz wasm
- `flutter build web --wasm --no-web-resources-cdn`. CanvasKit/Skwasm hub'dan gelir
  (`useLocalCanvasKit: true`; CI bunu denetler).
- **Gömülü yazı tipleri:** Noto Sans ve Noto Sans Arabic (Regular + Bold, OFL, lisans metinleri
  `apps/web/assets/fonts/` altında). Flutter motorunun eksik karakter için `fonts.gstatic.com`'a
  gitme yolu CSP ile kapalıdır; tr/ar/en karakterleri gömülü yazı tiplerinde vardır.
- Skwasm tek iş parçacığıyla çalışır (COOP/COEP başlığı yok). Tablolarda performans yeterli;
  başlıklar eklenirse başka kaynakların yüklenmesi zorlaşacağı için şimdilik eklenmedi.

### Çevrimdışı açılış: kendi service worker'ımız
- **Flutter 3.50'nin `flutter_service_worker.js` dosyası kullanımdan kalkmıştır:** önbellek tutmaz ve
  kendi kaydını siler. Aynı kapsamda bizim kaydımızı da silerdi. Bu yüzden özel
  `web/flutter_bootstrap.js` şablonu `serviceWorkerSettings` vermez ve `lumen_sw.js` kaydeder.
- **`lumen_sw.js`:**
  - Dosya listesi ve sürüm hub'ın ürettiği `/lumen-precache.json`'dadır. Sürüm, dosyaların
    yol|boyut|değişme zamanı satırlarının SHA-256 özetinin ilk 8 baytıdır. `.map` dosyaları, Flutter'ın
    service worker'ı ve listenin kendisi listeye girmez.
  - Kurulumda dosyaların hepsi yeni bir `lumen-app-<sürüm>` önbelleğine indirilir; tamamı inince
    eski önbellek silinir. Yarım indirme eski sürümü bozmaz.
  - Sayfa açılışı (navigasyon) önce ağdan denenir, olmazsa önbellekteki `index.html` gelir. Diğer
    dosyalar önce önbellekten gelir.
  - **`/api/*` ve `/health` hiçbir zaman önbelleğe girmez:** öğrenci verisi yalnızca şifreli yerel
    depoda durur.
- **Durum çubuğu** dört durumu ayırır: hazır, hazırlanıyor, HTTPS yok (ADR-009) ve "tarayıcı önbelleği
  kuramadı" (gizli pencere, kurum ilkesi vb.). Hub erişilebilirliği 20 saniyede bir denetlenir.

### Yerel depo: IndexedDB + WebCrypto
- IndexedDB veritabanı `lumen`; iki depo: `kv` (kayıtlar) ve `keys` (anahtar). Açılışta
  `navigator.storage.persist()` istenir.
- Her kayıt **AES-256-GCM** ile şifrelenir (12 bayt rastgele nonce ‖ şifreli metin ‖ etiket).
  AAD = `lumen-web|<kayıt adı>`: bir kayıt başka bir adın yerine taşınırsa açılmaz.
- Anahtar WebCrypto'da **dışa aktarılamaz** (`extractable: false`) bir `CryptoKey`'dir ve
  IndexedDB'de durur. Sayfadaki kod anahtarın baytlarını hiçbir zaman göremez.
- Anahtar kaybolmuş ama kayıtlar duruyorsa (ör. site verisi yarım silinmiş) kayıtlar açılamaz:
  yerel veri silinir, kullanıcıya söylenir ve ilk girişle hub'dan yeniden eşitlenir.
- **Sınır (açıkça):** anahtar ve veri aynı tarayıcı profilindedir. Şifreleme; diskteki IndexedDB
  dosyalarının başka bir programla okunmasına ve profil dışına kopyalanan dosyalara karşı korur.
  Bilgisayarın Windows hesabına erişebilen birine karşı tek başına koruma değildir; asıl koruma PIN,
  roster ve Windows hesabıdır. Ortak bilgisayarda her öğretmenin ayrı Windows hesabı önerilir.

### Giriş ve eşitleme
- Web yalnızca **öğretmen** içindir. Yönetici hesabı web girişini kullanamaz (ADR-017), öğrenci ve
  veli mobil kullanır.
- **İlk giriş** hub'a (kullanıcı adı + şifre + PIN). Hub kimliği (hubId, roster açık anahtarı,
  eşitleme açık anahtarı) bu ilk kullanımda **sabitlenir**. Sonradan başka bir hub'a girilmek
  istenirse giriş reddedilir. Tarayıcı, mobildeki gibi QR parmak izi görmez; hub'ın gerçekliğini
  Windows'a eklenen okul CA'sı sağlar (ADR-009).
- **Sonraki girişler** çevrimdışı, yalnızca PIN'le. Kurallar ADR-015 ile aynıdır:
  - her girişte imzalı roster doğrulanır ve `VerifiedRoster.canSignIn` sorulur;
  - PIN Argon2id (19 MiB, 2 tur) özetiyle denetlenir; 5 hata → 5 dakika kilit (sayaç şifreli depoda,
    sayfa yenilemek kilidi kaldırmaz);
  - belirtecin bitmesine 3 gün kala uyarı; bitince PIN girişi sürer, yalnızca eşitleme durur.
- **PIN süresi** (Chrome, bu makinede ölçüldü): özet ≈0,8 sn (wasm), ≈0,9 sn (JS). Web'de isolate
  olmadığı için hesap sırasında "çalışıyor" penceresi gösterilir.
- Eşitleme `POST /api/v1/sync` ve şifreli zarfla yapılır (ADR-016). Tarayıcı başına bir cihaz kimliği
  üretilir (`web-<16 hex>`). Reddedilen olaylar tarayıcıdan silinir, `dropped` sınıflar silinir,
  `403 not_in_roster` gelirse o hesabın yerel verisi silinir (ADR-010). Hub'ın geri gönderdiği kendi
  olaylarımız "alındı" sayılmaz.
- Toplu yoklama kaydedilmeden önce core'daki olay kurallarıyla denetlenir (`validateClientEvents`).
  Risk tablosu yalnızca core motorundan gelir (`evaluateClass`); dönem core'daki `termFor`'dur
  (ADR-018), mobil ile aynıdır.

### Arayüz ayrıntıları
- Risk ışıkları paylaşılan `packages/lumen_ui` bileşenleriyle çizilir (ADR-018): tablo hücrelerinde
  küçük `TrafficLight` ve yanında aynı renk kelimesi; öğrencinin adına tıklayınca `StudentRiskView`
  açılır. Web kendi ışık çizimini yazmaz.
- Tek genel dil düğmesi (ADR-012); seçim `localStorage`'da (`lumen.lang`) durur. Arapça'da düzen
  sağdan soladır. Kullanıcı verisi (ad, sınıf adı) Unicode yön yalıtımına alınır; "3-A" Arapça
  arayüzde "A-3" olmaz.
- Yoklama günü ve dönem, öğretmenin **yerel takvim gününe** göre seçilir (Türkiye'de 00:00–03:00
  arası UTC'de hâlâ önceki gündür).
- Geniş tablolar yatay kayar ve kaydırma çubuğu hep görünür.

## Sonuçlar
- Web, mobil ve hub aynı olay kuralları ve aynı risk motorunu kullanır; aynı olay seti her yerde aynı
  ışığı verir (testle denetlenir).
- `routes.dart`'taki tek satır Ş'nin alanına dokunur; web işleyicisinin hub tarafı testleri Ş'ye
  bırakıldı (`[A → Ş]` issue).
- Tarayıcının çevrimdışı açılması için okul CA'sının Windows'a eklenmesi gerekir; adım `scripts/setup.md`
  "Web (A)" bölümündedir.
- Aynı bilgisayardaki aynı tarayıcı profilinde birden çok öğretmen hesabı durabilir; adlar giriş
  ekranında görünür, her biri kendi PIN'iyle girer.

## Değerlendirilen alternatifler
- **Flutter'ın kendi service worker'ı:** 3.50'de kullanımdan kalktı (yukarıda).
- **`drift` + `sqlite3.wasm` (OPFS):** daha ağır, ek wasm dosyası ve COOP/COEP ister; anahtar-değer
  ihtiyacımız için gereksiz.
- **Anahtarı PIN'den türetmek:** PIN 4–6 rakam olduğu için kaba kuvvete dayanıksız; kilit sayacı da
  şifreli depoda olduğu için açılışta anahtar gerekli. Dışa aktarılamaz anahtar seçildi.
- **Web'i ayrı bir sunucudan yayınlamak:** CORS, ayrı sertifika ve ikinci bir süreç demek; hub zaten
  HTTPS sunuyor.
