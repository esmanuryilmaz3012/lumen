# ADR-012: Dil kapsamı ve genel dil butonu

- **Durum:** Kabul edildi (kullanıcı kararı, 2026-12-19)
- **Tarih:** 2026-12-19
- **İlgili spesifikasyon:** §3.1, §4, §6, §8, §11.11

## Karar
- Faz 1 dilleri: **Türkçe (varsayılan), Arapça (sağdan sola), İngilizce.**
- **Kürtçe (Kurmanji) kaldırılmıştır.** Bu, §3.1, §4 Katman 1, §6, §8 ve §11.11'den sapmadır.
- **Genel dil butonu:** yalnızca ana ekranda değil, mobil ve web'de her ekranın üst çubuğunda bulunur.
  Seçim cihazda saklanır ve anında uygulanır; Arapça'da arayüz sağdan sola döner.
- Dil listesi tek yerdedir: `packages/core/lib/src/i18n/locales.dart` (kod, kendi dilindeki ad, RTL).
  Listede her dil kendi adıyla görünür, böylece yanlış dile geçen kullanıcı geri dönebilir.
- Eksik çeviri Türkçeye, o da yoksa anahtarın kendisine düşer; ekran boş kalmaz.
- Veli kaydındaki dil alanı SMS ve veli ekranı dilini belirler.

## Sonuçlar
- Flutter'ın hazır yerelleştirmeleri (tr, ar, en) yeterlidir; özel delegate gerekmez.
- Kürtçe ileride tablolara bir sütun ve `supportedLocales`'a bir kayıt eklenerek geri getirilebilir.
