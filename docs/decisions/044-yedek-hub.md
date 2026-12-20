# ADR-044: Yedek hub ve veri kaybı olmadan kurtarma

- **Durum:** Kabul edildi
- **Tarih:** 2026-12-20
- **İlgili spesifikasyon:** §2.3, §16 ("Hub bozulduğunda başka bir cihaz yedek hub olarak atanabilir ve veri kaybolmaz")
- **İlgili kararlar:** ADR-013 (hub veri deposu), ADR-014 (anahtar yönetimi), ADR-016 (eşitleme)

## Bağlam
Hub tüm verinin ana kaynağıdır. Bozulduğunda iki şey gerekir: başka bir cihaz hub olabilmeli ve veri
kaybolmamalı. Kodda bunu engelleyen iki nokta vardı:

1. **Gönderilmiş olaylar yeniden gönderilmiyor.** Telefon, hub'ın kabul ettiği olayları "gönderildi"
   olarak işaretler (`markSent`) ve bir daha yollamaz. Hub eski bir yedekten açılırsa, yedekten sonraki
   olaylar hub'a hiçbir zaman dönmez.
2. **Roster sürümü geri gidiyor.** Yedekteki roster sürümü telefonlardakinden düşük olur. Telefonlar eski
   sürümü reddeder (`RosterVerifier`: `version <= current`), sonraki roster değişikliklerini de
   alamaz.

## Karar

### Yedek hub başka bir bilgisayardır
Kullanıcı kararıyla (2026-12-20), yedek hub bir öğretmen telefonu değil **başka bir bilgisayardır**.
Telefonun içine sunucu gömmek Faz 1 için çok büyük bir iş olurdu ve büyük kısmı E'nin alanında kalırdı.

### Sürekli şifreli yedek
- `serve --backup-dir <klasör>`: hub açılışta, her durum kaydında ve her olay eklemesinde 30 sn bekleyen
  birleştirmeli (debounce) bir yedek alır; kapanırken de bir kez alır.
- Kopya tutarlı olmalı. Bunun için her olay deposu ve durum deposu kendi yazma kuyruğunda bekleyerek
  kopyalanır (`snapshotTo`).
- Yedek önce `.lumen-hub-backup.tmp` olarak yazılır, sonra yeniden adlandırılır. Son yedek
  `lumen-hub-backup/`, bir öncekisi `lumen-hub-backup-prev/` olarak tutulur.
- `backup.json` manifesti hubId'yi, tarihi ve her dosyanın SHA-256 özetini içerir.
- Yedeğe giren dosyalar: `keystore.json`, `hub.json`, `state.enc`, `pki/ca.pem` ve `events/*`.
  - Hepsi zaten şifrelidir ya da gizli değildir; **yedek hub parolası olmadan açılamaz**.
  - `pki/server.*` yedeklenmez: yeni bilgisayarın IP'leri için yeniden üretilir.
- Yedek yazılamazsa (USB çıkarıldıysa) hub durmaz; uyarı yazar ve bir sonraki değişiklikte yeniden dener.
- `backup --to <klasör>`: hub kapalıyken tek seferlik yedek alır. Önce parolayla açılabildiği denetlenir.

### Geri yükleme
`restore --from <klasör>`:
- Hedef veri klasörü boş olmalıdır; kurulu bir hub'ın üzerine yazılmaz.
- Manifest, zorunlu dosyalar, yol güvenliği (yalnızca bilinen adlar ve `events/<sınıf>.log|head`) ve
  özetler doğrulanır.
- Hub aynı parolayla açılarak denetlenir. Parola yanlışsa kopyalananlar silinir.
- Hub **aynı hubId, CA, roster imza anahtarı ve eşitleme anahtarıyla** açılır. Cihazlar yeniden eşleşmez;
  yalnızca yeni adresi öğrenmeleri gerekir (mDNS ya da `pairing` QR'ı).
- Duruma bir **kurtarma dönemi** yazılır: `recovery: {epoch, startedAt}`.
  - Dönem 30 gün ya da admin `POST /admin/recovery/end` diyene kadar sürer.
  - `/hub-info` bu sürede `restoreEpoch` döner.

### Cihazlardan geri toplama
Çözüm, core'daki eşitleme mesajını (E'nin dosyası) değiştirmez. Hub kendi uç noktalarını ekler:
- **`POST /classes/{id}/recovery/roster`**: cihazın son imzalı roster'ı gönderilir.
  - İmza hub'ın kendi anahtarıyla doğrulanır.
  - Sürüm büyükse roster **olduğu gibi** benimsenir. Yeniden imzalanmaz: imza zaten hub'ındır.
  - Sonraki değişiklik bu sürümün bir fazlasıyla imzalanır; telefonlar artık reddetmez.
- **`POST /classes/{id}/recovery/events`**: cihazın tüm günlüğü sayfa sayfa gönderilir.
  - Her olay ayrı değerlendirilir.
  - Var olan olay `duplicate` sayılır; aynı id farklı içerik reddedilir.
  - Cihaz olayı güncel roster'a göre `clientEventProblem` kurallarından geçmelidir.
  - Hub kimliğiyle (cihaz id = hubId) gelen olay yalnızca hub'ın kendi yazdığı türlerdense kabul edilir:
    `roster_change`, `sms_approval`.

### Güvenlik sınırları
- Kurtarma uçları yalnızca kurtarma döneminde açıktır; dönem dışında 409 `not_in_recovery` döner.
- Uçları yalnızca sınıfın öğretmeni kullanabilir.
- Roster ancak hub'ın kendi imzasıyla kabul edilir. Bir öğretmen roster uyduramaz; en fazla hub'ın
  daha önce imzaladığı bir sürümü geri getirebilir.
- Hub kimliği taklidiyle yalnızca iki tür gelebilir. Bu türler öğrenci verisi taşımaz ya da zaten öğretmen
  onayının kaydıdır.

### İstemci tarafı E'de
Telefonun `restoreEpoch` değişince yapacakları E'nin alanındadır (mobil eşitleme) ve E'ye issue olarak
açıldı:
1. son imzalı roster'ı göndermek;
2. tüm günlüğü sayfa sayfa göndermek;
3. reddedilenleri silmeden göstermek;
4. `hubSeq`'i 0 yapıp dönemi kaydetmek.

## Bilinen sınırlar
- Yedekten sonra açılan öğretmen hesapları ve sınıflar, üye oturumları ve davet kodları geri gelmez.
  Hesap ve sınıf admin tarafından yeniden açılır; öğretmen daveti yeniler. Sürekli yedek bu pencereyi
  yaklaşık 30 sn'ye indirir.
- Sınıf yedekten sonra açıldıysa o sınıfın olayları kurtarma uçlarına gönderilemez (404). Sınıf yeniden
  açılırsa yeni id alır.
- **İki hub aynı kimlikle çalıştırılmamalıdır.** `restore` bunu açıkça yazar; teknik olarak
  engellenmez.
- SMS kuyruğu ve gateway eşleşmeleri durum dosyasında olduğundan yedeğin anındaki hâlindedir.
  Gateway yeniden eşleşmeyebilir; bu durumda konsoldaki `gateway` komutuyla yeniden eşleştirilir.
- Yedek ayrıca bir kez daha şifrelenmez. Gerekçe: içeriği zaten hub parolasıyla korunan dosyalardan
  oluşur.

## Sonuçlar
- §16 kabul ölçütü hub tarafında testle doğrulandı (`apps/hub/test/backup_test.dart`, uçtan uca
  senaryo): yedekten sonra eklenen öğrenci ve olaylar, cihaz gönderimiyle yedek hub'da eksiksiz yer
  alıyor. Sonraki roster cihazın doğrulayıcısından geçiyor.
- Gerçek telefonla uçtan uca deneme, E'nin istemci adımı gelince yapılacak.
