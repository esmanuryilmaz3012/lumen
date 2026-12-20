# apps/sms_gateway — Lumen SMS Gateway (Android)

Okulda SIM kartlı bir Android telefonda çalışır. Öğretmenin onayladığı SMS'leri hub kuyruğundan LAN
üzerinden alır, `SmsManager` ile velilere gönderir ve sonucu hub'a bildirir (Adım 8, ADR-006,
ADR-041). İnternet gerekmez. iOS sürümü yoktur: iOS'ta otomatik SMS gönderilemez.

## Gerekenler
- SIM kartlı, SMS gönderebilen bir Android telefon (Android 7.0 ya da üstü). Okulun hattı olmalı; kişisel
  hat önerilmez.
- Hub ile aynı Wi-Fi ağı. Telefonun internete çıkması gerekmez.
- Telefonun sürekli şarjda durabileceği bir yer.

## Kurulum
1. **Uygulamayı derleyip kurun** (geliştirme bilgisayarında, telefon USB ile bağlıyken):
   ```bash
   cd apps/sms_gateway
   flutter build apk --release
   adb install -r build/app/outputs/flutter-apk/app-release.apk
   ```
   Hızlı deneme için `flutter build apk --debug` ve `app-debug.apk` da olur. Release derlemesi şimdilik
   geliştirme anahtarıyla imzalanır; mağazaya konmaz, okula doğrudan kurulur.
2. **Telefonu hazırlayın.** Telefonu hub ile aynı Wi-Fi'ya bağlayın. Ayarlar → Uygulamalar → Lumen SMS →
   Pil bölümünde **kısıtlama yok / optimize etme** seçin. Böylece Android uygulamayı arka planda
   durdurmaz. Uygulama açıkken ekran kendiliğinden açık kalır.
3. **Eşleşme kodu alın:** hub bilgisayarında `lumen_hub serve` çalışırken pencereye `gateway` yazıp
   Enter'a basın. QR ve elle giriş bilgileri çıkar. Kod 10 dakika geçerlidir ve tek kullanımlıktır.
4. **Eşleştirin:** telefonda **Hub QR kodunu tara**. QR okunamıyorsa **Elle gir** bölümüne hub adresini,
   CA parmak izini ve 8 haneli kodu yazın. Parmak izi tutmazsa eşleşme güvenlik gereği durdurulur.
5. **SMS izni:** uygulama **SMS gönderme izni** ister; onaylayın.
6. **Açık bırakın.** Uygulama 15 saniyede bir kuyruğa bakar. Durum ekranında hub bağlantısı, son kontrol
   zamanı, gönderilen ve hatalı mesaj sayısı ve son mesajlar (maskeli numarayla) görünür.

Bir hub'a birden çok gateway eşleştirilebilir. Bir mesajı aynı anda yalnızca bir gateway alır (5 dk kira).

## İlk deneme
**Gerçek SMS yalnızca kendi test numaranıza gönderilir.** Velilerin gerçek numaralarıyla deneme
yapmayın.

1. Mobil ya da web uygulamasında bir veliyi "SMS ile bilgilendirilen" yapın, **kendi** numaranızı girin
   ve veli rızasını kaydedin. Rıza yoksa mesaj kuyruğa giremez.
2. Öğrenci için SMS taslağı hazırlayın. Öğretmen metni ve uzunluk uyarısını görür.
3. **Onayla ve gönder.** Onaylanmamış mesaj gateway'e hiç gelmez.
4. En geç 15 saniye içinde gateway mesajı gönderir; durum hub'da "Gönderildi" olur.

## Uzunluk ve maliyet
- Türkçe ya da Arapça karakter içeren mesaj UCS-2 ile gider: tek parça 70 karakterdir. Risk SMS'i bu
  dillerde **2 parça** tutar ve operatör 2 SMS ücreti alabilir. Öğretmen onaydan önce uyarıyı görür (ADR-045).
- İngilizce ve Türkçe harfsiz adla mesaj tek parça (160 karakter) olabilir.
- Gateway çok parçalı mesajı tek SMS gibi gönderir; alıcı bütün metni tek mesaj olarak görür.
- Operatörlerin günlük SMS sınırları ve toplu gönderim kuralları olabilir. Hat tarifesini önceden
  kontrol edin.

## Ekrandaki hata nedenleri
| Ekranda | Anlamı | Ne yapılır |
|---|---|---|
| Gönderilemedi: gateway telefonunda şebeke yok | `no_service` | Telefonu şebekenin çektiği bir yere alın |
| … uçak modunda ya da şebekesi kapalı | `radio_off` | Uçak modunu kapatın |
| … operatör mesajı kabul etmedi | `generic_failure` | Bakiye/tarife, numara ve operatör sınırını kontrol edin |
| … operatörden yanıt gelmedi | `timeout` | Öğretmen "Yeniden dene" der; onay geçerli kalır |
| … mesaj hazırlanamadı | `null_pdu` | Nadirdir; tekrar deneyin, sürerse telefonu yeniden başlatın |
| Gönderilemedi (kod) | bilinmeyen kod | Kodu not edip tekrar deneyin |
| Hub'a ulaşılamıyor; yeniden denenecek | ağ yok | Wi-Fi'yı ve hub'ın açık olduğunu kontrol edin; mesajlar kuyrukta bekler |
| Hub bu telefonu artık tanımıyor | gateway silinmiş | Hub'dan yeni kod alıp yeniden eşleştirin |

Metinler üç dildedir (`sms.failed.<kod>`, `smsFailureKey`). Dil, sağ üstteki dil düğmesiyle değişir.

## Telefon değiştirme, kayıp ya da çalınma
- **Değiştirme:** yeni telefonda kurulum adımlarını tekrarlayın. Eskisinde **Eşleşmeyi kaldır**'a basın.
- **Kayıp ya da çalınma:** admin, gateway'i hub API'siyle siler: `GET /admin/gateways` ile id'yi bulun,
  `DELETE /admin/gateways/{id}`. Telefonun belirteci hemen geçersiz olur. Bunun için henüz bir ekran yoktur.
- Telefonda numara ve mesaj metni saklanmaz; kayıp telefondan veli bilgisi okunamaz (aşağıya bakın).

## Güvenlik
- Hub'a yalnızca eşleşmede parmak iziyle doğrulanan okul CA'sı üzerinden HTTPS ile bağlanılır.
- Kuyruk yanıtı ayrıca şifreli zarf içindedir (ADR-016).
- Belirteç ve gönderim günlüğü Android Keystore ile şifreli tutulur (`flutter_secure_storage`).
- Günlükte numara ve metin yoktur; yalnızca mesaj id'si, sonuç ve maskeli numara (`+90 5** *** **67`) bulunur.
- Yedekleme kapalıdır (`allowBackup="false"`).
- Gönderilen her mesajın id'si hub'a bildirilmeden önce kaydedilir. Bu sayede ağ kesilse bile aynı
  mesaj iki kez gönderilmez (ADR-041).

## Kod
```
lib/main.dart                        uygulama girişi
lib/src/hub/gateway_pairing.dart     QR / elle eşleşme, CA parmak izi denetimi
lib/src/hub/gateway_client.dart      sabitlenmiş CA ile HTTPS, şifreli kuyruk, durum bildirimi
lib/src/gateway_engine.dart          tur: kuyruk → gönder → bildir; çift gönderim koruması
lib/src/gateway_controller.dart      durum, 15 sn döngü, dil
lib/src/storage/gateway_store.dart   şifreli yapılandırma ve gönderim günlüğü
lib/src/sms/sms_sender.dart          MethodChannel "lumen/sms"
android/.../MainActivity.kt          SmsManager, çok parçalı gönderim, sonuç kodları
```

## Test
```bash
flutter test          # gerçek hub'a karşı eşleşme ve gönderim, çift gönderim, arayüz
flutter build apk --debug
```
Geliştirici kurulumu: `scripts/setup.md`, "Hub, SMS, YZ (Ş)" bölümü. Hub tarafı: `apps/hub/README.md`.
