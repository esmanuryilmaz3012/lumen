# ADR-018: Öğretmen ekranları, trafik ışığı görünümü ve dönem tarihleri

- **Durum:** Kabul edildi
- **Tarih:** 2026-12-20
- **İlgili spesifikasyon:** §5.1, §5.2, §7, §10, §14.6, ADR-008, ADR-010

## Bağlam
Adım 6 öğretmenin mobil ekranlarını getirir: sınıf listesi, yoklama, sınav notu, öğrenci profili ve
veli görüşmesi. Spesifikasyon risk durumunu "üç ayrı ışık, genel ışık ve skor" olarak tarif eder ama
nasıl çizileceğini söylemez. §7 veliye yalnızca genel ışığın gösterileceğini yazar. Dönem tarihleri
risk hesabının girdisidir, ama hub'da dönem ayarı yoktur. Yoklamada "geçen haftadan kopyala" ve
sınavların cihazda adlandırılması da tanımlanmamıştır.

## Karar
- **Risk gerçek bir trafik ışığıyla gösterilir (kullanıcı kararı).** Dikey gövde; üstte kırmızı, ortada
  sarı, altta yeşil lamba. Yalnızca öğrencinin bulunduğu rengin lambası yanar (parlak ve ışımalı),
  diğerleri sönüktür. Altında renk kelimesi (KIRMIZI / SARI / YEŞİL) ve değer yazar. Renk tek başına
  bilgi taşımaz: lambanın konumu, kelime ve ekran okuyucu etiketi aynı şeyi söyler (§5.1).
- **Öğrenci Risk Görünümü:** büyük genel ışık ve risk skoru; yanında devamsızlık ("14 gün"), sınav
  ("ort. 62,5" ya da "VERİ YOK") ve veli görüşmesi ("3 görüşme") için üç küçük trafik ışığı; altında
  öneri metni ve "Bu bir öneridir; son karar öğretmenindir."
- **Öğretmen, veli ve müdür aynı görünümü görür (kullanıcı kararı).** §7'deki "veli yalnızca genel ışığı
  görür" kuralının yerini alır: veli de üç ışığı ve skoru görür. Bileşen paylaşılan Flutter paketi
  `packages/lumen_ui`'dadır (`TrafficLight`, `StudentRiskView`); mobil ve web aynı kodu kullanır.
  Müdürün öğrenci seçebilmesi için hub'da salt-okunur bir uç nokta gerekir; hub ham olayları değil,
  `riskInputsFromLog` ile hesaplanmış üç girdiyi verir (veri minimizasyonu, ADR-010). Bu iş hub
  alanındadır ve ayrı bir issue olarak açıldı.
- **Dönem tarihleri (güvenli varsayım):** MEB takvimi. 1. dönem 1 Eylül – 31 Ocak, 2. dönem 1 Şubat –
  30 Haziran. Yaz tatili (Temmuz–Ağustos) biten 2. döneme sayılır; tatilde açılan ekran son dönemin
  sonucunu gösterir. `termFor(gün)` core'dadır. Okul farklı tarih kullanıyorsa bu ileride hub ayarı
  olur.
- **"Geçen haftadan kopyala":** seçili günden 7 gün önceki kayıtlar ekrana yüklenir. O gün kaydı olmayan
  öğrencinin işareti değişmez. Kaydetmeden önce düzeltilebilir; yalnızca değişen işaretler yazılır.
- **Toplu yazma:** "Tümünü geldi" ve sınav notları tek işlemde yazılır (`recordEvents`): olaylar aynı
  yazıcıdan artan HLC alır, biri bile kurala uymazsa hiçbiri yazılmaz.
- **Sınav kimliği cihazda üretilir** (`exam-` + 8 rastgele onaltılık hane). Sınavın adı `exam_result`
  olayının isteğe bağlı `title` alanındadır. Var olan sınavın adı, tarihi ve en yüksek puanı sabittir;
  yalnızca notlar düzeltilir (düzeltme yeni olaydır, son yazılan kazanır).
- **Görüşme notunda hassas bilgi uyarısı:** not alanının altında "Sağlık, aile durumu gibi hassas bilgi
  yazmayın" yazar (§10).
- **Roster değişiklikleri çevrimiçi, kayıtlar çevrimdışı:** öğrenci/veli ekleme hub imzası gerektirir;
  yoklama, not, görüşme ve içerik çevrimdışı yazılır, eşitlemede hub'a gider. Hub'a bağlı değilken
  ekleme/çıkarma düğmeleri kapalıdır ve nedeni yazılır. Hub oturumu bitmişse istek hiç gönderilmez.
  Değişiklikten hemen sonra güncel imzalı roster indirilir.
- **Davet kodu yalnızca ekleme anında, büyük yazıyla gösterilir.** Hub kodun yalnızca özetini saklar;
  ekran kapanınca kod bir daha gösterilemez. Planlanan QR çizilmedi: aktivasyon ekranı kodu elle
  alır, 6 haneli bir kodun QR'ı işi kolaylaştırmaz. Süresi geçen kodu yenileme ve veli dili/iletişim
  tercihini değiştirme hub alanındadır (ayrı issue).
- **Veli rızası** (`consent` olayı) öğrenci/veli ekranında anahtarla verilir veya geri alınır,
  çevrimdışı çalışır; öğrenci profilinde son durum görünür. Kural: veli o öğrenciye bağlı olmalı,
  değer evet/hayır olmalı.
- **İçerik kuralları** (hub ve cihaz aynı kodu kullanır): ders notu ve ödevde `classId` roster'ın
  sınıfı olmalı, başlık boş olamaz, ödevin teslim tarihi gün biçiminde olmalı. Ders notundaki link
  yalnızca YouTube adresi olabilir (`youtu.be/<id>`, `youtube.com/watch?v=`, `shorts/`, `embed/`,
  `live/`, `playlist?list=`); başka site, kullanıcı adı/parola veya port içeren adres reddedilir.
  Link ekranda QR olarak da gösterilir (öğrenci kendi telefonuyla okutur); "Aç" telefonun
  tarayıcısında ya da YouTube uygulamasında açar.

## Sonuçlar
- Risk her ekranda aynı renk, aynı kelime ve aynı biçimle görünür; web ayrı bir çizim yazmaz.
- Veli de parametre ışıklarını görür. Bu, kendi çocuğu hakkında daha fazla bilgi demektir; yeni bir
  kişisel veri türü eklemez (üç parametre aynıdır, ADR-008).
- Dönem varsayımı yanlışsa devamsızlık dönem başından yanlış sayılır. Ayar hub'a taşınana kadar bu
  varsayım bu ADR'de yazılıdır.
- `TrafficLight` için piksel karşılaştırmalı (golden) test yerine lambaların anahtar, renk ve ışıma
  özellikleri denetlenir: golden görüntüler Windows ile CI'nin Linux'u arasında yazı tipi
  çiziminden dolayı farklılaşır.

## Değerlendirilen alternatifler
- **Yuvarlak tek renkli rozet:** daha az yer kaplar, ama kullanıcı gerçek trafik ışığı istedi; renk
  körlüğünde konum ipucu da kaybolur.
- **Veliye yalnızca genel ışık (§7):** kullanıcı veli, öğretmen ve müdürün aynı görünümü görmesini seçti.
- **Dönem tarihini öğretmenin girmesi:** her cihazda farklı değer riski; tek kaynak hub olmalı. O ayar
  gelene kadar sabit takvim daha güvenli.
