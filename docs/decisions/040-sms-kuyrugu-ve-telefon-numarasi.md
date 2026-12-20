# ADR-040: Hub merkezli SMS kuyruğu ve veli telefon numarası

- **Durum:** Kabul edildi (kullanıcı kararları, 2026-12-20)
- **Tarih:** 2026-12-20
- **İlgili spesifikasyon:** §5.2, §6, §10, §16; ADR-006, ADR-010, ADR-013

## Bağlam
§6, SMS ile bilgilendirilen velilere hub kuyruğundan, okuldaki Android gateway üzerinden mesaj
gönderilmesini ister. Adım 1–5'te yalnızca core kuralları vardı (`SmsPolicy`, `buildRiskSms`,
`measureSms`). Telefon numarası hiçbir yerde tutulmuyordu. Kuyruğun nerede duracağı da belirsizdi.

## Karar

### Telefon numarası yalnızca hub'da (kullanıcı kararı)
- Numara hub'ın şifreli `state.enc` dosyasında, `contacts` alanında tutulur (`sınıf/kişi → E.164`).
- **Roster'a girmez.** Roster imzalıdır ve öğretmen, öğrenci ve veli cihazlarına dağılır. Numara
  orada olsaydı her cihaza yayılırdı (KVKK veri minimizasyonu, §10).
- Öğretmen ve web ekranları yalnızca maskeli hâlini görür (`+90 5** *** **67`). Numaranın tamamını
  yalnızca gateway, gönderim anında ve şifreli zarf içinde alır.
- Numara yalnızca veli kaydına girilir. Kişi roster'dan çıkınca numarası da silinir.
- Biçim: Türkiye yerel yazımları (`0532…`, `532…`) `+90…` biçimine çevrilir. Diğer ülkeler `+` veya
  `00` ile yazılır (`normalizePhone`, core `sms/sms_phone.dart`).

### Kuyruk hub merkezli (kullanıcı kararı)
- Kuyruk `state.enc` içindeki `smsQueue` alanında durur. Öğretmen hub API'si üzerinden taslak açar,
  onaylar, iptal eder ve yeniden dener. Bunun için hub'ın LAN'da olması gerekir; §16'daki
  "internet yok, hub LAN'da" koşulu bunu karşılar.
- Her onay denetim izi için sınıf günlüğüne ayrıca `sms_approval` olayı olarak yazılır. Bu olay
  öğrenci ve veli kesitine girmez (ADR-010).
- Core olay türleri değişmedi; E'nin alanına dokunulmadı.
- Ertelenen: öğretmen telefonunun hub yokken kuyruğa ekleyebilmesi (olay tabanlı kuyruk) Faz 1'de yok.

### Durum makinesi (`SmsPolicy`)
```
awaitingApproval ──onay──▶ pending ──gateway──▶ sent
       │                     │  ▲
     iptal                 hata │ yeniden dene
       ▼                     ▼  │
   cancelled ◀──durdur──  failed
```
- `pending` durumundaki mesaj, rıza geri çekilirse, veli roster'dan çıkarsa ya da numara silinirse
  `cancelled` olur. Nedeni `failureReason` alanında bir kod olarak tutulur
  (`consent_withdrawn`, `not_in_roster`, `no_phone`).
- Geçişler yalnızca `SmsPolicy` içinden yapılır; geçersiz geçiş `StateError` verir, hub bunu 409
  olarak döner.

### Rıza üç kez denetlenir
1. Taslak açılırken (`SmsPolicy.enqueue`). Rıza yoksa taslak açılmaz, `skipped` listesinde
   `no_consent` nedeniyle döner (§16).
2. Öğretmen onaylarken. Taslak açıldıktan sonra rıza geri çekilmiş olabilir; o durumda yanıt
   409 `no_consent` olur.
3. Gateway'e teslimden hemen önce (`SmsPolicy.mayDeliver`). Rıza onaydan sonra geri çekildiyse mesaj
   gönderilmez.

### Metin yalnızca Katman 1 şablonundan (varsayım: en güvenli seçenek)
- Mesaj `buildRiskSms` ile, velinin roster'daki dilinde üretilir. Girdiler: öğrenci adı, dönem içi
  devamsızlık günü, genel risk ışığı.
- **Serbest metin yoktur.** Öğretmen metni değiştiremez. Böylece sağlık, aile durumu veya ayrıntılı
  sosyal bilgi SMS'e giremez (§6). Yapay zeka taslağı (Adım 9) gelince de öğretmen onayı şartı sürer.
- Risk değeri sınıf günlüğünden core risk motoruyla hesaplanır. Mobil ve web aynı sonucu verir.
- Uzunluk bilgisi (`measureSms`) yanıtta döner. Çok parçalı mesajda arayüz uyarı gösterir, mesaj
  engellenmez (ADR-006).

### Varsayılan dönem (varsayım)
İstekte `term` verilmezse Türkiye okul takvimi kullanılır: 1. dönem 1 Eylül – 31 Ocak, 2. dönem
1 Şubat – 31 Ağustos (yaz tatili 2. dönemin sonuna sayılır). İstemci `{start, end}` ile değiştirebilir.

### Yetki
- Kuyruk ve numara uçları yalnızca sınıfın öğretmenine açıktır. **Admin öğrenci verisini görmediği
  için SMS'i ve numaraları da görmez** (ADR-014).
- Aynı veli ve öğrenci için onay bekleyen ikinci taslak açılmaz (`already_queued`).

## Sonuçlar
- Telefon numarası, eşitleme yanıtlarında, roster'da ve kesitlerde yer almaz (testle denetlenir).
- Hub bozulursa kuyruk ve numaralar hub ile birlikte gider. Yedek hub (§16) Ş-3'te ele alınacak;
  numaraların yedek hub'a nasıl taşınacağı orada kararlaştırılır.
- Eski `state.enc` dosyaları yeni alanlar boş olarak açılır.

## Değerlendirilen alternatifler
- **Numara roster'da (`RosterMember.phone`):** Her öğretmen cihazına ve velinin kendi kesitine yayılırdı.
  Ayrıca E'nin alanına girer. Kullanıcı istemedi.
- **Olay tabanlı kuyruk (`sms_request`, `sms_status` olayları):** Hub yokken de kuyruğa ekleme
  sağlardı. Ancak core olay modelini değiştirir, iki taraf onayı gerektirir ve işi büyütür.
  Kullanıcı hub merkezli seçeneği seçti.
