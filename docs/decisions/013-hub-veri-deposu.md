# ADR-013: Hub veri deposu — şifreli, salt-eklemeli, hash zincirli dosyalar

- **Durum:** Kabul edildi
- **Tarih:** 2026-12-19
- **İlgili spesifikasyon:** §2.1, §2.3, §8

## Bağlam
Hub tüm verinin ana kaynağıdır ve okul bilgisayarında (Windows, macOS, Linux) çalışır. Veri diskte şifreli
olmalıdır. Spesifikasyon mobilde SQLCipher öngörür; hub için yerel kütüphane gerektiren bir veritabanı,
üç işletim sisteminde kurulumu zorlaştırır.

## Karar
- Her sınıfın olay günlüğü `events/<sınıf>.log` dosyasıdır. Dosya **yalnızca sona eklenir**.
- Her satır: `{"seq", "prev", "data"}`.
  - `data`: olayın JSON'u, veri anahtarıyla (DEK) **AES-256-GCM** şifreli.
  - AAD = sınıf + `seq` + `prev`: satırı başka yere taşımak veya zinciri değiştirmek şifre çözmeyi bozar.
  - `prev`: önceki satırın SHA-256'sı. Aradan satır silmek veya araya satır eklemek tespit edilir.
- `events/<sınıf>.head` son satırın sıra no ve özetini şifreli tutar: **sondan satır silmek** de tespit edilir.
- Bütünlük bozuksa hub **açılmaz** (`LogIntegrityError`). Tek istisna: `.head` güncellenmeden önce yarım
  kalmış son satır (elektrik kesintisi) atılır.
- Hesaplar, oturumlar, sınıflar, imzalı roster'lar ve davet kodları `state.enc` dosyasındadır: tek JSON,
  DEK ile şifreli, geçici dosya + yeniden adlandırma ile **atomik** yazılır.
- Açılışta tüm günlük belleğe, core'daki `EventLog`'a yüklenir.
- **Eşitleme imleci sunucu sıra numarasıdır (`seq`), HLC değil.** Günlerce çevrimdışı kalan bir cihaz eski
  HLC'li olaylar getirebilir; "şu HLC'den sonrasını ver" sorgusu bunları kaçırır, geliş sırası kaçırmaz.

## Değerlendirilen alternatifler
- **SQLCipher (sqlite3 + şifreleme):** her işletim sistemi için yerel kütüphane gerekir; hub'ın sorgu
  ihtiyacı küçük (sınıf başına birkaç bin olay).
- **Şifresiz SQLite + disk şifrelemesi:** okul bilgisayarında BitLocker/FileVault'un açık olduğuna güvenilemez.

## Sonuçlar
- Saf Dart; tek `dart compile exe` ile her işletim sisteminde çalışır.
- Bellek kullanımı olay sayısıyla doğrusal büyür. Bir sınıf 100 000 olayı aşarsa SQLCipher'a geçiş
  yeniden değerlendirilir (biçim değişikliği yeni bir ADR gerektirir).
- Olay silme yine bir olaydır (ADR-003); dosyadan satır silinmez.
