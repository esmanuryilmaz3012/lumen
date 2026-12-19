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

## Adım 4 uygulaması (2026-12-19)
- **Aktivasyon:** `POST /api/v1/activate {code, deviceId}` herkese açıktır. Başarılı olursa
  üye belirteci, kişinin **imzalı roster kesiti** ve **imzalı olay kesiti** (ADR-010) döner.
  Kişi yeni PIN'ini cihazda belirler; PIN hub'a gitmez, yalnızca Argon2id özeti cihazda durur.
- **Davet kodları tüm hub'da tekildir** (sınıf bağımsız): kişi kodu girerken sınıfını bilmez.
  Hub kodun kendisini değil `HMAC(DEK, "invite|kod")` özetini saklar; aktif bir davetle çakışırsa yeni kod çekilir.
- **Kaba kuvvet sınırları** (varsayım; planda "dakikada 30" yazıyordu, daha güvenli olan seçildi):
  - IP başına 5 hatalı deneme → 5 dakika kilit.
  - **Tüm hub için 24 saatte en fazla 50 hatalı deneme.** Dolunca aktivasyon kapanır ve hub konsola uyarı yazar.
  - Neden: 6 haneli kodda dakika başına 30 deneme haftada ≈ 300 000 tahmine izin verirdi ve
    aktif bir kodu neredeyse kesin bulurdu. Günlük 50 ile en kötü durumda haftada ≈ 350 tahmin olur;
    50 aktif davette başarı olasılığı ≈ %1,75.
  - Sayaçlar bellektedir; hub yeniden başlayınca sıfırlanır. Hub açılışı parola gerektirdiği için
    saldırgan bunu tetikleyemez.
- **Üye oturumları:** Oturum ya bir hub hesabına ya da bir roster üyesine aittir. Üye belirteci yalnızca
  `/me/*` uç noktalarını açar; hesap belirteci `/me/*`'yi açmaz.
- **Her üye isteğinde roster yeniden denetlenir.** Kişi çıkarılmışsa yanıt **403 `not_in_roster`** olur.
  Oturum bilerek silinmez: sinyal her istekte tekrarlanır. Cihaz yanıtı bir kez kaçırsa da bir sonraki
  eşitlemede yine öğrenir ve yerel veriyi siler. (İlk tasarımda oturum hemen siliniyordu; cihaz 401
  alıp "süre doldu" sanıyor ve veriyi silmiyordu. Uçtan uca test bunu yakaladı.)
- **Eşleşme QR'ı** hub'ın kendi terminalinde çizilir (`serve`, `pairing`), düz HTTP sayfasında değil (ADR-009).
- **Ertelenen:** Hub'a erişmeden QR ile aktivasyon, QR aktarımına ve öğretmen ekranlarına bağlı
  olduğu için Adım 5–6'ya bırakıldı.
