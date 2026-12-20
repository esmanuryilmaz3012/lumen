# ADR-041: SMS gateway eşleşmesi ve gönderim protokolü

- **Durum:** Kabul edildi
- **Tarih:** 2026-12-20
- **İlgili spesifikasyon:** §2.4, §6, §16; ADR-006, ADR-009, ADR-016, ADR-040

## Bağlam
Okulda SIM kartlı bir Android telefon, hub kuyruğundaki onaylı mesajları LAN üzerinden alıp
`SmsManager` ile gönderir (ADR-006). Telefonun hub'a kimliğini kanıtlaması gerekir. Gateway yanıtları
veli numarası ve mesaj metni taşıdığı için korunmalıdır. Ağ kopabilir, telefon gönderim ortasında
kapanabilir; bu durumda bir mesaj ne kaybolmalı ne de iki kez gönderilmelidir.

## Karar

### Eşleşme: hub terminalinde tek kullanımlık kod (kullanıcı kararı)
- `lumen_hub serve` çalışırken hub terminaline `gateway` yazılır. Terminalde bir QR çıkar. QR'da
  cihaz eşleşme QR'ının içeriği (adres, CA indirme adresi, CA parmak izi) ile birlikte
  `kind: "gateway"` ve 8 haneli bir kod bulunur.
- Kod **10 dakika** geçerlidir, **tek kullanımlıktır** ve yalnızca bellekte durur. Yeni kod istemek
  öncekini geçersiz kılar. Kod hub ekranında göründüğü için okul bilgisayarının önündeki kişi onaylamış olur.
- Hatalı denemeler davet koduyla aynı sınırlayıcıya bağlıdır: IP başına 5 hata sonrası 5 dakika,
  hub geneli 24 saatte 50 hata (ADR-007).
- `POST /gateway/pair {code, deviceName}` bir gateway kaydı ve gateway belirteci döner.

### Gateway belirteci
- Oturum gateway'e aittir (`Session.gatewayId`). **Yalnızca `/gateway/*` uçlarını açar.** Öğretmen,
  admin ve üye belirteçleri `/gateway/*` uçlarını açmaz; gateway belirteci de onların uçlarını açmaz.
- Süre **365 gün** (varsayım): okulda sabit duran telefon her ay yeniden eşleşmesin diye.
  Kaybolan veya değiştirilen telefon için admin `DELETE /admin/gateways/{id}` çağırır; belirteç hemen
  geçersiz olur ve elindeki kiralar düşer.
- Admin `GET /admin/gateways` ile gateway'leri görür (ad, eşleşme zamanı, son görülme). Mesaj
  içeriğini görmez.

### Kuyruk alma ve şifreleme
- `POST /gateway/queue` şifreli zarf kullanır (ADR-016). İstek boş bir zarftır ve yalnızca yanıt
  anahtarını kurar. Yanıt `{messages: [{id, phone, text}]}` biçimindedir. TLS yanlış yapılandırılsa
  bile numara ve metin açıkta kalmaz.
- Yalnızca öğretmen onaylı (`pending`) mesajlar verilir, en eski onay önce ve tek seferde en fazla 10.
  Her biri teslimden hemen önce yeniden denetlenir (rıza, roster, numara; ADR-040).

### Kira ve çift gönderim koruması
- Verilen mesaj o gateway'e **5 dakika** kiralanır. Bu sürede başka bir gateway'e verilmez.
- Gateway sonucu `POST /gateway/sms/{id}/status {status: sent|failed, reason?}` ile bildirir.
  `reason` en fazla 40 karakterlik bir koddur (`[a-z0-9_]`); başka bir şey gelirse `unknown` yazılır.
- Kira dolarsa ve sonuç gelmediyse mesaj yeniden verilir. Kirası dolmuş gateway'in geç gelen bildirimi
  409 `not_leased` ile reddedilir.
- Aynı sonuç ikinci kez bildirilirse (yanıt kaybolduğu için) sessizce kabul edilir.
- **Gateway, gönderdiği mesaj id'lerini yerelde tutar** ve aynı id'yi yeniden göndermez. Sonuç hub'a
  ulaşmadıysa yalnızca bildirimi tekrarlar. Böylece ağ kesintisinde mesaj iki kez gitmez.
  Kalan risk: telefon `SmsManager` çağrısından hemen sonra, id'yi kaydetmeden kapanırsa mesaj iki kez
  gidebilir. Bu, mesajın hiç gitmemesinden daha kabul edilebilir.

### Android uygulaması (`apps/sms_gateway`)
- **Gönderim:** Kotlin `MethodChannel('lumen/sms')` → `SmsManager.sendMultipartTextMessage`.
  Her parçanın `PendingIntent` sonucu toplanır. Hepsi başarılıysa `sent`, değilse ilk hata kodu
  (`generic_failure`, `no_service`, `null_pdu`, `radio_off`) döner; 60 saniyede sonuç gelmezse `timeout`.
  Üçüncü parti SMS eklentisi kullanılmaz: bakımları zayıf ve gereğinden geniş izin isterler.
- **Unicode metin bölme:** `divideMessage`, Türkçe/Arapça (Unicode) metinde EMS desteğini sorarken
  bazı Android sürümlerinde `READ_PHONE_STATE` ister ve izin yoksa `SecurityException` fırlatır
  (emülatörde, API 37'de görüldü). Telefon kimliğini okuyan bu izin istenmez. Bu durumda metin
  uygulama içinde bölünür: GSM-7 temel karakterlerse 160/153, değilse 70/67 UTF-16 birim; vekil
  çiftler bölünmez.
- **İzin:** `SEND_SMS` çalışma anında istenir. İzin yoksa döngü kuyruğu hiç almaz; böylece mesaj
  kiralanıp bekletilmez.
- **Döngü (varsayım):** Uygulama açıkken 15 saniyede bir kuyruğa bakar ve ekranı açık tutar
  (`wakelock_plus`). Gateway telefonu okulda şarjda ve uygulama açık durur. Arka plan servisi
  (foreground service) Faz 2'ye bırakıldı: ek izin ve bildirim gerektirir, demo için gerekmez.
- **Depolama:** Yapılandırma (hub adresi, CA, belirteç) ve gönderim günlüğü `flutter_secure_storage`
  (Android Keystore) ile şifreli tutulur. Günlük en fazla 500 kayıttır; numara ve metin içermez.
- **Eşleşme istemcisi:** Mobil uygulamadaki eşleşme kodu E'nin alanında olduğu için kopyalanmadı.
  Gateway'e yeten küçük bir istemci ayrıca yazıldı (CA indirme, parmak izi, sabitlenmiş TLS).

### iOS
iOS'ta otomatik SMS yoktur (ADR-006). iOS'ta öğretmen mesajı `sms:` bağlantısıyla kendisi gönderir.
Bunun için gereken uç nokta, mobil ekranlar yazılırken E'nin isteği üzerine eklenir.

## Sonuçlar
- Eşleşme için hub terminaline erişim gerekir. Bu, kurulumun hub bilgisayarında yapılmasıyla tutarlıdır (ADR-017).
- Kod bellekte durduğu için hub yeniden başlarsa yeniden istenir.

## Değerlendirilen alternatifler
- **Mobil yönetici ekranından eşleşme:** E'nin alanına girer ve ona bağımlı olurduk. İleride aynı uç
  noktalarla eklenebilir.
- **WebSocket ile anlık itme:** Bağlantı yönetimi ve yeniden bağlanma karmaşıklığı getirir. 15 saniyelik
  sorgu okul ölçeğinde yeterlidir.
