# ADR-009: Yerel CA ve HTTPS (web PWA için zorunlu)

- **Durum:** Kabul edildi (uygulama Adım 3)
- **Tarih:** 2026-12-19
- **İlgili spesifikasyon:** §2.4

## Bağlam
Service worker yalnızca güvenli bağlamda (HTTPS veya localhost) çalışır. Hub, LAN'da IP adresiyle
erişildiği için genel bir sertifika alamaz.

## Karar
- Hub ilk kurulumda bir **yerel CA** üretir. **CA ve TLS sertifikaları ECDSA P-256** kullanır, çünkü
  tarayıcılar Ed25519 TLS sertifikalarını desteklemez. **Roster imzası için ayrı bir Ed25519** anahtarı kullanılır.
- Sunucu sertifikası hub'ın LAN IP'lerini ve `lumen-hub.local` adını SAN olarak içerir.
- CA sertifikası ilk eşleşmede QR ile cihaza yüklenir. **iOS:** profil kurulumu + *Ayarlar → Genel →
  Hakkında → Sertifika Güven Ayarları*'nda tam güven açılmalıdır; bu adım kullanıcı belgesinde anlatılır.
- Anahtarlar hub'da parolayla türetilmiş anahtarla (Argon2id) şifreli saklanır; repoya girmez.
- Cihaz–hub yükleri ayrıca X25519 + AES-GCM ile şifrelenir (QR ve dosya yolları aynı paket biçimini kullanır).
- **Yerel veritabanı:** mobilde SQLCipher; **web'de SQLCipher yoktur**, IndexedDB + WebCrypto AES-GCM kullanılır.

## Sonuçlar
- HTTPS bir cihazda kurulamazsa web'in çevrimdışı modu o cihazda devre dışı kalır ve arayüz bunu açıkça söyler.
