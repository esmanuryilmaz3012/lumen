# ADR-042: Müdür risk görünümü, davet yenileme ve veli bilgisi güncelleme

- **Durum:** Kabul edildi
- **Tarih:** 2026-12-20
- **İlgili:** issue #8, issue #9, ADR-010, ADR-012, ADR-014, ADR-018

## Bağlam
ADR-018 ile müdürün de öğretmenle aynı trafik ışığı görünümünü görmesine karar verildi. Ancak admin
hesabı sınıf verisini okuyamıyordu, çünkü bütün sınıf uç noktaları `requireTeacherOf` ile korunuyor.
Öğretmen ekranları (E-1b) için de iki eksik vardı: kaybolan ya da süresi geçen davet kodunu yenilemek,
velinin dilini ve iletişim tercihini değiştirmek.

## Karar
- **Müdüre yalnızca risk girdileri gider.** `GET /admin/classes/{id}/risk` her öğrenci için yalnızca
  `studentId`, `displayName` ve üç parametrenin girdilerini (`RiskInputs`) döner.
  - Girdiler core'daki `riskInputsFromLog` ile hesaplanır. Işık ve skor istemcide aynı motorla
    üretilir.
  - Ham olaylar (görüşme notları dahil), veli adı, veli dili ve iletişim bilgisi dönmez (KVKK veri
    minimizasyonu, ADR-010).
  - `GET /admin/classes` yalnızca sınıf adını ve öğrenci sayısını verir.
- **Dönem:** `termFor(dayOf(şimdi))` kullanılır (core, ADR-018). `asOf` bugündür. İkisi de yanıtta yer
  alır, böylece istemci hangi dönemin hesaplandığını gösterebilir.
- **Davet yenileme:** `POST /classes/{id}/members/{kişi}/invite`.
  - Kişinin açık davetleri silinir ve 7 günlük yeni kod üretilir (ADR-014). Roster değişmez.
  - SMS tercihli veliye ve öğretmene kod üretilmez.
- **Varsayım: kod yenilemek mevcut oturumları kapatmaz.** Issue bunu istemiyor, ayrıca aynı veli birden
  çok cihaz kullanabilir. Kayıp cihaz için kişi roster'dan çıkarılıp yeniden eklenebilir; çıkarılan
  kişinin oturumu her istekte 403 `not_in_roster` alır.
- **Veli güncelleme:** `PATCH /classes/{id}/members/{kişi}`.
  - Yalnızca veliler için ve yalnızca `language` ile `contactMode` alanları değişir. Başka alan gelirse
    400 döner.
  - Değişiklik varsa roster yeni sürümle imzalanır ve `roster_change` olayı yazılır. Değişiklik yoksa
    sürüm artmaz.
  - **SMS'e geçiş:** açık davetler geçersiz olur, çünkü SMS velisi giriş yapmaz.
  - **Uygulamaya geçiş:** kod otomatik üretilmez; öğretmen yenileme uç noktasını kullanır.
  - SMS kuyruğu (ADR-040/041) teslimden önce `contactMode`'u yeniden denetler. Bu yüzden uygulamaya geçen
    velinin bekleyen SMS'i gönderilmez.

## Sonuçlar
- Müdür ekranı (E-2) için ham veri gerekmez; KVKK sınırı korunur.
- Kayıp cihazın oturumunu kapatmak için bugün tek yol kişiyi roster'dan çıkarmaktır. Ayrı bir
  "oturumları kapat" ucu gerekirse ileride eklenir.
