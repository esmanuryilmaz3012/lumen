# ADR-034: Web'de yapay zekâ çıktılarının kaynak etiketiyle gösterimi

- **Durum:** Kabul edildi
- **Tarih:** 2026-12-20
- **İlgili kararlar:** ADR-005 (katmanlar), ADR-040 (SMS yalnızca şablondan), ADR-043 (Katman 1 ve hub modeli)

## Bağlam
Ş'nin hub'ı beş yapay zekâ görevi sunar (`POST /classes/{id}/ai`, `GET /ai/status`). Her çıktı kaynağını
(`AiSource`) taşır. Öğretmen masaüstünün bu çıktıları kaynağıyla ve "öneridir" notuyla göstermesi gerekir.

## Karar (kullanıcı onayıyla)
- **Beş görevin hepsi** web'dedir:
  - Öğrenci penceresinde: sınav analizi, devamsızlık kontrol listesi, veli bilgilendirme taslağı.
  - Sınıf ekranının "Yapay zekâ" sekmesinde: ders notunun sade açıklaması ve çeviri, ayrıca hub
    modelinin durumu (açık, kapalı, hazır değil).
- **Kaynak etiketi her kartta** görünür: "Kaynak: şablon" ya da "Kaynak: hub modeli" (`ai.source.*`),
  simgesiyle. Altında çıktının kendi notu ("Bu bir öneridir; öğretmen doğrulamalıdır.", çeviride
  "Çevrildi / Çevrilmedi").
- **Dil:** veli taslağı velinin dilinde (roster'daki `language`), öğretmenin okuduğu analizler ekran
  dilinde. Ders notu açıklamasında dil, çeviride hedef dil öğretmence seçilir. Metin, çıktının dilinin
  yönüyle (Arapça sağdan sola) gösterilir.
- **Veli taslağı yalnızca gösterilir ve kopyalanır.** SMS kuyruğuna girmez (ADR-040: SMS metni yalnızca
  şablondan). Onaylı çıktıyı veliye taşıyacak olay türü E'nin issue'sundadır (#17); gelince eklenir.
- **Saklama yok:** çıktı ne hub'da ne tarayıcıda saklanır; pencere kapanınca gider.
- Görevler hub'da çalışır; hub kapalıyken açık hata gösterilir. Hub, yalnızca kendine ulaşmış kayıtları
  görür: tarayıcıda bekleyen (eşitlenmemiş) kayıtlar analize girmez; eşitlemeden sonra girer.

## Sonuçlar
- Model kapalı da olsa (varsayılan) öğretmen her görevde şablon çıktısı görür.
- Katman 2b/3 geldiğinde yalnızca yeni kaynak etiketleri görünür; ekran değişmez.
