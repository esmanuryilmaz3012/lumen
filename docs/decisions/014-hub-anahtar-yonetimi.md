# ADR-014: Hub anahtar yönetimi ve öğretmen girişi

- **Durum:** Kabul edildi
- **Tarih:** 2026-12-19
- **İlgili spesifikasyon:** §2.4, §3.3

## Bağlam
Hub dört sır tutar: roster imza anahtarı (Ed25519), CA ve TLS özel anahtarları (ECDSA P-256) ve veriyi
şifreleyen anahtar. Bunlar diskte düz duramaz. Kilit açma yöntemi kullanıcıya soruldu.

## Karar
- **Kullanıcı kararı: hub her açılışta parola ister; parola diskte saklanmaz.**
- `keystore.json`: parola → **Argon2id** (m = 19 MiB, t = 2, p = 1; OWASP'ın en düşük önerisi) →
  AES-256-GCM. Parametreler ve tuz dosyada durur.
- Veriyi parolanın kendisi değil, depodaki ayrı bir **veri anahtarı (DEK)** şifreler. Parola değişince
  yalnızca `keystore.json` yeniden şifrelenir.
- Anahtar deposu parolası en az 12 karakterdir. **Unutulursa veri kurtarılamaz**; kurulum bunu söyler.
- `LUMEN_HUB_PASSPHRASE` ortam değişkeni **yalnızca geliştirme ve CI** içindir; kullanılırsa hub uyarı yazar.
- **Öğretmen ve admin girişi (§3.3):** kullanıcı adı + şifre + PIN.
  - Şifre ve PIN, parametreleriyle birlikte Argon2id özeti olarak saklanır.
  - **5 ardışık hatalı deneme → 5 dakika kilit** (varsayım). Kilit yeniden başlatmada sürer.
    Var olmayan kullanıcıda da aynı hesap yapılır; yanıt süresinden hesap varlığı anlaşılmaz.
  - Oturum belirteci 32 rastgele bayttır, **30 gün** geçerlidir. Diskte yalnızca DEK ile HMAC-SHA256 özeti durur.
  - Şifre en az 8 karakter, PIN 4–6 rakam (varsayım).
- **Davet kodu** (öğrenci/veli eklenince): 6 rakam, tek kullanımlık, **7 gün** geçerli (varsayım).
  Diskte HMAC özeti durur; kod yalnızca ekleme yanıtında bir kez görünür. SMS ile bilgilendirilen veliye
  kod üretilmez. Aktivasyon Adım 4'te.
- **Admin öğrenci verisini görmez:** roster ve olay uç noktaları yalnızca sınıfın öğretmenine açıktır (KVKK).

## Değerlendirilen alternatifler
- İşletim sisteminin anahtar zinciri (DPAPI, Keychain, libsecret): her işletim sistemi için ayrı kod;
  bilgisayar çalınırsa oturum açık kullanıcıyla birlikte veri de açılır.
- Parolayı diskte saklayıp otomatik açılış: elektrik kesintisinden sonra kendiliğinden açılır ama diskteki
  şifreleme anlamını yitirir. Kullanıcı istemedi.

## Sonuçlar
- Elektrik kesintisi veya yeniden başlatmadan sonra hub, biri parolayı girene kadar kapalı kalır.
  Bu sürede öğretmen cihazları çevrimdışı çalışmaya devam eder (ADR-002).
