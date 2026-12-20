# ADR-019: Öğrenci ve veli ekranları, Katman 1 açıklamalar ve kaynak etiketi

- **Durum:** Kabul edildi
- **Tarih:** 2026-12-20
- **İlgili spesifikasyon:** §4, §5.3, §5.4, §7, §10, ADR-010, ADR-018

## Bağlam
Adım 10 öğrenci ve veli ekranlarını getirir. §7 öğrenciye ve veliye yalnızca genel ışık ve kısa
açıklama gösterilmesini söyler. ADR-018'de kullanıcı veli için öğretmenle aynı tam görünümü seçti;
öğrenci o kararın dışında kalmıştı. §4 her YZ çıktısında kaynak etiketi ister ve öğretmen onayı
olmadan öğrenciye veya veliye YZ çıktısı gösterilmesini yasaklar. YZ katmanları (Ş-2) henüz yoktur.

## Karar
- **Öğrenci sade görünüm görür (kullanıcı kararı).** Tek büyük trafik ışığı, renk kelimesi ve en
  önemli kısa açıklama; skor ve üç parametre ışığı yoktur. Büyük yazı ve ikonlar kullanılır (§5.3).
- **Veli tam görünüm görür (ADR-018).** Öğretmenle aynı `StudentRiskView`; ayrıca devamsızlık analizi
  (dönem günü, kalan hak, iki haftalık eğilim, devamsız günler) ve sınav sonuçları (puan, en yüksek
  puan, yüzde). Birden çok bağlı öğrencisi olan veli üstten seçer. Veli yalnızca roster'da bağlı
  olduğu öğrencileri görür; kesit zaten başka öğrencinin olayını taşımaz (ADR-010).
- **Kalan hak:** `30 − dönem devamsızlığı`, sıfırın altına düşmez (§7).
- **Ödevler öğrenciye de gösterilir (varsayım).** §5.3 ödevleri saymaz, ama sınıf geneli içerik
  kesitte zaten vardır ve öğrencinin işine yarar.
- **Veri güncelliği:** ekranın üstünde "Bilgiler şu tarihe kadar günceldir" yazar. Tarih, hub'ın
  kesiti imzaladığı andır (cihazın son eşitleme saati değil): ekrandaki her şey o andaki durumdur.
  Kesit yoksa uyarı gösterilir (§5.4).
- **Katman 1 açıklamalar** (`packages/core/lib/src/member/explanations.dart`): devamsızlık analizi
  ve sınav özeti, sabit kurallar ve i18n şablonlarıyla üretilir. Model değildir; aynı girdi her
  cihazda aynı metni verir. Yalnızca sayıları anlatır: sağlık, aile durumu ya da kesin neden
  çıkarımı yapmaz (§4, §10). Sınavda "belirgin değişim" eşiği 10 puandır (risk trend kuralıyla aynı).
- **Kaynak etiketi her açıklamada gösterilir:** Ş'nin `AiSource` türü (şablon, hub modeli, cihaz
  modeli, bulut; `ai.source.*` metinleri) ve `SourceLabel` bileşeni (`packages/lumen_ui`). Web de
  aynı bileşeni kullanabilir.
- **YZ onayı:** Bu adımda öğrenci ve veliye yalnızca Katman 1 şablon çıktısı gider. Model çıktısı
  (Katman 2a/2b) için ne olay türü ne hub API'si vardır; bu yüzden hiçbir model çıktısı öğrenci veya
  veliye ulaşamaz. Ş-2 model çıktısını getirdiğinde öğretmen onayı akışı (onay olayı, onaylı
  çıktının kesite girmesi, kaynak etiketi) birlikte tasarlanır.
- Öğrenci ve veli ekranları çevrimdışı çalışır; veri cihazdaki doğrulanmış kesitten okunur.

## Sonuçlar
- Işık her cihazda aynı kodla hesaplanır (`riskInputsFromLog`, `evaluateStudent`); testler öğretmen,
  öğrenci ve veli cihazında aynı sonucu doğrular.
- Ders notu kartı ve ödev satırı öğretmen, öğrenci ve veli ekranlarında ortaktır.
- Ş-2 geldiğinde Katman 1 açıklamaları onun şablonlarıyla değiştirilebilir; ekran yalnızca metni ve
  kaynağı alır.

## Ek: Öğretmenin mobil SMS ekranı (E-2b)
- Sınıf ekranındaki "Veliye SMS" düğmesi SMS ekranını açar. Kuyruk ve veli numaraları hub'dadır
  (ADR-040); ekran yalnızca hub'a bağlıyken çalışır, değilse nedenini yazar ve düğmeleri kapatır.
- **Taslak:** öğretmen öğrencileri seçer; sarı ve kırmızı ışıklılar seçili gelir. Metin hub'ın risk
  şablonundan gelir, öğretmen değiştiremez. Hazırlanamayanlar nedeniyle listelenir (rıza yok, numara
  yok, SMS velisi yok, zaten bekliyor).
- **Onay:** "Onayla ve gönder" önce mesajın tam metnini, maskeli numarayı, uzunluk bilgisini ve
  "Onaylamadığınız hiçbir mesaj gönderilmez" notunu gösterir. Onay bekleyen mesaj iptal edilebilir;
  hata alan mesaj yeniden denenebilir.
- **Uzunluk (§6):** karakter ve parça sayısı her mesajda yazar; birden çok parçaysa uyarı gösterilir.
  Hesap core'daki `measureSms`'tir (hub ile aynı).
- **Veli numarası** aynı ekrandadır, yalnızca SMS ile bilgilendirilen veliler için. Plan numarayı
  "Öğrenciler ve veliler" ekranına koyuyordu; numaralar yalnızca hub'da olduğu için kuyrukla aynı
  çevrimiçi ekrana alındı, böylece o ekran çevrimdışı çalışmaya devam eder. Numara cihazda
  saklanmaz; cihaz yalnızca hub'ın döndürdüğü maskeyi gösterir. Biçim cihazda da denetlenir;
  geçersiz numara hub'a gönderilmez.
- iOS'ta `sms:` bağlantısıyla elle gönderme (§6) iOS derlemesiyle birlikte ele alınacak.
- **SMS uzunluk metni (#24):** karakter ve parça sayısı `countKey` ile dile uygun biçimlenir
  (`sms.length.chars.*`, `sms.length.parts.*`; ADR-045): Arapçada 2 için ikil, 3–10 için çoğul,
  11–99 için tekil-mansup, 100+ için tekil. Kullanılmayan `sms.template.risk` silindi; risk SMS'i
  Ş'nin `sms.risk.message` şablonundan gelir.
