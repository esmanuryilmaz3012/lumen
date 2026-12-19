# apps/mobile — Flutter (Android, iOS)

Lumen mobil uygulaması. Tüm iş kuralları `packages/core` içindedir; bu uygulama arayüz,
yerel depolama ve hub bağlantısıdır.

## Şu an (Adım 4)
- **Şifreli yerel veritabanı:** SQLite3MultipleCiphers; anahtar Android Keystore / iOS Keychain'de (ADR-015).
- **Ana ekran (§3.1):** Öğretmen / Öğrenci / Veli kartları, "Okul kurulumu (Hub)", "Eşitle", ağ durumu.
- **Genel dil butonu** her ekranın üst çubuğunda (tr, ar, en). Arapça'da düzen sağdan sola.
- **Hub eşleşmesi:** QR tarama veya adres + parmak izi; yalnızca okul CA'sına güvenen HTTPS (ADR-009).
- **Roster tabanlı giriş:** her girişte imzalı roster doğrulanır; roster'da olmayan kişi çevrimdışı da giremez (ADR-007).
- **Öğretmen:** ilk giriş hub'a şifre + PIN; sonra çevrimdışı yalnızca PIN.
- **Öğrenci/veli:** davet kodu + yeni PIN + KVKK aydınlatma metni; cihazda yalnızca kendi kesiti (ADR-010).
- **Çevrimdışı PIN:** Argon2id özeti, 5 hata → 5 dk kilit (kalıcı).
- **Belirteç:** 3 gün kala uyarı; süre dolunca PIN ile açılır, eşitleme durur.
- **Eşitle:** roster ve kesitleri yeniler; roster'dan çıkarılan kişinin yerel verisi silinir.
  Olay eşitlemesi Adım 5'te.

Rol ekranları şimdilik geçicidir: öğretmen ekranları Adım 6, öğrenci/veli ekranları Adım 10.

## Kod
```
lib/main.dart                 veritabanını açar, uygulamayı başlatır
lib/src/app.dart              MaterialApp, dil → Locale (ar → RTL)
lib/src/app_controller.dart   uygulama durumu (ChangeNotifier)
lib/src/storage/              şifreli veritabanı, anahtar deposu, tipli erişim
lib/src/hub/                  eşleşme (CA + parmak izi), sabitlenmiş CA'lı API istemcisi
lib/src/auth/                 PIN özeti ve kilidi, roster tabanlı giriş, eşitleme
lib/src/ui/                   ekranlar
```

## Testler
```bash
flutter test
```
Testler gerçek şifreli SQLite ve gerçek hub (`apps/hub`, geçici klasörde) ile çalışır;
sahte (mock) hub kullanılmaz. Windows'ta repoyu kısa bir yola klonlayın (bkz. `scripts/setup.md`).
