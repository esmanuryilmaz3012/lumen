# ADR-043: Yapay zeka Katman 1 şablonları ve Katman 2a hub modeli

- **Durum:** Kabul edildi
- **Tarih:** 2026-12-20
- **İlgili spesifikasyon:** §4, §8, §10, Adım 9
- **İlgili kararlar:** ADR-005 (katmanlar), ADR-010 (KVKK kesitleri), ADR-012 (diller)

## Bağlam
ADR-005 her yapay zeka görevinin model olmadan da çalışmasını ister. Faz 1'de tek model katmanı hub'daki
yerel modeldir (Katman 2a). Modele gidecek verinin kimliksizleştirilmesi, çıktının şemayla
doğrulanması ve sağlık ya da aile çıkarımının engellenmesi gerekir.

## Karar

### Görevler ve Katman 1 (`packages/core/lib/src/ai/`)
| Görev | Olgular | Katman 1 çıktısı |
|---|---|---|
| `examAnalysis` | dönem sınavları (yüzde), ortalama, eğilim (son sınav − öncekilerin ortalaması, ±5 puan) | eğilim, en yüksek ve en düşük sınav, sabit listeden öneri kodları, veliye sade cümle |
| `absenceChecklist` | dönem devamsızlığı, son/önceki iki hafta, haftanın günlerine dağılım | örüntü kodları (`rising`, `monday_cluster`, `friday_cluster`, `consecutive_days`, `near_limit`) ve olası nedenler |
| `guardianDraft` | risk ışığı, devamsızlık, sınav ortalaması, görüşme sayısı | veli bilgilendirme taslağı |
| `lessonExplain` | ders notu | özgün metin, "sade açıklama hazırlanamadı" notuyla |
| `translate` | metin, hedef dil | özgün metin, **"Çevrilmedi"** etiketiyle (§8) |

- Olası nedenler **sabit bir listedir**: ulaşım, ekonomik, dijital erişim, mevsimlik iş, okul ortamı ve
  arkadaş ilişkileri, diğer. Sağlık ve aile kodu yoktur. Model de yalnızca bu listeden seçebilir: şemada
  `enum` vardır.
- Her çıktıda "Bu bir öneridir; öğretmen doğrulamalıdır." notu ve kaynak etiketi bulunur (`AiSource`,
  `ai.source.*`).
- Sayılar (gün, ortalama) her zaman olgulardan gelir. Model yalnızca metin yazar ve sabit listeden kod
  seçer; sayı uyduramaz.
- Metinler `keys_sms_ai.dart`'ta üç dildedir (tr/ar/en). Ş-3 bu metinleri gözden geçirecek.

### Kimliksizleştirme (`Pseudonymizer`)
- Roster'daki her ad `[STUDENT-n]`, `[GUARDIAN-n]` ya da `[TEACHER-n]` koduyla değiştirilir. Tam ad, ad ve
  soyad ayrı ayrı aranır; büyük-küçük harf farkı gözetilmez. Kelimenin içindeki parça değişmez
  ("Alişan").
- E-posta `[EMAIL]`, 11 haneli TC kimlik numarası `[ID]`, telefon `[PHONE]` ile değiştirilir.
- Kişi id'leri istemlere hiç konmaz.
- Model çıktısındaki kodlar hub'da gerçek adlara geri çevrilir. Roster'da olmayan bir kod (model uydurduysa)
  bulunursa çıktı atılır.

### Şema ve yasak içerik
- Görev başına JSON şeması (`aiSchemaFor`) Ollama'nın `format` alanına verilir ve dönen JSON core'daki
  küçük bir doğrulayıcıyla yeniden denetlenir: tip, zorunlu alan, ek alan yasağı, enum, uzunluk, dizi
  boyu.
- Çıktıdaki metinler tr/ar/en sağlık ve aile terimleri listesiyle taranır (`forbiddenTerms`). Arapça
  terimler bitişik yazılan ekler yüzünden her konumda aranır. Bir terim bulunursa çıktı atılır ve şablon
  döner.
- Ders notu ve çeviride öğretmenin kendi metninde zaten geçen terim serbesttir; model yalnızca yeni bir
  terim ekleyemez.
- İstemler modele öneri dili kullanmasını, kesin yargıda bulunmamasını ve sağlık ile aile durumundan söz
  etmemesini açıkça söyler. Asıl güvence istem değil, doğrulamadır.

### Katman 2a: hub'da Ollama (`apps/hub/lib/src/ai/`)
- **Ollama seçildi.** Yerel bir HTTP arayüzü (`/api/chat`) sunar, Windows, macOS ve Linux'ta tek
  kurulumla çalışır ve JSON şemasıyla çıktı ister (`format`).
- llama.cpp'yi doğrudan gömmek yerel derleme ya da FFI gerektirirdi. Okulda kurulumu zorlaştırırdı.
- **Varsayılan kapalı.** Katman 2a yalnızca `serve --ai-model <ad>` ile açılır. Türkçe ve Arapça kalitesi
  ölçülmeden açılmaz (ADR-005).
- Önerilen model `gemma3:4b`'dir. `gemma3:1b` Türkçe ve Arapça için zayıf kaldığından eski yer tutucudaki
  1b bırakıldı. `scripts/download-model.*` bu modeli Ollama ile çeker; repoya hiçbir şey yazılmaz.
- Model adresi **loopback olmak zorundadır** (`127.0.0.1`, `::1`, `localhost`). Kimliksizleştirilmiş veri
  bile okul bilgisayarından çıkmaz.
- Bağlantı hatası, 60 saniyelik zaman aşımı, bozuk JSON, şema dışı, yasak terim içeren ya da uydurma kod
  taşıyan çıktı: hepsi sessizce şablona düşer. Öğretmen her durumda bir sonuç görür.
- Uç noktalar `POST /classes/{id}/ai` (yalnızca sınıfın öğretmeni) ve `GET /ai/status`'tur.

### Saklama ve onay
- Yapay zeka çıktısı hub'da **saklanmaz**, olay günlüğüne yazılmaz ve hub konsoluna basılmaz. Yalnızca
  isteyen öğretmenin cihazına döner.
- Öğretmenin onayladığı çıktıyı öğrenciye veya veliye taşıyacak olay türü ve kesit kuralları E'nin
  alanındadır (`events/event.dart`). Bunun için E'ye issue açıldı. O gelene kadar çıktı öğretmende kalır.

## Varsayımlar (kullanıcı yanıtı gelmedi, en güvenli seçenek alındı)
- Bu geliştirme bilgisayarına Ollama ya da model **kurulmadı**. Katman 2a sahte bir Ollama sunucusuyla test
  edildi (`apps/hub/test/ai_test.dart`).
- **Gerçek model kalitesi ölçülmedi.** Türkçe ve Arapça çıktının ölçümü, kullanıcı Ollama kurulumuna izin
  verdiğinde yapılacak. O zamana kadar Katman 2a varsayılan olarak kapalı kalır.

## Sonuçlar
- Model olmadan da beş görevin hepsi üç dilde çıktı verir.
- Yasak terim listesi bilinçli olarak geniş tutuldu. Yanlış pozitif yalnızca şablona düşmek demektir;
  zararı küçüktür.
- Katman 2b (cihaz içi) ve Katman 3 (bulut) Faz 2'dedir. Aynı `AiPrompt`, şema ve `acceptModelOutput`
  yolu onlar için de kullanılabilir.
