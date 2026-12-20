# apps/web — Öğretmen masaüstü (Flutter Web PWA)

Hub'ın HTTPS adresinden sunulan, internet olmadan çalışan öğretmen uygulaması (ADR-030).
Kurulum, derleme, CA güveni ve sahte veriyle uçtan uca deneme: `scripts/setup.md` → "Web (A)".

## Hızlı başlangıç
```powershell
cd apps/web
dart run tool/build.dart
cd ../..
dart run scripts/seed-data/bin/seed.dart --data-dir ./demo/hub-data
dart run apps/hub/bin/lumen_hub.dart --data-dir ./demo/hub-data serve
```
Sonra okul CA'sını ekleyip `https://<hub-ip>:8443/` adresini Chrome ya da Edge'de açın. Müdür `mudur`,
öğretmenler `ogretmen1` ve `ogretmen2`; parolaları betik sorar, hiçbir yere yazılmaz.

## Özellikler (A-1, A-2, A-3)
- **Giriş:** ilk giriş hub'a (kullanıcı adı + şifre + PIN); sonra hub kapalıyken yalnızca PIN.
  Her girişte imzalı roster doğrulanır; roster'da olmayan öğretmen giremez. 5 hatalı PIN → 5 dakika kilit.
- **Sınıflarım:** sınıf başına öğrenci sayısı, kırmızı/sarı/yeşil sayıları, hub'a gitmemiş kayıtlar.
- **Risk ışıkları:** devamsızlık, sınav ortalaması, görüşme, genel ışık, skor ve nedenler; ışıklar
  `packages/lumen_ui`'daki trafik ışığıdır, öğrenci adına tıklayınca risk görünümü açılır (ADR-018). Hesap core'daki
  `evaluateClass` ile yapılır; dönem core'daki `termFor`'dan gelir (ADR-018); mobil ile aynı.
- **Toplu yoklama:** tarih seçimi, "Tümü geldi", "Geçen haftadan kopyala"; kayıtlar çevrimdışı yazılır,
  eşitlemede hub'a gider.
- **Eşitleme:** `POST /api/v1/sync`, şifreli zarf (ADR-016).
- **Dil:** tek genel düğme (tr, ar, en); Arapça'da sağdan sola.
- **Çevrimdışı:** `web/lumen_sw.js` + hub'ın ürettiği `/lumen-precache.json`.
- **Yerel veri:** IndexedDB, dışa aktarılamaz WebCrypto AES-256-GCM anahtarıyla şifreli.
- **Sınavlar (A-2):** CSV ve Excel (`.xlsx`) dosyasından toplu not; önizlemede ad eşleştirme ve
  sorunlu satırlar, öğrenci adlarıyla şablon CSV (ADR-033).
- **Sınıf raporu (A-2):** A4, yazdırma penceresi; öğretmen "PDF olarak kaydet"i seçer. Arapça sağdan sola.
- **SMS kuyruğu (A-2):** Ş-1'in hub uçlarıyla taslak, tek tek onay, iptal, yeniden deneme; rızasız
  veli atlanır, onaysız mesaj gitmez (ADR-040, ADR-033).
- **`.lumen` (A-2):** hub olmadan dosyayla aktarım; web telefonlarla aynı kurallarla bir öğretmen
  cihazıdır (cihaz sertifikası, imza). Argon2id Web Worker'da çalışır (ADR-032).

## Klasörler
| Yol | İçerik |
| --- | --- |
| `lib/src/auth/` | Giriş akışı, PIN (Argon2id), eşitleme |
| `lib/src/hub/` | Hub istemcisi (aynı köken `fetch`) |
| `lib/src/storage/` | Anahtar-değer deposu, şifreleme, yerel veri modeli |
| `lib/src/platform/` | Tarayıcıya özgü kod (IndexedDB, WebCrypto, fetch, service worker); testlerde saplama |
| `lib/src/ui/` | Ekranlar |
| `lib/src/exams/` | CSV ve `.xlsx` okuma, ad eşleştirme, sınav olayları |
| `lib/src/report/` | Yazdırılabilir sınıf raporu (HTML) |
| `lib/src/sms/` | SMS kuyruğu istemcisi |
| `lib/src/transfer/` | `.lumen` aktarımı |
| `worker/` | `.lumen` şifreleme işçisi (Web Worker, `tool/build.dart` derler) |
| `tool/build.dart` | Tek komutla derleme: Flutter + işçi |
| `web/` | `index.html`, `manifest.json`, `flutter_bootstrap.js` şablonu, `lumen_sw.js` |
| `assets/fonts/` | Noto Sans ve Noto Sans Arabic (OFL, lisans metinleri yanında) |

Metinler `packages/core/lib/src/i18n/keys_web.dart` dosyasındadır (`web.` önekli, tr/ar/en).

## Yapay zekâ önerileri (A-2b, ADR-034)
- Öğrenci penceresinde sınav analizi, devamsızlık kontrol listesi ve veli bilgilendirme taslağı
  (taslak velinin dilinde); sınıf ekranındaki "Yapay zekâ" sekmesinde ders notunun sade açıklaması ve
  çeviri. Her çıktıda kaynak etiketi ("Kaynak: şablon" / "hub modeli") ve öğretmen notu bulunur.
- Çıktı saklanmaz, veliye kendiliğinden gitmez; veli metinleri yalnızca kopyalanır. Hub bağlantısı gerekir.

## Okul kurulumu ve üyeler (A-3, ADR-035)
- **Kurulum sihirbazı:** giriş ekranındaki "Okul kurulumu (müdür)". Müdür girer; öğretmen hesapları →
  sınıflar ve öğretmen atama → sonraki adımlar. Tarayıcıya hiçbir şey kaydedilmez. Hub'ın kendi ilk
  kurulumu (`lumen_hub setup`: okul adı, anahtar deposu parolası, CA) okul bilgisayarında kalır.
- **Üyeler sekmesi:** öğrenci/veli ekleme ve çıkarma, davet kodu (bir kez gösterilir), veli dili ve
  iletişim tercihi, SMS velisinin numarası (yalnızca maskeli görünür). Değişiklikten sonra imzalı yeni
  roster eşitlemeyle iner.
- **Arapça (RTL):** `test/rtl_test.dart` her ekranı Arapçada dar (800 px) ve geniş (1440 px) pencerede
  çizer; taşma testi düşürür. Telefon numarası her dilde soldan sağa çizilir (`PhoneText`).

## Neler hub ister, neler istemez
| Hub kapalıyken de çalışır | Hub bağlantısı gerekir |
| --- | --- |
| PIN'le giriş (daha önce bu tarayıcıda girilmişse) | İlk giriş, okul kurulumu (müdür) |
| Risk ışıkları, toplu yoklama, sınav içe aktarma | Üyeler sekmesi (roster'ı hub imzalar) |
| Sınıf raporu, `.lumen` aktarımı | SMS kuyruğu, YZ önerileri |
| Kayıtlar yerelde birikir | Eşitleme |

## Bilinen sınırlar
- Çevrimdışı mod yalnızca güvenilen HTTPS'te ve service worker destekleyen tarayıcıda çalışır
  (Chrome, Edge). Gizli pencerede ve uygulama içine gömülü tarayıcılarda (ör. Claude uygulamasının
  tarayıcı bölmesi) kurulmaz; durum çubuğu bunu söyler, uygulama hub açıkken yine çalışır.
- Tarayıcı verisi silinirse yerel kayıtlar da silinir; eşitlenmemiş kayıtlar kaybolur. "Sınıflarım"
  tablosundaki "Bekleyen kayıt" sıfır değilse tarayıcı temizlenmeden önce eşitleyin.
- Rapor PDF'i tarayıcının yazdırma penceresiyle kaydedilir ("PDF olarak kaydet").
