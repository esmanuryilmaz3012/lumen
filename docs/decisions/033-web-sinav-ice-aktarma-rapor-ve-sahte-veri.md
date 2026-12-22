# ADR-033: Web'de sınav içe aktarma, sınıf raporu, SMS kuyruğu ve sahte veri

- **Durum:** Kabul edildi (A-2)
- **Tarih:** 2026-12-20
- **İlgili:** ADR-018 (sınav olayı, ekranlar), ADR-030 (web), ADR-040 (SMS kuyruğu), §5.5, §10

## Bağlam
A-2 görevi web öğretmen masaüstüne toplu sınav içe aktarma (CSV ve Excel), sınıf raporu PDF'i, SMS
kuyruğu ve sahte okul verisi betiği istiyor. Planlanan iki paket projeyle uyuşmadı:
- `excel` paketi `archive` 3 istiyor; core `archive` 4 kullanıyor.
- `pdf` paketinin barkod bağımlılığı `qr` 3 istiyor; hub `qr` 4 kullanıyor. Paketin yeni sürümü yok.

## Karar

### Toplu sınav içe aktarma
- **Biçimler:** CSV (UTF-8, BOM'lu ya da değil; UTF-8 değilse Windows-1254) ve Excel `.xlsx`.
  Ayırıcı ilk satırdan seçilir (`;` Türkçe Excel, sekme, `,`). Eski `.xls` desteklenmez.
- **`.xlsx` okuyucu bizimdir (kullanıcı kararı):** `.xlsx` bir zip içinde XML'dir; projede zaten olan
  `archive` ve `xml` paketleriyle yalnızca ilk çalışma sayfasının hücre metinleri okunur (paylaşılan
  metin, satır içi metin, sayı). Formül ve biçim yok sayılır. Açılmış dosya en çok 16 MiB.
- **Akış:** dosya → önizleme. Başlık satırı, ad ve not sütunu kendiliğinden bulunur (başlıkta "Ad",
  "Öğrenci", "Not", "Puan"… ya da veriye bakarak; 1, 2, 3… diye giden sıra sütunu not sayılmaz);
  öğretmen değiştirebilir.
- **Ad eşleşmesi** roster'daki adlarla, Türkçe büyük/küçük harf (I/ı, İ/i) ve boşluk duyarsızdır.
  Tahmin yapılmaz: eşleşmeyen ya da birden çok öğrenciye uyan satırı öğretmen seçer ya da çıkarır.
  Aynı öğrenci iki satırda olamaz. Aralık dışı not kırmızıdır; sorunlu satır varken kaydedilmez.
  Boş not "sınava girmedi" sayılır ve kayıt yazılmaz.
- **Kayıt:** mobil ile aynı `exam_result` olayı (`examId` = `exam-` + 8 onaltılık, `title`, `date`,
  `score`, `maxScore`; ADR-018). Olay kuralları yazmadan önce denetlenir; olaylar bekleyen olur,
  eşitlemede hub'a gider. Not yüzdeye risk motoru çevirir.
- **Şablon:** sınıfın öğrenci adlarıyla doldurulmuş, `;` ayırıcılı, BOM'lu CSV (Türkçe Excel doğru açar).

### Sınıf raporu: tarayıcının yazdırması (kullanıcı kararı)
- Rapor A4 yatay, yazdırılabilir bir HTML belgesidir; görünmez bir çerçevede (`srcdoc`; hub'ın CSP'si
  `blob:` çerçeveyi engeller) açılır ve tarayıcının yazdırma penceresi gelir. Öğretmen "PDF olarak kaydet"i ya da yazıcıyı seçer.
- Arapça harf birleştirme ve sağdan sola düzeni tarayıcı yapar; metin seçilebilir, dosya küçüktür.
  Yazı tipleri uygulamayla gelen Noto Sans / Noto Sans Arabic'tir; internet gerekmez.
- İçerik ekrandaki tabloyla aynıdır (core risk motoru): okul, sınıf, öğretmen, dönem, tarih, renk
  sayıları; öğrenci başına üç ışık + genel ışık (renk **ve** kelime), skor, nedenler; altta "Bu bir
  öneridir…" ve kişisel veri uyarısı. Kullanıcı verisi HTML'e kaçırılarak ve `<bdi>` ile yazılır.
- Yazdırmadan önce "rapor kişisel veri içerir" uyarısı gösterilir. Rapor hiçbir yere gönderilmez.

### SMS kuyruğu (kullanıcı kararı: görüntüle + taslak + onay)
- Sınıf ekranında "SMS" sekmesi Ş-1'in uçlarını kullanır (`GET/POST /classes/{id}/sms`,
  `approve|cancel|retry`). Metni hub Katman 1 şablonundan üretir; öğretmen değiştiremez (ADR-040).
- Öğretmen öğrencileri seçer (kırmızı ve sarı ışıklılar başta seçili); hub taslak üretir. Atlananlar
  nedeniyle gösterilir (`sms.skip.<kod>`). Her taslak **tek tek**, metni ve maskeli numarası görülerek
  onaylanır; birden çok SMS'e bölünecekse uyarı çıkar. Onaysız hiçbir mesaj gitmez; rızası olmayan
  velinin öğrencisi kuyruğa girmez (hub `no_consent`).
- SMS uçları yalnızca çevrimiçidir; hub kapalıyken sekme hata gösterir.

### Sahte okul verisi
- `scripts/seed-data` bir workspace paketidir (`lumen_seed`). `bin/seed.dart` verilen boş klasöre yeni
  bir hub kurar ve hub'ın kendi kütüphanesiyle doldurur; hub koduna dokunmaz ve ayrı bir içe aktarma
  komutu gerektirmez (kullanıcı kararı).
- Veri sabit tohumla üretilir (her çalıştırmada aynı): 1 okul, 2 sınıf, 2 öğretmen, sınıf başına 25
  öğrenci ve birer veli; dönem başından bugüne yoklama, 4 sınav, veli görüşmeleri; SMS tercihli
  velilerin bir kısmı rızalı, bir kısmı rızasız; birkaç Arapça konuşan veli.
- Öğrenciler dört örüntüye bölünür: yeşil, sarı, kırmızı ve **trend** (dönem iyi, ama son iki haftada
  devamsızlık artmış ve son sınav belirgin düşük). Böylece her renk ve trend düzeltmesi görünür.
- Adlar uydurmadır; telefon numaraları operatöre ayrılmamış `0500 000 …` önekindedir.
- Parolalar ve PIN'ler betik çalışırken sorulur; hiçbir dosyaya ve belgeye yazılmaz.
- **`--demo` (sonradan eklendi, kullanıcı kararı):** repoyu inceleyenler sistemi hemen deneyebilsin diye
  hiçbir şey sormadan, README'de yazan herkese açık parola, şifre, PIN ve sabit davet kodlarıyla kurar.
  Bunlar sır değildir, çünkü yalnızca uydurma veri içeren yeni bir hub'da geçerlidir. Sabit kod yalnızca
  betikten verilebilir; hub API'si her zaman rastgele kod üretir.

## Sonuçlar
- Yeni dış bağımlılık yok (yalnızca zaten çözülmüş `archive` ve `xml` doğrudan bağımlılık oldu).
- "PDF" kaydetmeyi öğretmen yazdırma penceresinden seçer; doğrudan `.pdf` indirme yoktur.
- Hub'ın `writeAtomic`'i Windows'ta ara sıra "Erişim engellendi" verebiliyor; sahte veri betiği bu
  yüzden yarıda kalabilir (issue #26, Ş). Kalırsa klasör silinip betik yeniden çalıştırılır.

## Değerlendirilen seçenekler
- **`excel_community` paketi:** sürümleri uyumlu ama az bilinen bir çatallama ve gerekmeyen yazma
  özellikleri getiriyor.
- **Flutter ile çizilmiş sayfaları resim olarak PDF'e koymak:** doğrudan iner ama metin seçilemez,
  dosya büyük olur.
- **Betik yalnızca olay dosyası üretsin, hub'a içe aktarma komutu Ş'den istensin:** veri Ş'ye bağımlı
  kalırdı.
