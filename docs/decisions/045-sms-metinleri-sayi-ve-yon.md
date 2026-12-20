# ADR-045: SMS ve YZ metinlerinde sayı biçimi, Arapça SMS'te yön işareti

- **Durum:** Kabul edildi
- **Tarih:** 2026-12-20
- **İlgili spesifikasyon:** §6 (SMS, 70 karakter uyarısı), §8 (dil desteği)
- **İlgili kararlar:** ADR-040 (SMS kuyruğu), ADR-041 (gateway), ADR-043 (YZ katmanları)

## Bağlam
Ş-3'ün ikinci kısmı: SMS ve YZ metinleri tr/ar/en olarak tamamlanacak, 70 karakter uyarısı Arapçada
denetlenecekti. İncelemede üç sorun bulundu:

1. **Sayılar dilbilgisine uymuyordu.**
   - İngilizcede "1 days absent" çıkıyordu.
   - Arapçada sayıya göre biçim değişir (1 يوم، 2 يومان، 3–10 أيام، 11–99 يومًا), ama her yerde "يومًا"
     yazılıyordu.
2. **Arapça SMS görünmez karakterler taşıyordu.** `translate()` sağdan sola dillerde parametreleri
   FSI/PDI (U+2068/U+2069) ile yalıtıyor.
   - Bu karakterler 2013'te Unicode 6.3 ile geldi. Eski tuşlu telefonlar bunları tanımayıp kutu (□)
     gösterebilir; velilerin önemli bir kısmının böyle telefon kullanması beklenir.
   - Risk SMS'inde bu karakterler 8 UTF-16 birimi ediyor.
3. **Gateway hata nedeni ham kod olarak görünüyordu:** "Gönderilemedi (no_service)".

## Karar

### Sayıya göre metin
- `countKey(base, n, dil)`, CLDR kurallarına göre bir kategori seçer:
  - tr: her zaman `other`;
  - en: 1 → `one`, diğerleri `other`;
  - ar: 1 `one`, 2 `two`, n%100 3–10 `few`, n%100 11–99 `many`, diğerleri (0, 100, 101…) `other`.
- Her sayılı ifade beş anahtarla (`.one/.two/.few/.many/.other`) **üç dilde de** yazılır. Dilin ayırmadığı
  biçimler aynı metni taşır.
  - Gerekçe: i18n testi (`i18n_test.dart`, E) her anahtarın üç dilde olmasını ve yer tutucuların aynı
    olmasını istiyor.
- Aynı nedenle Arapça biçimler de `{n}` taşır: "1 يوم", "2 يومان".
  - En doğal Arapça "يوم واحد" ve "يومان" (sayısız) olurdu. Rakam bırakmak SMS'te okunurluğu artırır ve
    testle uyumludur.
- İlk ifadeler:
  - `sms.count.days.*`: risk SMS'i, `ai.absence.summary`, `ai.guardian.draft`;
  - `ai.count.exams.*`: `ai.exam.average`.

### Risk SMS'i
- Yeni şablon `sms.risk.message` (`keys_sms_ai.dart`); devamsızlık `{absence}` olarak gelir.
  `keys.dart`'taki eski `sms.template.risk` artık kullanılmıyor. Dosya E'nin olduğu için silinmedi; E'ye
  bildirildi.
- Arapça SMS'te FSI/PDI **konmaz**. Her parametreden sonra tek bir RLM (U+200F) konur. Kararı kullanıcı
  verdi (2026-12-20).
  - RLM Unicode 1.1'den beri var; eski telefonlar da tanır.
  - Latin harfli bir addan (ör. "Ayşe") sonra gelen iki nokta ve parantez yerinde kalır.
  - Mesaj, FSI/PDI'ye göre 4 birim kısalır.
- Uygulama ekranları değişmez: `translate()` ve YZ metinleri FSI/PDI kullanmaya devam eder.

### 70 karakter
- Arapça ve Türkçe risk SMS'i her zaman UCS-2'dir ve 2 parça tutar (testteki ad, gün ve ışık
  örneklerinde 96–117 birim).
  - Spesifikasyondaki örnek metin de 70 karakterden uzundur; şart, uyarının gösterilmesidir.
  - `measureSms` RLM'yi de bir birim sayar. Testler Arapça ve Türkçe için `needsWarning`'in doğru
    olduğunu doğrular.
- İngilizce mesaj, ASCII bir adla tek parça GSM-7'dir. Türkçe harfli bir ad, İngilizce mesajı da UCS-2'ye
  çevirir.
- Gateway çok parçalı mesajı `sendMultipartTextMessage` ile tek SMS gibi gönderir.

### Gateway hata nedenleri
- `sms.failed.<kod>` metinleri eklendi: `generic_failure`, `no_service`, `radio_off`, `null_pdu`,
  `timeout`. Bilinmeyen kod `sms.failed.other` ile parantez içinde gösterilir.
- Kodu metne çevirmek için `smsFailureKey(kod)` kullanılır.
- Eski `sms.failed.reason` geriye uyum için kalıyor.

## Bilinen sınırlar
- Arapça metinler, anadili Arapça olan biri tarafından gözden geçirilmedi. Faz 1 demosundan önce bir
  anadil okuması önerilir.
- `keys.dart`'taki `sms.lengthWarning` ("{segments} أجزاء") 2 parça için Arapçada yanlış biçimde
  ("جزأين" olmalı). Dosya E'nin olduğu için E'ye bildirildi.
- Kürtçe (Kurmanji) henüz dil listesinde yok. Eklendiğinde `countKey`'e Kürtçe kuralı (CLDR: `one`/`other`)
  da eklenmeli.
