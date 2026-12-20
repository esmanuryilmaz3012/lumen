# ADR-046: YZ notunu onaylayan, gönderen öğretmen olmalı

- **Durum:** Kabul edildi
- **Tarih:** 2026-12-20
- **Bilgisayar:** Ş
- **İlgili:** #33, ADR-020 (onaylı YZ notu), ADR-016 (LAN eşitlemesi, QR/`.lumen` aktarımı), ADR-044 (yedek hub)

## Bağlam
`ai_note` olayı, öğretmenin düzenleyip onayladığı yapay zekâ çıktısını öğrenciye ve veliye taşır (ADR-020). Olayın `data.approvedBy` alanı onaylayan öğretmenin kişi id'sidir.

Core kuralı (`aiNoteProblem`) yalnızca bu kişinin roster'da öğretmen olduğunu denetleyebilir; kural oturumu bilmez. Bu yüzden bir öğretmen, aynı sınıfın başka bir öğretmeni adına "onaylandı" notu yazabilirdi. #33'te E bu denetimi hub'dan istedi.

E denetimi yalnızca `POST /classes/{id}/events` için önerdi. İncelemede iki şey çıktı:
- Telefon ve web bu ucu kullanmıyor; öğretmen cihazları olayları `POST /sync` ile gönderiyor.
- `/sync`, QR ve `.lumen` ile başka öğretmenlerden aktarılan olayları da taşıyor. Alan cihaz bunları kendi bekleyen olayları gibi saklayıp gönderiyor. Bu olaylarda `approvedBy` doğal olarak gönderenden farklıdır.

## Karar
Denetim (`HubService.approverProblem`) "cihaza göre" uygulanır. Kullanıcı bu seçeneği seçti.

| Yol | Denetim |
|---|---|
| `POST /classes/{id}/events` | Her `ai_note` için `approvedBy` = isteği gönderen hesap. Tutmazsa **400** ve hiçbir olay yazılmaz; ucun "hepsi ya da hiçbiri" davranışı korunur. |
| `POST /sync` | Yalnızca gönderen cihazın ürettiği notlarda, yani `event.deviceId == request.deviceId` olanlarda. Tutmayan not yalnızca kendisi reddedilir (`rejected`); diğer olaylar eklenir. Başka cihaz kimliğiyle gelen, yani aktarılmış notlar denetlenmez. |
| `POST /classes/{id}/recovery/events` | Denetlenmez. Cihaz, başka öğretmenlerin onayladığı notlar dahil eski günlüğünün tamamını geri verir (ADR-044). |

Öğretmenin roster kişi id'si hesap id'siyle aynıdır: `createClass` ve `addTeacherToClass`, `RosterMember(id: account.id)` yazar. Telefon da notu `approvedBy: account.id` ile üretir.

## Sonuçlar
- Telefonla normal kullanımda bir öğretmen başka bir öğretmen adına not yazamaz: kendi cihazının ürettiği not hub'da reddedilir.
- Aktarılan notlar reddedilmez. Bu yol bozulmaz ve alan cihaz meşru notu silmez.
- **Bilinen sınır:** olaylar tek tek imzalı değildir. Cihaz kimliğini bilerek değiştiren biri, notu "aktarılmış" gibi gösterip denetimi atlatabilir. Bunu kapatmanın yolu olayları üreten cihazın anahtarıyla imzalamaktır (ADR-016 cihaz sertifikaları). Bu ayrı ve daha büyük bir değişikliktir; şimdilik yapılmadı.
- Diğer `ai_note` alanları (görev, kaynak, dil, hedef kitle, metin) core kuralıyla denetlenmeye devam eder.
