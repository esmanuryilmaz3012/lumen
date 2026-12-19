# ADR-010: Öğrenci ve veli cihazlarında süzülmüş kesit (KVKK)

- **Durum:** Kabul edildi (kullanıcı kararı, 2026-12-19)
- **Tarih:** 2026-12-19
- **İlgili spesifikasyon:** §2.3, §10

## Bağlam
§2.3 her cihazın sınıfın tam olay günlüğünü tutmasını istiyor; §10 ise KVKK veri minimizasyonunu
zorunlu kılıyor. Öğrenci telefonunda tüm sınıfın notları ve devamsızlığı bulunması bu ilkeyle çelişir.

## Karar
- **Tam günlüğü yalnızca hub ve öğretmen cihazları tutar.**
- Öğrenci cihazı: yalnızca kendi `studentId`'sine ait olaylar + sınıf geneli içerik (ders notu, ödev).
- Veli cihazı: yalnızca bağlı olduğu öğrenci(ler)in olayları + sınıf geneli içerik.
- Veli görüşme olayları kesite risk hesabı için girer, ancak **serbest metin alanları çıkarılır** (`redact`).
- SMS onayı, roster değişikliği ve öğretmen iç kayıtları kesite girmez.
- Roster kesiti yalnızca kişinin kendisini, bağlı kişileri ve öğretmenleri içerir; hub tarafından ayrıca imzalanır.
- **Yedek hub yalnızca bir öğretmen cihazından atanabilir.**

## Sonuçlar
- Öğrenci/veli cihazındaki risk sonucu, öğretmen cihazındakiyle aynıdır (aynı girdiler kesitte bulunur).
- Kesit üretimi `core` içindedir (`projectForMember`), hub ve öğretmen cihazı aynı kodu kullanır.

## İmzalı kesit biçimi (Adım 4, 2026-12-19)
- Olay kesiti `MemberSlice` olarak taşınır:
  `{kind: "lumen.member-slice.v1", classId, personId, rosterVersion, issuedAt, events}`.
- Hub kesiti roster ile **aynı Ed25519 anahtarıyla**, kanonik JSON üzerinden imzalar (`SignedSlice`).
  `kind` alanı imzalanan baytların içindedir; bu yüzden bir roster imzası kesit olarak, bir kesit
  imzası roster olarak kullanılamaz.
- Cihaz kesiti `RosterVerifier.verifySlice` ile doğrular. Denetimler: anahtar kimliği, imza, aynı sınıf,
  `rosterVersion` doğrulanmış roster sürümüyle aynı, kişi roster'da var.
- Kesit `projectForMember` ile üretilir; hub ve (Adım 6'dan sonra) öğretmen cihazı aynı kodu kullanır.
