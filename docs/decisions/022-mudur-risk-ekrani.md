# ADR-022: Müdürün sınıf risk ekranı (mobil)

- **Durum:** Kabul edildi
- **Tarih:** 2026-12-20
- **İlgili spesifikasyon:** §3.3 (okul yöneticisi), §5 (Öğrenci Risk Durumu)
- **İlgili kararlar:** ADR-010 (KVKK), ADR-017 (müdür ekranı mobilde), ADR-018 (tek risk görünümü), ADR-042 (hub uçları, Ş)

## Bağlam
ADR-042'de hub müdür için iki salt-okunur uç açtı:
- `GET /api/v1/admin/classes`: ad ve öğrenci sayısı;
- `GET /api/v1/admin/classes/<id>/risk`: dönem, tarih ve öğrenci başına yalnızca üç parametrenin girdileri.

Mobil yönetici ekranında bu veriyi gösteren bir yer yoktu.

## Karar
- **Yer:** Yönetici ekranına "Sınıfların risk durumu" bölümü eklendi. Sınıfa dokununca öğrenciler en riskli
  olandan başlayarak listelenir. Öğrenciye dokununca öğretmenin ve velinin gördüğü `StudentRiskView` açılır.
- **Hesap cihazda:** Hub ışık göndermez, girdi gönderir. Telefon `evaluateStudent` ile varsayılan `RiskConfig`'i
  kullanarak hesaplar; sıralama `sortByRisk` ile yapılır. Bu yardımcı core'da `evaluateClass` ile ortaktır.
  Böylece öğretmen ve müdür aynı sırayı ve aynı ışıkları görür.
- **Yalnızca çevrimiçi, saklama yok:** Ekran her açılışta ve "Yeniden dene" ile hub'dan çeker. Veri yalnızca
  ekranın belleğinde durur; yerel veritabanına ve dosyaya yazılmaz. Bu, en az veri ilkesine uyar (ADR-010).
- **Müdürün gördüğü:** Öğrenci adı, genel ışık, gerekçeler ve üç parametrenin özeti.
  - Ham yoklama ve sınav kayıtları, veli ve iletişim bilgisi gelmez.
  - Yönetici ekranının açıklama metni buna göre güncellendi.
- **Hatalar:** 401 ve 403 "oturum sona erdi" olarak gösterilir; bu durumda yeniden deneme düğmesi yoktur.
  Ulaşılamayan hub için "Yeniden dene" gösterilir.

## Sonuçlar
- Risk motorunda yapılan bir değişiklik müdür ekranına da kendiliğinden yansır; ayrı bir kod yolu yoktur.
- Hub'da dönem ayarı eklenirse (şu an `termFor`) ekran yanıttaki `term` alanını gösterdiği için değişmez.
