# apps/sms_gateway — Lumen SMS Gateway (Android)

Okulda SIM kartlı bir Android telefonda çalışır. Öğretmenin onayladığı SMS'leri hub kuyruğundan LAN
üzerinden alır, `SmsManager` ile velilere gönderir ve sonucu hub'a bildirir (Adım 8, ADR-006,
ADR-041). İnternet gerekmez. iOS sürümü yoktur: iOS'ta otomatik SMS gönderilemez.

## Kurulum (kısa)
1. Telefonu hub ile aynı Wi-Fi'ye bağlayın ve uygulamayı kurun (`flutter build apk`, ardından `adb install`).
2. Hub bilgisayarında `lumen_hub serve` çalışırken terminale `gateway` yazıp Enter'a basın.
3. Telefonda **Hub QR kodunu tara** düğmesine dokunun ve QR'ı okutun. QR okunamıyorsa **Elle gir**
   bölümüne hub adresini, CA parmak izini ve 8 haneli kodu yazın.
4. **SMS gönderme izni** isteğini onaylayın.
5. Telefonu şarjda ve uygulamayı açık bırakın. Uygulama 15 saniyede bir kuyruğa bakar ve ekranı açık tutar.

Kod 10 dakika geçerlidir ve tek kullanımlıktır. Telefon kaybolursa admin gateway'i hub API'siyle
siler (`DELETE /admin/gateways/{id}`); telefonun belirteci hemen geçersiz olur. Bunun için henüz bir
ekran yoktur.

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
Ayrıntılı kurulum ve sorun giderme Ş-4'te `scripts/setup.md` dosyasına eklenecek.
