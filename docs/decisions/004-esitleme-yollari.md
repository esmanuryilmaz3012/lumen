# ADR-004: Eşitleme yolları: LAN, QR, dosya (Nearby kullanılmaz)

- **Durum:** Kabul edildi
- **Tarih:** 2026-12-19
- **İlgili spesifikasyon:** §2.2

## Bağlam
Ağ altyapısı okuldan okula değişir; bazı sınıflarda hiç ağ yoktur. iOS ve Android arasında ortak çalışan
bir eşler arası radyo API'si yoktur (Google Nearby iOS'ta sınırlı, web'de yok).

## Karar
1. **LAN + Hub:** HTTPS; keşif mDNS, olmazsa QR (adres, port, sertifika parmak izi).
2. **Animasyonlu QR:** şifreli olay paketi parçalara bölünür; her parça sıra numarası ve CRC taşır.
3. **`.lumen` dosyası:** Argon2id + AES-GCM; USB, paylaşım menüsü veya Bluetooth (OS paylaşımı) ile.

Üç yol da `packages/core` birleştirme kodunu kullanır. Nearby Connections kullanılmaz: iOS/web eşliği yok.

## Sonuçlar
- Taşıma katmanı yalnızca bayt taşır; anlam ve çakışma kuralları tek yerdedir.
- LAN yolunun ayrıntıları, şifreli zarf ve mDNS güven modeli: ADR-016.
- Her eşitlemeden sonra "Son eşitleme: <tarih> (<yol>)" gösterilir (i18n anahtarı `sync.last`).
