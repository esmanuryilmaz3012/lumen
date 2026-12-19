# ADR-015: Mobil yerel depolama ve çevrimdışı giriş

- **Durum:** Kabul edildi
- **Tarih:** 2026-12-19
- **İlgili spesifikasyon:** §3.1–3.3, §10, §12.1

## Bağlam
Mobil uygulama okulda internetsiz çalışır. Cihazda öğrenci verisi durur; telefon kaybolabilir veya
kopyalanabilir. Giriş çevrimdışı da mümkün olmalı, ama roster'da olmayan kişi hiçbir koşulda girememeli.

## Karar

### Şifreli veritabanı
- **SQLite3MultipleCiphers** (MIT lisanslı) kullanılır. `sqlite3` paketi (3.x) SQLite'ı derleme kancasıyla
  kendisi paketler; kök `pubspec.yaml`'daki `hooks.user_defines.sqlite3.source: sqlite3mc` şifreli derlemeyi seçer.
  Android, iOS ve masaüstünde aynı ikili kullanılır. Bu yüzden testler bilgisayarda gerçek şifreli veritabanıyla koşar.
- `sqlcipher_flutter_libs` seçilmedi: paketin desteği bitti (`0.7.0+eol`).
- Açılışta `pragma cipher` ile şifreli derlemenin gerçekten yüklendiği denetlenir. Dart, yerel kütüphane
  yüklenemezse sessizce sistemin şifresiz SQLite'ına düşebilir; o durumda veritabanı **açılmaz**.
- Anahtar: 32 rastgele bayt, `pragma hexkey` ile verilir. Yalnızca işletim sisteminin güvenli deposunda
  durur (`flutter_secure_storage`: Android Keystore, iOS Keychain `first_unlock_this_device`).
- Anahtar kaybolmuş ama dosya duruyorsa dosya okunamaz. Bu durumda eski dosya silinir, boş veritabanı açılır
  ve veriler hub'dan yeniden eşitlenir.
- Android'de `allowBackup="false"`: veri bulut yedeğine gitmez.
- Şema sürümleri `pragma user_version` ile yönetilir. Yeni sürüm yalnızca sona eklenir.

### Çevrimdışı giriş
- **Her girişte** yerelde saklı imzalı roster, eşleşmede sabitlenen hub anahtarıyla doğrulanır ve
  `VerifiedRoster.canSignIn` sorulur. İzin yoksa PIN sorulmadan giriş reddedilir.
- PIN 4–6 rakamdır. Cihazda yalnızca Argon2id özeti durur (19 MiB, 2 tur; hub ile aynı biçim).
  Özet hesabı arayüzü dondurmasın diye ayrı isolate'te yapılır.
- 5 hatalı PIN → 5 dakika kilit. Sayaç ve kilit şifreli veritabanındadır; uygulamayı kapatıp açmak kilidi kaldırmaz.
- **Öğretmen:** ilk giriş hub'a kullanıcı adı + şifre + PIN ile. Sınıf roster'ları çekilir ve doğrulanır.
  Sonraki girişler yalnızca PIN'le, çevrimdışı. Admin hesabı mobilde saklanmaz; yönetici ekranı
  her seferinde hub ile açılır (ADR-017).
- **Öğrenci/veli:** davet koduyla aktivasyon (ADR-007). Cihazda yalnızca kişinin roster kesiti ve olay
  kesiti durur (ADR-010).
- **SMS velisi** aktivasyon yapamaz.

### Belirteç süresi (kullanıcı kararı)
- Hub belirteci 30 gündür. **Bitişe 3 gün kala** uyarı gösterilir (varsayım).
- **Süre dolunca uygulama PIN ile çevrimdışı açılmaya devam eder.** Yalnızca hub eşitlemesi durur ve
  "yeniden giriş gerekli" uyarısı çıkar. Öğrenci/veli için yeniden giriş, öğretmenden yeni davet kodu almaktır.

### Roster'dan çıkarılma
- Eşitlemede hub 403 `not_in_roster` dönerse veya güncel roster artık izin vermiyorsa, o kişinin yerel
  hesabı, kesiti ve başka hesabın kullanmadığı roster'lar silinir (§3.2).
- Eski roster sürümü kabul edilmez (geri alma saldırısı); aynı sürüm yeniden yazılmaz.

### Hub eşleşmesi
- QR (veya elle adres + parmak izi) → CA düz HTTP'den indirilir → SHA-256 parmak izi karşılaştırılır →
  sonra yalnızca bu CA'ya güvenen HTTPS. Roster imza anahtarı `/hub-info`'dan bu kanalla alınır.
- İşletim sisteminin sertifika deposu kullanılmaz ve değiştirilmez.
- Düz HTTP yalnızca CA indirme içindir. Dart'ın `HttpClient`'ı ham soket kullandığı için Android'in
  `usesCleartextTraffic` politikası ve iOS ATS bu isteği etkilemez. Bu yüzden ayrı bir
  `network_security_config` gerekmedi; platform HTTP yığınları için düz HTTP kapalı kalır.
- Başka bir okulun hub'ına eşleşilirse, bu cihazdaki hesaplar yeni hub'ın anahtarıyla doğrulanamaz.
  Kullanıcıya sorulur ve onaylarsa silinir.
- QR tarayıcının (ML Kit) modeli uygulamayla birlikte gelir (`mobile_scanner` varsayılanı); internet gerekmez.

### Durum yönetimi
- `ChangeNotifier` + `Navigator`; Riverpod/go_router yok. Bağımlılık az, kod öğrenci ekibi için sade.
- Flutter 3.47'den beri Material ayrı pakettir: `material_ui` (flutter.dev).

## Sonuçlar
- Telefon kopyalansa bile veritabanı Keystore/Keychain anahtarı olmadan okunamaz.
- Roster'dan çıkarılan kişi, eski roster cihazda kalsa bile ilk eşitlemede verisini ve erişimini kaybeder.
- Hiç eşitlenmeyen cihazda çıkarılmış kişi eski roster'la girebilir. Bu, çevrimdışı çalışmanın bilinen
  sınırıdır; belirteç süresi (30 gün) ve öğretmenin cihazı eşitlemesi bunu sınırlar.
- iOS ayarları (Info.plist, Keychain) yazıldı ama bu adımda derlenmedi; iOS derlemesi Adım 12'de.
