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
  Zarf biçimi ve anahtar türetme: ADR-016.
- **Yerel veritabanı:** mobilde SQLCipher; **web'de SQLCipher yoktur**, IndexedDB + WebCrypto AES-GCM kullanılır.

## Sonuçlar
- HTTPS bir cihazda kurulamazsa web'in çevrimdışı modu o cihazda devre dışı kalır ve arayüz bunu açıkça söyler.

## Uygulama notları (Adım 3)
- **Kendi X.509 üreticimiz** (`apps/hub/lib/src/pki/`): `basic_utils` 5.8.2 SAN'daki IP adreslerini
  DNS adı olarak kodluyor ve Authority Key Identifier eklemiyor. Telefonlar hub'a IP ile bağlandığı için
  bu HTTPS'i bozar. Üretici `pointycastle` (ECDSA P-256, RFC 6979 deterministik imza) ve küçük bir DER
  kodlayıcı üzerine kuruludur. Doğruluğu testte gerçek bir TLS el sıkışmasıyla (yalnızca bizim CA'ya güvenen
  istemci) ve varsa `openssl verify -verify_ip` ile kanıtlanır.
- **Süreler:** CA 10 yıl (`pathLen 0`); sunucu sertifikası **397 gün**. Apple'ın kullanıcının eklediği
  CA'lar için koyduğu 825 gün sınırının ve tarayıcıların 398 gün sınırının altındadır. Hub her açılışta
  sertifikayı kontrol eder; 30 günden az kaldıysa veya LAN IP'leri değiştiyse yeniden düzenler.
  CA değişmediği için cihazlarda bir şey yapmak gerekmez.
- **SAN:** `127.0.0.1`, tüm LAN IPv4'leri, `localhost`, `lumen-hub.local`.
- **İlk adım düz HTTP:** cihaz CA'ya henüz güvenmediği için CA sertifikası ayrı bir düz HTTP portundan
  (varsayılan 8080) sunulur: `/`, `/ca.pem`, `/ca.crt`. Bu port **API sunmaz**. İndirilen sertifikanın
  doğruluğunu QR'daki SHA-256 parmak izi sağlar; ortadaki bir saldırgan sahte CA verirse parmak izi tutmaz.
- **Eşleşme QR'ı** (`lumen_hub pairing`): adres, CA indirme adresi, parmak izi. Sanal makine, WSL ve VPN
  bağdaştırıcıları birincil adres seçilmez. Tahmin yanlışsa `--advertise <ip>` kullanılır.
- **İptal denetimi:** okul içi CA'da CRL/OCSP yoktur. Windows `curl` (schannel) bu yüzden
  `--ssl-no-revoke` ister; tarayıcılar ve Dart/Flutter istemcileri kullanıcı CA'sında bunu sorun etmez.
