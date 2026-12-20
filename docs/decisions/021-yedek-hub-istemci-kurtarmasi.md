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
- **Geri verilemeyen sınıf (404 veya 403):** 403, öğretmenin sınıfa yedek alındıktan sonra atandığı anlamına
  gelir (Ş'nin PR #35 incelemesi). Her iki durumda da:
  - Kurtarma o sınıfı atlar ve pencerede gösterir; diğer sınıflarla devam eder.
  - Sınıfın verisi **telefonda tutulur.** Normal eşitleme hub'ın döndürmediği sınıfı telefondan siler; ama yedekten
    sonraki kayıtların tek kopyası bu telefonda olabilir. Bu yüzden kurtarma dönemi boyunca silinmez.
  - Dönem kaydedilmez. Admin öğretmeni sınıfa yeniden atayınca (veya sınıfı açınca) sonraki eşitleme kurtarmayı
    tamamlar.
  - Hub dönemi kapatınca (409) sınıf artık tutulmaz; normal kural geçerli olur (ADR-010, en az veri).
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
  - yedekten sonra sınıfa atanan öğretmenin (403) sınıf verisi telefonda kalıyor, admin atayınca kurtarma bitiyor;
  - dönem kaydedildikten sonra kurtarma tekrarlanmıyor;
  - yedek hub'ın sonraki roster'ı telefonun doğrulayıcısından geçiyor.
- Gerçek telefon ve iki bilgisayarla deneme Ş ile birlikte yapılacak.
