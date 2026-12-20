# ADR-032: Web'de `.lumen` aktarımı, cihaz sertifikası ve Web Worker

- **Durum:** Kabul edildi (A-2)
- **Tarih:** 2026-12-20
- **İlgili:** ADR-016 (eşitleme paketi, `.lumen`), ADR-030 (web masaüstü), §2.4, §3.3

## Bağlam
ADR-016 hub olmadan aktarımı (QR ve `.lumen`) "yalnızca öğretmen telefonları arasında" diye tanımladı.
A-2 görevi web'de `.lumen` içe ve dışa aktarmayı istiyor. Okulda hub kapalıyken öğretmen web'de yoklama
ya da not girmiş olabilir; bu kaydı telefonuna ya da başka bir öğretmenin bilgisayarına taşıyabilmeli.
Görev ayrıca Argon2'nin web'de ana iş parçacığını dondurmamasını istiyor: `.lumen` 64 MiB, 3 turluk
Argon2id kullanır ve tarayıcıda (JS/wasm) birkaç saniye sürer.

## Karar

### Web de bir öğretmen cihazıdır (kullanıcı kararı)
- Web, telefonlarla **aynı paketi ve aynı kuralları** kullanır: core `buildTransfer` / `openTransfer`,
  `encodeLumenFile` / `decodeLumenFile`. Ayrı bir biçim yoktur; web'in dosyası telefonda, telefonun
  dosyası web'de açılır.
- Yalnızca **dosya yolu** vardır; web'de QR gönderme/alma yoktur.
- Kurallar değişmez: gönderen hub'ın verdiği cihaz sertifikası ve imzasıyla doğrulanır; alıcı yalnızca
  kendi sınıflarının, o sınıfın geçerli roster'ında öğretmen olan göndericiden gelen ve olay kurallarına
  uyan olaylarını alır. Alınan olaylar "bekleyen" olur ve ilk hub bağlantısında hub'a gider; hub kendi
  kurallarıyla yeniden denetler.

### Cihaz sertifikası
- Tarayıcı ilk eşitlemede bir Ed25519 imza anahtarı üretir. Tohum, öbür yerel veriler gibi
  dışa aktarılamaz WebCrypto anahtarıyla şifreli IndexedDB kaydında durur (ADR-030).
- Her eşitlemenin ilk isteğinde `devicePublicKey` gönderilir; hub'ın döndürdüğü sertifika öğretmen
  hesabıyla saklanır (mobil ile aynı, ADR-016). Süresi 30 gündür.
- Sertifikası olmayan ya da süresi dolmuş tarayıcı **gönderemez**, alabilir. Ekran "önce bu tarayıcıyı
  hub ile eşitleyin" der.
- Hub tarafında değişiklik yoktur; `/api/v1/sync` sertifikayı zaten veriyor.

### Argon2id Web Worker'da
- Şifreleme ve çözme `worker/lumen_kdf_worker.dart` içinde çalışır; `dart compile js` ile
  `build/web/lumen_kdf_worker.js` olur. Sayfa `new Worker('lumen_kdf_worker.js')` ile başlatır, işi
  bitince kapatır. İleti: `{op, password, data}` → `{ok, data}` ya da `{ok: false, error}`.
- İşçide `window` yoktur; `cryptography` paketi rastgele sayı için `window.crypto` okuduğundan işçi
  başlarken `self`'i `window` adıyla tanıtır ve saf Dart uygulamasını seçer (Argon2id zaten Dart).
  Deneme hub'ında ölçüm: şifreleme ve çözme yaklaşık 7'şer saniye; bu sürede en uzun kare arası 100 ms.
- Paketin kendisi (imza, sertifika, roster denetimi) ana iş parçacığında kalır; bunlar hızlıdır.
- Derleme tek komuttur: `dart run tool/build.dart` (önce Flutter, sonra işçi). İşçi dosyası
  `build/web` içinde olduğu için hub'ın `lumen-precache.json` listesine girer ve çevrimdışı da çalışır.
- İşçi yüklenemezse (ör. yalnızca `flutter build web` çalıştırılmış) işlem başlamaz ve açık hata
  gösterilir; ana iş parçacığında çalıştırmaya geri dönülmez (ekran donmasın diye).
- Parola işçiye yalnızca ileti olarak gider, saklanmaz. Parola kuralı mobil ile aynıdır
  (`lumenPasswordProblem`); ekran parolanın dosyayla aynı yoldan gönderilmemesini hatırlatır.

## Sonuçlar
- Öğretmen hub yokken de web ile telefonu arasında kayıt taşıyabilir.
- `flutter run` ile geliştirmede işçi yoktur; `.lumen` denemek için `tool/build.dart` ile derlenip hub
  üzerinden açılır.
- Testler (Dart VM) şifrelemeyi core ile doğrudan, test parametreleriyle yapar (`MemoryFiles`).

## Değerlendirilen seçenekler
- **Web'de `.lumen` olmasın** (ADR-016 olduğu gibi): görevle çelişir; kullanıcı web'in öğretmen cihazı
  sayılmasını seçti.
- **Argon2 ana iş parçacığında, ilerleme göstergesiyle:** tarayıcıda birkaç saniye donma olur; görev
  açıkça bunu istemiyor.
- **İşçiyi wasm derlemek:** JS işçisi yeterince hızlı ve her tarayıcıda çalışıyor; wasm işçisi ek
  yükleme kodu gerektirir.
