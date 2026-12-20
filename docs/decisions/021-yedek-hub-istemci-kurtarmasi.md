# ADR-021: Yedek hub için telefonun kurtarma adımı

- **Durum:** Kabul edildi
- **Tarih:** 2026-12-20
- **İlgili spesifikasyon:** §2.3, §16 ("veri kaybolmaz")
- **İlgili kararlar:** ADR-016 (eşitleme), ADR-044 (yedek hub, Ş)
- **İlgili issue:** #20 (Ş → E)

## Bağlam
ADR-044'te hub eski bir yedekten açılınca bir kurtarma dönemi başlatıyor (`/hub-info` → `restoreEpoch`). Bu
dönem için iki uç nokta açıyor: `recovery/roster` ve `recovery/events`. Telefon iki sebeple veriyi kendiliğinden
geri vermiyordu:
- hub'ın kabul ettiği olaylar telefonda gönderilmiş sayılıyor ve bir daha yollanmıyor;
- telefondaki roster sürümü yedektekinden yüksek kalıyor.

## Karar
- **Ne zaman:** Cihazda geçerli oturumlu bir öğretmen hesabı varsa her eşitlemenin başında `/hub-info` bir kez
  sorulur. `restoreEpoch` boş değilse ve eşleşme kaydındakinden (`HubPairing.restoreEpoch`) farklıysa
  kurtarma yapılır.
- **Öğretmen hesabı başına, her sınıf için** (normal eşitlemeden önce):
  1. Son imzalı roster gönderilir. Hub yalnızca kendi imzasını ve daha yüksek sürümü benimser.
  2. **Bütün** günlük gönderilir. Buna hub'dan gelen olaylar ve hub'ın kendi yazdığı roster değişikliği kayıtları
     da dahildir. Sayfa başına en fazla 1000 olay gider.
  3. `hubSeq` 0 yapılır. Ardından normal eşitleme hub'ın günlüğünü baştan çeker.
- **Reddedilen olay silinmez.** Normal eşitlemede reddedilen bekleyen olay silinir; kurtarmada bu yapılmaz:
  - Olay gönderilmiş sayılır. Aksi hâlde hemen ardından gelen normal eşitleme onu yeniden gönderip silerdi.
  - Telefonda kalır ve "Yedek hub'a aktarılamayan kayıtlar" penceresinde gösterilir: sınıf, tarih, öğrenci,
    hub'ın gerekçesi.
- **Yedekte olmayan sınıf (404):** kurtarma o sınıfı atlar ve pencerede gösterir. Admin sınıfı yeniden açar
  (ADR-044, bilinen sınır).
- **Dönemin kaydedilmesi:** Dönem yalnızca bütün öğretmen hesapları kurtarmayı tamamlayınca kaydedilir.
  - Oturumu bitmiş bir öğretmen hesabı varsa dönem kaydedilmez. Öğretmen yeniden girince sonraki eşitleme
    kurtarmayı tamamlar.
  - Hub dönemi kapattıysa (409 `not_in_recovery`), geri verilecek yer kalmadığı için dönem yine kaydedilir.
- **Adres:** Yedek hub yeni bir adreste açılır. Mevcut `relocateHub` yolu yeterlidir: hub ulaşılamaz olunca
  mDNS ile aynı hubId ve CA parmak izi aranır.
- Cihazda yalnızca öğrenci/veli hesabı varsa hub sorulmaz. Bu hesaplar olay göndermez; kesitlerini her
  eşitlemede baştan alırlar.

## Varsayım (en güvenli seçenek)
- Kurtarma her öğretmen için bir kez çalışır. Yeniden göndermek zararsızdır: aynı olay hub'da `duplicate`
  sayılır. Bu yüzden yarıda kalan bir kurtarma, sonraki eşitlemede baştan tekrar edilir.

## Sonuçlar
- Gerçek hub ile uçtan uca test (`apps/mobile/test/backup_recovery_test.dart`):
  - telefon yeni adresi buluyor;
  - yedekten sonraki olayları, bekleyen olayı ve roster'ı geri veriyor;
  - reddedilen kayıt telefonda kalıyor;
  - dönem kaydedildikten sonra kurtarma tekrarlanmıyor;
  - yedek hub'ın sonraki roster'ı telefonun doğrulayıcısından geçiyor.
- Gerçek telefon ve iki bilgisayarla deneme Ş ile birlikte yapılacak.
