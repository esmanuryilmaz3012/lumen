# Kabul listesi (§16)

Spesifikasyonun §16 bölümündeki her kabul kriteri için: nasıl doğrulandığı, hangi platformda, sonuç ve tarih.

- **Otomatik** testler CI'da her PR'da çalışır (`.github/workflows/ci.yml`).
- Hub ile konuşan testler gerçek hub'ı süreç içinde başlatır, internete çıkmaz.
- **Elle** denemelerin adımları aşağıda, [Elle denemeler](#elle-denemeler) bölümünde.

Sonuç işaretleri: ✅ geçti · ⏳ bekliyor · 🔶 kısmen (açıklamada) · ❌ kaldı.

Son güncelleme: 2026-12-20 (Ş).

## Özet

| # | Kriter | Doğrulama | Platform | Sonuç | Tarih |
|---|---|---|---|---|---|
| 1 | Uçak modunda (internet yok, hub LAN'da): giriş, yoklama, not, risk hesabı, ders notu okuma ve SMS kuyruğuna ekleme çalışır | Elle: [E1](#e1-uçak-modu). Otomatik destek: mobil ve web testleri gerçek hub'la ağsız çalışır | Android, web, hub | ⏳ elle | — |
| 2 | Roster'da olmayan öğrenci veya veli hiçbir platformda giriş yapamaz | Otomatik, ayrıntı aşağıda | core (Android/iOS), web, hub | ✅ | 2026-12-20 |
| 3 | Silinen kişi bir sonraki eşitlemede erişimini kaybeder | Otomatik | core, hub | ✅ | 2026-12-20 |
| 4 | Aynı olay seti Android, iOS ve web'de aynı risk sonucunu üretir | Otomatik: aynı vektör dosyası Dart VM'de ve tarayıcıda (JS + wasm) | core (VM = Android/iOS kodu), web (JS, wasm) | ✅ | 2026-12-20 |
| 5 | İki cihazda farklı yoklama değiştirilip QR veya `.lumen` ile birleştirildiğinde çakışma kuralı uygulanır ve hiçbir kayıt kaybolmaz | Otomatik | core, Android | ✅ | 2026-12-20 |
| 6 | Hub bozulduğunda başka bir cihaz yedek hub olarak atanabilir ve veri kaybolmaz | Otomatik (gerçek hub + mobil istemci) ve elle: [E3](#e3-yedek-hub-gerçek-cihaz) | hub, Android | 🔶 otomatik ✅, elle ⏳ | 2026-12-20 |
| 7 | Öğretmen onayı olmadan hiçbir SMS gönderilmez | Otomatik | core, hub, gateway | ✅ | 2026-12-20 |
| 8 | Veli rızası olmayan öğrenci için SMS kuyruğuna girilemez | Otomatik | core, hub | ✅ | 2026-12-20 |
| 9 | Gemini veya başka bir API anahtarı hiçbir istemci build'inde bulunmaz | Otomatik: kaynak taraması ve derleme çıktısı taraması | Android (2 APK), web | ✅ | 2026-12-20 |
| 10 | Hub internete çıkmadan da tüm Faz 1 akışları çalışır | Elle: [E2](#e2-hub-internetsiz). Otomatik destek: hub testleri ağsız; web CDN'siz derlenir | hub, Android, web | ⏳ elle | — |
| 11 | Arapça seçildiğinde arayüz sağdan sola döner | Otomatik: core ve web. Mobil ekranlar A-5'te (A) | core, web; mobil açık | 🔶 web ✅, mobil: A-5 | 2026-12-20 |
| 12 | Cinsiyet, etnik köken, göçmen statüsü, din ve bölge risk skoru girdisi değildir (test ile) | Otomatik | core (tüm platformlar) | ✅ | 2026-12-20 |

iOS: §13'teki dört akış (giriş, yoklama, risk ışığı, eşitleme) Ş-6'da simülatörde denenecek. Core testleri iOS'ta çalışan Dart kodunun aynısını sınar.

## Ayrıntı: otomatik kanıtlar

**2. Roster dışı giriş**
- `packages/core/test/roster_test.dart`: "roster'da olmayan kişi giriş yapamaz". Mobil ve çevrimdışı web bu doğrulayıcıyı kullanır.
- `packages/core/test/sync_test.dart`: "roster'da olmayan öğrenci reddedilir".
- `packages/core/test/projection_test.dart`: "roster'da olmayan kişi için kesit üretilmez".
- `apps/web/test/web_access_test.dart`: "hiçbir sınıfın roster'ında olmayan öğretmen giremez", "imzası bozulmuş roster ile çevrimdışı giriş reddedilir".
- `apps/hub/test/activation_test.dart`: aktivasyon yalnızca imzalı roster'daki kişiye. "süresi dolmuş davet kodu reddedilir".

**3. Silinen kişi**
- `packages/core/test/roster_test.dart`: "roster'dan çıkarılan kişi sonraki eşitlemede erişimini kaybeder".
- `apps/hub/test/activation_test.dart`: "roster'dan çıkarılan kişi bir sonraki eşitlemede erişimini kaybeder".
- `packages/core/test/transfer_test.dart`: "roster'dan çıkarılmış öğretmen reddedilir" (QR/`.lumen`).

**4. Aynı risk sonucu**
- Tek kaynak: `packages/core/test/vectors/risk_vectors.json`.
- `packages/core/test/risk_engine_test.dart` vektörleri Dart VM'de çalıştırır. Android ve iOS aynı `computeRisk` kodunu yerel derlemeyle çalıştırır.
- `packages/core/test/risk_vectors_browser_test.dart` aynı dosyayı tarayıcıda çalıştırır. Dosya kopyalanmaz, VM'den iletilir. CI'da iki derleme denenir: `dart test -p chrome` (JS) ve `-c dart2wasm` (web derlemesi wasm'dır).
- Mobil (`admin_session`) ve web risk ekranları `computeRisk` / `evaluateClass`'ı core'dan alır; kendi risk hesabı yoktur.

**5. QR/`.lumen` birleşmesi**
- `packages/core/test/event_log_merge_test.dart`:
  - "birleştirme özellikleri (rastgele, 200 deneme)": sıradan bağımsız, kayıp yok;
  - "yoklama çakışması (§2.3)": son HLC kazanır;
  - "görüşmeler birleşir, hiçbiri kaybolmaz".
- `packages/core/test/transfer_test.dart`: "birleşince iki tarafın özeti eşit olur", "QR kareleri", "`.lumen` dosyası".
- `apps/mobile/test/transfer_e2e_test.dart`: "QR: alıcı özeti sayesinde yalnızca eksikler gider".

**6. Yedek hub**
- `apps/hub/test/backup_test.dart`: "sürekli yedek", geri yükleme ve doğrulama.
- `apps/hub/test/sync_test.dart`: "hub geriye düşmüşse (yedekten dönüş) baştan gönderir".
- `apps/mobile/test/backup_recovery_test.dart`, gerçek iki hub ile:
  - "telefon yedek hub'ı bulur, her şeyi geri verir…";
  - "öğretmen sınıfa yedekten sonra atandıysa (403) sınıfın verisi…";
  - kurtarma raporu.

**7. Onaysız SMS yok**
- `packages/core/test/sms_queue_test.dart`: "onaysız mesaj gönderildi/hatalı sayılamaz ve gönderilemez", "onay anında rıza yeniden denetlenir".
- `apps/hub/test/sms_test.dart`: grup "onay ve gateway (§16: onaysız SMS gönderilmez)", "onaysız mesaj gateway kuyruğunda hiç görünmez".

**8. Rızasız kuyruk yok**
- `packages/core/test/sms_test.dart`: "veli rızası yoksa kuyruğa girilemez", "rıza geri çekilirse yine girilemez".
- `apps/hub/test/sms_test.dart`: "veli rızası olmayan öğrenci kuyruğa giremez".
- `packages/core/test/sms_queue_test.dart`: "onaydan sonra rıza geri çekilirse teslim edilmez ve iptal olur".

**9. İstemci build'inde anahtar yok**
- CI `secrets-guard`: kaynak kodda `AIza…` taraması.
- `scripts/check-build-secrets.sh`: mobil APK, gateway APK ve web derlemesi (`apps/web/build/web`) açılıp taranır.
  - Aranan kalıplar: Google/Gemini `AIza…`, `sk-ant-…`, `sk-…` (rakam içerenler; derlenmiş koddaki bitişik tanımlayıcılar elenir), özel anahtar başlığı, `GEMINI_API_KEY=` / `GOOGLE_API_KEY=`.
  - CI'da her derlemeden sonra çalışır.
  - Yerelde mobil ve gateway debug APK temiz çıktı; sahte anahtarla yakaladığı denendi.
- Mimari olarak da istemcide bulut anahtarı yoktur: model yalnızca hub'da, loopback Ollama (ADR-043).

**10. İnternetsiz hub**
- Hub testleri ağsız çalışır.
- Web derlemesi CDN'siz: CanvasKit ve yazı tipleri hub'dan gelir (ADR-030). CI bunu `flutter_bootstrap.js` üzerinden denetler.
- Hub dışarıya bağlanmaz: mDNS yerel ağda, Ollama yalnızca loopback.

**11. Arapça RTL**
- `packages/core/test/i18n_test.dart`: "yalnızca Arapça sağdan sola", "sağdan sola dilde parametre yön yalıtımına alınır".
- `apps/web/test/widget_test.dart`: "giriş ekranı ve dil düğmesi: Arapça sağdan sola".
- `apps/web/test/exam_import_test.dart`: "Arapça rapor sağdan sola".
- Arapça SMS: `packages/core/test/sms_text_test.dart` (ADR-045).
- **Mobil ekranlar:** A-5 (A) kapsamında; o iş birleşince bu satır güncellenecek.

**12. Korunan özellikler**
- `packages/core/test/risk_fairness_test.dart`:
  - `RiskInputs` yalnızca üç parametrenin alanlarını taşır;
  - girdiye cinsiyet, etnik köken, göçmen statüsü, din, bölge (ve uyruk) eklense de sonuç aynı;
  - roster üyesi bu alanları taşımaz;
  - aynı olaylara sahip iki öğrenci, dil ve iletişim biçimi farklı olsa da aynı sonucu alır. Dil, göçmenlik için olası bir vekildir.
- ADR-008.

## Elle denemeler

Parolalar ve PIN'ler kurulumda belirlenir; bu belgeye yazılmaz.

### E1. Uçak modu
Ön koşul: hub bu bilgisayarda çalışıyor (`dart run apps/hub/bin/lumen_hub.dart serve`), telefon hub'la eşleşmiş.
1. Telefonda uçak modunu aç, sonra yalnızca **Wi-Fi'ı** aç (mobil veri kapalı). Wi-Fi ağının internet çıkışı olmasa da olur.
2. Öğretmen olarak giriş yap.
3. Yoklama gir, bir sınav notu gir.
4. Öğrenci profilinde risk ışığının değiştiğini gör.
5. Bir ders notunu aç ve oku.
6. Rızası olan öğrenci için SMS kuyruğuna ekle; onay bekler durumda görünmeli.
7. Eşitle: hub günlüğünde olayların geldiği görülür.

Sonuç: ⏳

### E2. Hub internetsiz
1. Bilgisayarın internet çıkışını kes. Örneğin modemin WAN kablosunu çıkar ya da internetsiz bir yerel ağ kullan; bilgisayar ve telefon aynı yerel ağda kalsın.
2. Hub'ı başlat.
3. Telefondan E1 adımlarını tekrarla.
4. Tarayıcıdan hub'ın web adresini aç: giriş, yoklama, rapor.
5. Yapay zekâ ekranında Katman 1 şablon çıktısı gelmeli. Model yoksa bu beklenen davranıştır.

Sonuç: ⏳

### E3. Yedek hub (gerçek cihaz)
Gerekenler: iki bilgisayar (A, B) ve bir Android telefon. İkinci bilgisayar yoksa B aynı bilgisayarda başka bir `--data-dir` ve portla açılır; sonuçta bu belirtilir.
1. A'da: `lumen_hub serve --backup-dir <USB veya klasör>`.
2. Telefonda öğretmen olarak yoklama ve not gir, eşitle. Bir kaydı eşitlemeden beklet.
3. Yedekten sonra A'da yeni bir öğrenci ekle ve eşitle; bu, yedekte olmayan veriyi oluşturur.
4. A'yı kapat. Yedek klasörünü B'ye taşı. B'de `lumen_hub restore --from <klasör>` (A'nın parolasıyla), sonra `lumen_hub serve`.
5. Telefonda eşitle. Beklenen:
   - telefon B'yi yerel ağda bulur;
   - "Hub yedekten açılmış; bu telefondaki N kayıt hub'a geri yüklendi" mesajı;
   - B'de yeni öğrenci ve bekletilen kayıt görünür.
6. **403 durumu:**
   - A çalışırken, yedek alındıktan sonra ikinci bir öğretmeni bir sınıfa ata ve o öğretmen kayıt girsin;
   - geri yüklemeden sonra kayıtlar telefonda kalmalı ve rapor penceresinde görünmeli;
   - admin B'de öğretmeni sınıfa yeniden atayınca sonraki eşitlemede hub'a geçmeli.

Sonuç: ⏳
