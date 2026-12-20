# ADR-020: Onaylanan yapay zeka çıktısı (`ai_note`)

- **Durum:** Kabul edildi
- **Tarih:** 2026-12-20
- **İlgili spesifikasyon:** §4, §5.3, §5.4, §10, Adım 10
- **İlgili kararlar:** ADR-005, ADR-010 (KVKK kesiti), ADR-019, ADR-043 (Katman 1 ve hub modeli)
- **İlgili issue:** #17 (Ş → E)

## Bağlam
Hub yapay zeka çıktısını yalnızca üretir; saklamaz ve günlüğe yazmaz (ADR-043). Spesifikasyona göre
öğretmen onayı olmayan çıktı öğrenciye veya veliye gösterilmez. Onaylanan çıktıyı taşıyacak bir olay türü ve
kesit kuralı gerekiyordu.

## Karar

### Olay
- `ai_note` olayının alanları:
  - `studentId`, `task`, `source` (`AiSource`), `locale`, `text`, `approvedBy`;
  - `audience`: `guardian` ya da `student_guardian`.
- Öğretmen hub'ın metnini onaydan önce düzenleyebilir. Olaya yalnızca onaylanan son metin yazılır.
- Olay öğretmen cihazında yazılır, çevrimdışı da çalışır ve eşitlemeyle hub'a gider. Hub YZ çıktısını yine
  saklamaz; sakladığı şey öğretmenin onayladığı metindir.

### Kurallar (`aiNoteProblem`, hub ve cihaz ortak)
- **Devamsızlık kontrol listesi taşınamaz.** Yalnızca öğretmene yönelik bir öneri listesidir (§4, ADR-005).
- Veli bilgilendirme taslağı yalnızca `guardian` hedefli olabilir.
- `approvedBy` roster'da öğretmen olmalı. Kaynak, dil (tr/ar/en) ve hedef kitle geçerli olmalı.
- Metin boş olamaz ve en fazla 4000 karakterdir.
- **Metin sağlık ve aile terimleri listesiyle taranır** (`forbiddenTermIn`, ADR-043).
  - Öğretmen metni düzenleyebildiği için asıl güvence budur.
  - Mobil ekran olayı yazmadan önce aynı denetimi yapar ve öğretmene hangi ifadenin sorun olduğunu söyler.
  - Kurala uymayan not günlüğe hiç girmez, bu yüzden eşitlemeyi bozamaz.

### Kesit (ADR-010)
- `ai_note` yalnızca kendi öğrencisinin kesitine girer.
- Veli her notu görür. Öğrenci yalnızca `student_guardian` hedefli notu görür.
- Başka öğrencinin velisi notu hiç almaz.
- Geri alma bir `delete` olayıdır ve kesite girer; not bir sonraki eşitlemede cihazlardan kalkar.

### Ekranlar
- **Öğretmen:** öğrenci profili → "YZ önerisi".
  - Görevler: sınav analizi, devamsızlık kontrol listesi, veli taslağı.
  - Not dili varsayılan olarak velinin roster'daki dilidir.
  - Sonuç kaynak etiketi ve "öğretmen doğrulamalı" notuyla gösterilir.
  - Sınav analizinde öğretmene özel özet ve öneriler yalnızca öğretmende kalır. Paylaşılacak metin,
    sınav analizinde veliye yönelik özet, taslakta taslak metnidir.
  - Onay penceresi metni ve hedef kitleyi tekrar gösterir. Paylaşılan notlar geri alınabilir.
- **Öğrenci ve veli:** "Öğretmeninizden notlar" bölümünde metin, "Öğretmen onayladı" ibaresi, tarih ve kaynak
  etiketi gösterilir. Bölüm kesitten okunduğu için çevrimdışı çalışır.

## Varsayımlar (en güvenli seçenek)
- **Hedef kitle:** Issue notun öğrenciye ve veliye gitmesini istiyordu. Veri minimizasyonu için hedef kitle
  alanı eklendi: veliye yazılmış taslak öğrenciye gitmez, sınav analizinde öğretmen seçer.
- **Öğretmenin kendi metni de taranır.** "Doktor" konulu bir ders gibi yanlış pozitifte öğretmen ifadeyi
  değiştirir. Sağlık veya aile bilgisinin veliye yazılı gitmesinden daha küçük bir zarardır (§10).
- **Ekran yalnızca hub'la çalışır.** Katman 1 şablonu öğretmen cihazında da üretilebilirdi, ama tek bir yol
  (hub) seçildi. Hub'a ulaşılamazken üretim düğmesi kapalıdır. Paylaşılmış notlar ve geri alma çevrimdışı
  çalışır.

## Kapsam dışı
- **`lessonExplain` ve `translate`:** sınıf geneli ders notlarıyla ilgili; ayrı bir iş.
- **Oturumdaki öğretmen denetimi:** hub'da `approvedBy`'nin isteği gönderen öğretmenle aynı olması core
  kuralıyla denetlenemez, çünkü kural oturumu bilmez. Bunun için Ş'ye issue açıldı.
