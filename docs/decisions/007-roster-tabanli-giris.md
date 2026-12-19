# ADR-007: Roster tabanlı giriş ve davet kodları

- **Durum:** Kabul edildi
- **Tarih:** 2026-12-19
- **İlgili spesifikasyon:** §3

## Karar
- Hub her sınıf için **Ed25519 ile imzalı** bir roster tutar: öğretmen, öğrenci, veli kayıtları; her
  kaydın rolü, dili, iletişim tercihi (`app` / `sms`) ve velinin bağlı olduğu öğrenciler.
- İmza, roster'ın **kanonik JSON**'u (anahtarlar sıralı, boşluksuz) üzerinden alınır; böylece her
  platform aynı baytları imzalar ve doğrular.
- Roster bir **sürüm numarası** taşır. Cihaz yalnızca daha yüksek sürümü kabul eder (geri alma saldırısına karşı).
- **Roster'da olmayan kişi giriş yapamaz.** `core` bunu tür düzeyinde zorlar: giriş kontrolü
  (`VerifiedRoster.canSignIn`) yalnızca imzası doğrulanmış `VerifiedRoster` nesnesinde vardır ve bu
  nesne yalnızca `RosterVerifier` tarafından üretilebilir.
- Roster'dan çıkarılan kişi, yeni sürüm eşitlendiğinde erişimini kaybeder.
- SMS ile bilgilendirilen veli roster'dadır ama `contactMode: sms` olduğu için giriş yapamaz.
- Davet kodu 6 hanelidir, tek kullanımlıktır; aktivasyon hub veya QR gerektirir (Adım 3–4).
- Yanlış PIN denemelerinde 5 dakika kilit; erişim belirteci 30 gün (Adım 4).

## Sonuçlar
- Öğrenci/veli cihazlarına hub, yalnızca ilgili üyeleri içeren ve ayrıca imzalanmış bir roster kesiti verir (ADR-010).
