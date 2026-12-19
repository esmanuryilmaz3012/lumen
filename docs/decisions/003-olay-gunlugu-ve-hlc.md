# ADR-003: Olay günlüğü ve HLC ile çakışma çözümü

- **Durum:** Kabul edildi
- **Tarih:** 2026-12-19
- **İlgili spesifikasyon:** §2.3

## Bağlam
Cihazlar uzun süre çevrimdışı çalışır ve saatleri kayabilir. Eşitleme sırası öngörülemez.

## Karar
- Her değişiklik bir olaydır: `id`, `deviceId`, `hlc`, `type`, `data`. Olaylar **yalnızca eklenir**;
  silme de bir `delete` olayıdır (hedef olay id'si).
- **Hibrit Mantıksal Saat (HLC):** (fiziksel ms, sayaç, düğüm). Yerel olayda `tick`, uzak olay
  alındığında `receive` uygulanır. Böylece nedensellik korunur, saat kayması sıralamayı bozmaz.
- **Birleştirme küme birleşimidir** (id'ye göre): değişmeli, birleşmeli, idempotent. Aynı id'ye
  farklı içerik gelirse bu bir hata olarak raporlanır (sessizce üzerine yazılmaz).
- **Yoklama:** aynı (öğrenci, tarih) için en büyük (HLC, cihaz id) kazanır. Kaybeden olay günlükte kalır.
- **Not, görüşme, SMS kayıtları:** birleşir; hiçbiri kaybolmaz.
- **Sınav notu:** aynı (öğrenci, sınav) için yoklamayla aynı kural uygulanır (düzeltme senaryosu).

## Kullanıcı kararıyla daraltma
§2.3'teki "her cihaz sınıfın tam olay günlüğünü tutar" ifadesi **öğretmen cihazları ve hub** ile
sınırlandırılmıştır. Öğrenci ve veli cihazları süzülmüş kesit alır. Ayrıntı: ADR-010.

## Sonuçlar
- Görünümler (yoklama, ortalama, risk) her zaman günlükten yeniden hesaplanabilir; denetim izi bedavadır.
- Günlük sınırsız büyür; Faz 2'de anlık görüntü (snapshot) + sıkıştırma gerekebilir.
