# apps/web — Öğretmen masaüstü (Flutter Web PWA)

Hub'ın HTTPS adresinden sunulan, internet olmadan çalışan öğretmen uygulaması (ADR-030).
Kurulum, derleme ve CA güveni: `scripts/setup.md` → "Web (A)".

## Şu an olanlar (A-1)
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

## Klasörler
| Yol | İçerik |
| --- | --- |
| `lib/src/auth/` | Giriş akışı, PIN (Argon2id), eşitleme |
| `lib/src/hub/` | Hub istemcisi (aynı köken `fetch`) |
| `lib/src/storage/` | Anahtar-değer deposu, şifreleme, yerel veri modeli |
| `lib/src/platform/` | Tarayıcıya özgü kod (IndexedDB, WebCrypto, fetch, service worker); testlerde saplama |
| `lib/src/ui/` | Ekranlar |
| `web/` | `index.html`, `manifest.json`, `flutter_bootstrap.js` şablonu, `lumen_sw.js` |
| `assets/fonts/` | Noto Sans ve Noto Sans Arabic (OFL, lisans metinleri yanında) |

Metinler `packages/core/lib/src/i18n/keys_web.dart` dosyasındadır (`web.` önekli, tr/ar/en).

## Sonraki adımlar
CSV/Excel sınav içe aktarma, PDF sınıf raporu, SMS kuyruğu görüntüleme, `.lumen` içe/dışa aktarma ve
kurulum sihirbazı A'nın sonraki görevlerindedir.
