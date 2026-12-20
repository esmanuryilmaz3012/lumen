# Geliştirici Kurulumu

## Gereksinimler
- Git
- Flutter (stable). Dart SDK Flutter ile birlikte gelir (Dart ≥ 3.6, pub workspaces için).
- Android geliştirme için Android SDK + Java 17 veya üstü (Adım 4'ten itibaren; aşağıya bakın).
- iOS derlemesi için macOS + Xcode (Adım 12).

## Flutter kurulumu (Windows)
```powershell
git clone --depth 1 -b stable https://github.com/flutter/flutter.git $env:USERPROFILE\flutter
[Environment]::SetEnvironmentVariable('Path', "$env:USERPROFILE\flutter\bin;" + [Environment]::GetEnvironmentVariable('Path','User'), 'User')
flutter doctor
```

macOS / Linux için: https://docs.flutter.dev/get-started/install

## Repo
```bash
git clone <repo-url> lumen && cd lumen
flutter pub get
(cd packages/core && dart test)
(cd apps/hub && dart test)
(cd apps/mobile && flutter test)
```
Workspace'te Flutter paketi (`apps/mobile`) olduğu için `dart pub get` değil `flutter pub get` kullanılır.
Windows'ta repoyu kısa bir yola klonlayın (ör. `C:\src\lumen`); çok derin yollarda `dart test`
`MAX_PATH` sınırı yüzünden SDK'yı bulamayabilir.

## Android SDK (Android Studio olmadan)
Yalnızca komut satırı araçları yeterlidir (≈ 4–6 GB):

1. https://developer.android.com/studio#command-line-tools-only adresinden Windows için
   "command line tools" arşivini indirin ve `%USERPROFILE%\Android\Sdk\cmdline-tools\latest`
   klasörüne açın (içinde `bin\sdkmanager.bat` olmalı).
2. Paketleri kurun. Bu sürümde `sdkmanager` yerini `android` aracına bıraktı. Kurulum sırasında
   lisans metinleri gösterilir; bunları **kendiniz** okuyup kabul edin:
   ```powershell
   $a = "$env:USERPROFILE\Android\Sdk\cmdline-tools\latest\bin\android.exe"
   & $a --sdk="$env:USERPROFILE\Android\Sdk" sdk install platform-tools "platforms;android-36" "build-tools;36.0.0" "ndk;28.2.13676358" emulator "system-images;android-36;google_apis;x86_64"
   ```
   `android.exe` kendi Java'sıyla gelir; Gradle derlemesi ise `JAVA_HOME` ister (aşağıda).
3. Lisansların Flutter tarafından da görüldüğünü doğrulayın:
   ```powershell
   flutter doctor --android-licenses
   ```
4. **Boşluksuz yollar.** Kullanıcı klasörünüzün adında boşluk varsa (ör. `C:\Users\Ad Soyad`)
   Flutter Android SDK'yı reddeder. SDK'ya ve JDK'ya boşluksuz birer bağlantı (junction) açın.
   JDK, Android Studio veya IntelliJ'nin indirdiği klasör olabilir (`%USERPROFILE%\.jdks\...`);
   `bin\java.exe` içeren **klasörü** gösterin, yanındaki `.intellij` dosyasını değil:
   ```powershell
   New-Item -ItemType Directory -Force C:\Android
   cmd /c mklink /J C:\Android\Sdk "%USERPROFILE%\Android\Sdk"
   cmd /c mklink /J C:\Android\jdk "%USERPROFILE%\.jdks\openjdk-25"
   ```
5. Flutter'a yerleri gösterin ve denetleyin. Gradle'ı çalıştıran her terminalde de aynı
   değişkenler tanımlı olmalı:
   ```powershell
   flutter config --android-sdk C:\Android\Sdk --jdk-dir C:\Android\jdk
   $env:ANDROID_HOME = "C:\Android\Sdk"; $env:JAVA_HOME = "C:\Android\jdk"
   flutter doctor
   ```
6. Emülatör (isteğe bağlı):
   ```powershell
   & C:\Android\Sdk\cmdline-tools\latest\bin\avdmanager.bat create avd -n lumen -k "system-images;android-36;google_apis;x86_64" -d pixel_6
   & C:\Android\Sdk\emulator\emulator.exe -avd lumen
   ```
   Emülatörü bilgisayardaki hub'a bağlamak için portları `adb reverse` ile aktarın ve
   `127.0.0.1` adresini kullanın:
   ```powershell
   & C:\Android\Sdk\platform-tools\adb.exe reverse tcp:8443 tcp:8443
   & C:\Android\Sdk\platform-tools\adb.exe reverse tcp:8080 tcp:8080
   ```
   "Okul kurulumu (Hub)" → "Elle gir": adres `127.0.0.1`, parmak izi `lumen_hub pairing`
   çıktısındaki `caFingerprint`. Emülatörün `10.0.2.2` adresi **çalışmaz**: hub sertifikası
   yalnızca hub'ın kendi adlarını (127.0.0.1, localhost ve LAN IP'leri) içerir, uygulama da başka
   adla sunulan sertifikayı reddeder. Bu, araya girme saldırısına karşı korumanın ta kendisidir.

Aşağıdaki üç bölüm üç bilgisayara aittir (bkz. `.github/CODEOWNERS`). Her bilgisayar yalnızca
kendi bölümünü düzenler. Önerilen araç sürümü: Flutter 3.50.3 / Dart 3.14.3; repo kısa bir yola
klonlanır (ör. `C:\lumen`).

## Mobil (E)

### Mobil uygulamayı çalıştırma
```bash
cd apps/mobile
flutter run            # bağlı telefon veya emülatör
flutter build apk --debug
```

Windows'ta repo uzun bir yoldaysa APK derlemesi `native_assets` klasöründe `MAX_PATH` sınırına
takılabilir (`subst` de yardımcı olmaz; Gradle gerçek yolu çözer). Derlemeyi kısa bir yoldaki
çalışma ağacından yapın:
```powershell
git worktree add --detach C:\lw HEAD
cd C:\lw; flutter pub get; cd apps\mobile; flutter build apk --debug
```
İş bitince `git worktree remove C:\lw` ile kaldırın.

### Telefona kurma ve web ile aynı hub'a bağlama
Web ve mobil **aynı hub'ın** verisini kullanır; ortak veritabanı hub'dır. Bilgisayarda iki hub
açılırsa (ör. biri sahte veriyle, biri elle kurulmuş) bunlar iki ayrı okul gibidir: birinin
öğretmeni diğerinde giriş yapamaz. Denemede **tek hub** çalıştırın:
```powershell
dart run scripts/seed-data/bin/seed.dart --data-dir ./demo/hub-data
dart run apps/hub/bin/lumen_hub.dart --data-dir ./demo/hub-data serve
```
1. Telefon ve hub bilgisayarı **aynı Wi-Fi**'da olmalı. Windows ilk `serve`'de güvenlik duvarı
   izni sorarsa "Özel ağlar"a izin verin (8443 ve 8080).
2. APK'yı derleyin (yukarıda), telefona kurun:
   - USB ile: telefonda Geliştirici seçenekleri → USB hata ayıklama açık;
     `adb install -r apps\mobile\build\app\outputs\flutter-apk\app-debug.apk`.
   - USB'siz: `app-debug.apk` dosyasını telefona gönderin, dosyaya dokunun; "bilinmeyen
     kaynaklardan yükleme" iznini verin.
3. Uygulamada "Okul kurulumu (Hub)" → **QR kodu tara** ve `serve` çıktısındaki QR'ı okutun.
   Olmazsa "Ağdaki hub'ları ara" ya da elle: `serve` çıktısındaki adres (ör. `192.168.1.158`)
   ve CA parmak izi (iki nokta yazmadan da olur).
4. "Öğretmen" → "Başka öğretmen hesabıyla giriş" → web'dekiyle aynı hesap (ör. `ogretmen1`) ve
   betikte belirlediğiniz şifre ve PIN. Web'de görünen sınıf ve öğrenciler burada da görünür.
5. Telefon daha önce başka bir hub'a bağlandıysa uygulama uyarır: devam edilirse o hub'ın
   hesapları telefondan silinir.

### Öğretmen ekranları
Öğretmen girişinden sonra ana ekranda "Sınıflarım" listesi çıkar. Sınıfa dokununca öğrenciler en
riskli olan üstte sıralanır; "Yoklama" ve "Sınavlar" düğmeleri oradadır. Öğrenciye dokununca profil
trafik ışığıyla açılır (ADR-018). Yoklama, not ve görüşme çevrimdışı kaydedilir; "Eşitle" ile hub'a
gider. "Öğrenciler ve veliler" ekranında ekleme/çıkarma yalnızca hub'a bağlıyken açıktır; eklenen
kişinin davet kodu bir kez gösterilir. "İçerik" ekranında ödev ve ders notu (YouTube linki
isteğe bağlı) eklenir. Risk bileşenleri `packages/lumen_ui`'dadır, testleri:
`cd packages/lumen_ui; flutter test`.

### Veliye SMS (öğretmen)
Sınıf ekranında "Veliye SMS" açılır; hub'a bağlı olmak gerekir. Önce "Veli numaraları" bölümünden
SMS velisinin numarası girilir (yalnızca hub'a gider, ekranda maskeli görünür) ve "Öğrenciler ve
veliler"de rıza açılıp eşitlenir. "Veliye SMS hazırla" ile öğrenciler seçilir; taslak "Onay
bekliyor" olarak listelenir. "Onayla ve gönder" mesajın tam metnini gösterir; onaydan sonra durum
"Gönderilmeyi bekliyor" olur ve mesajı SMS gateway telefonu gönderir (`apps/sms_gateway`).

### Öğrenci ve veli ekranları
Öğrenci veya veli, öğretmenin verdiği davet koduyla "Davet koduyla etkinleştir" adımından girer.
Öğrenci sade bir ekran görür: tek büyük trafik ışığı ve kısa açıklama, devamsızlık ve kalan hakkı
(30 gün), ödevler ve ders notları. Veli öğretmenle aynı risk görünümünü, devamsızlık analizini,
sınav sonuçlarını, ödevleri ve ders notlarını görür; birden çok çocuğu varsa üstten seçer
(ADR-019). Her iki ekranın üstünde verinin hangi ana kadar güncel olduğu yazar. Veri cihazdaki
kesitten gelir; hub olmadan da açılır, "Eşitle" ile yenilenir. Açıklamaların altındaki
"Kaynak: şablon" etiketi metnin model değil kural ile üretildiğini söyler.

### YZ önerisi ve öğretmen notu
Öğretmen öğrenci profilinde "YZ önerisi"ne dokunur. Görevi (sınav analizi, devamsızlık kontrol
listesi, veli taslağı) ve not dilini seçip "Öneri hazırla" der; bu adım hub'a bağlı olmayı gerektirir.
Hub modeli kurulu değilse sonuç şablondan gelir ("Kaynak: şablon"). Paylaşılacak metin düzenlenebilir.
"Onayla ve paylaş" metni bir not olarak kaydeder; not eşitlemeyle velinin, seçildiyse öğrencinin
"Öğretmeninizden notlar" bölümüne gelir. Devamsızlık kontrol listesi yalnızca öğretmende kalır.
Metinde sağlık veya aile durumuyla ilgili bir ifade varsa not kaydedilmez (ADR-020).

### Hub olmadan aktarımı telefonla denemek (QR ve `.lumen`)
1. İki öğretmen telefonu da hub'a bir kez bağlanıp eşitlenmeli (gönderme izni = cihaz sertifikası).
2. Alıcı: "Hub olmadan eşitle → QR ile al". Ekrandaki kodu gönderen okur.
3. Gönderen: "QR ile gönder" → alıcının kodunu okut → kareler döner. Alıcı "Kareleri oku"ya basıp
   kamerayı tutar; ilerleme dolunca göndereni ve kayıt sayısını gösterir, "İçe aktar".
4. Dosya: "Dosyaya aktar" → parola (en az 10 karakter) → paylaşım menüsü. Diğer telefonda
   "Dosyadan al" → dosya + parola. Emülatöre dosya `adb push lumen-*.lumen /sdcard/Download/` ile
   konabilir.

## Web (A)

Öğretmen masaüstü (`apps/web`) hub'ın kendisinden sunulur; ayrı bir sunucu yoktur (ADR-030).

### Derleme
```powershell
cd apps/web
dart run tool/build.dart
```
- Komut önce `flutter build web --wasm --no-web-resources-cdn` çalıştırır, sonra `.lumen` şifreleme
  işçisini (`worker/lumen_kdf_worker.dart`) `build/web/lumen_kdf_worker.js` olarak derler (ADR-032).
  Yalnızca `flutter build web` çalıştırılırsa `.lumen` aktarımı "şifreleme bileşeni yüklenemedi" der.
- `--no-web-resources-cdn` zorunludur: CanvasKit ve yazı tipleri internetten değil hub'dan gelir.
- Çıktı `apps/web/build/web/` klasörüdür ve repoya girmez. Hub bu klasörü kendisi bulur (komut repo
  kökünden çalıştırıldığında). Başka bir yerdeyse `LUMEN_WEB_DIR` ile gösterilir:
  `$env:LUMEN_WEB_DIR = "C:\...\build\web"`.
- Derleme yoksa hub kök adreste "web arayüzü derlenmemiş" sayfasını gösterir; API etkilenmez.

### Açma
1. Hub'ı çalıştırın (aşağıdaki "Hub'ı yerelde çalıştırma").
2. Tarayıcıda `https://<hub-ip>:8443/` adresini açın. Chrome veya Edge önerilir; gizli pencerede
   çevrimdışı mod çalışmaz.
3. İlk giriş: hub'daki öğretmen kullanıcı adı, şifresi ve bir PIN. Sonraki girişler hub kapalıyken de
   yalnızca PIN'le yapılır.
4. Okul kurulumu: giriş ekranındaki "Okul kurulumu (müdür)" ile müdür hesabı (hub kurulumunda
   oluşturulan admin) girer, öğretmen hesaplarını ve sınıfları açar. Öğrenci ve velileri öğretmen,
   sınıf ekranındaki "Üyeler" sekmesinden ekler (ADR-035).

### Okul CA'sına güven (bilgisayar başına bir kez)
Çevrimdışı mod (service worker) yalnızca güvenilen HTTPS'te çalışır (ADR-009). Sertifika uyarısını
geçmek yetmez; CA'nın Windows'a eklenmesi gerekir.
1. CA dosyasını **yalnızca** hub'ın HTTP CA sayfasından alın: `http://<hub-ip>:8080/` →
   **Android / Windows (.crt)** düğmesi ya da doğrudan:
   ```powershell
   Invoke-WebRequest http://<hub-ip>:8080/ca.crt -OutFile .\lumen-ca.crt
   ```
   Tarayıcının sertifika uyarısından ya da 8443 adresinden kaydedilen dosya hub'ın **sunucu**
   sertifikasıdır (`lumen-hub.local`); onu eklemek işe yaramaz.
2. Parmak izini denetleyin. Çıkan değer, `serve` çıktısındaki ve CA sayfasındaki
   `CA parmak izi` ile aynı olmalı (iki nokta üst üste olmadan). Farklıysa eklemeyin:
   ```powershell
   (Get-FileHash .\lumen-ca.crt -Algorithm SHA256).Hash
   ```
3. Yalnızca kendi Windows hesabınız için ekleyin (yönetici yetkisi gerekmez). Windows'un onay
   penceresinde konu **Lumen Yerel CA** olmalı:
   ```powershell
   Import-Certificate -FilePath .\lumen-ca.crt -CertStoreLocation Cert:\CurrentUser\Root
   ```
4. Tarayıcıyı tamamen kapatıp açın (arka planda kalan pencereler dahil). Durum çubuğunda
   "Çevrimdışı kullanıma hazır" görünmelidir.

Deneme hub'ının CA'sını iş bitince kaldırın (anahtarı deneme klasöründedir). Parmak izini (Thumbprint)
listeden alın:
```powershell
Get-ChildItem Cert:\CurrentUser\Root | Where-Object Subject -like '*Lumen Yerel CA*'
```
```powershell
Remove-Item Cert:\CurrentUser\Root\<Thumbprint>
```
Silme ve ekleme sırasında Windows ayrı bir onay penceresi açar; pencere arkada kalırsa komut onu bekler.

Geliştirmede `http://localhost:<port>/` de güvenli bağlam sayılır; CA eklemeden denenebilir.

### Testler
```powershell
cd apps/web
flutter test
```
Testler gerçek hub API'siyle süreç içinde (ağsız) konuşur: giriş, roster kuralları, PIN kilidi,
toplu yoklama, eşitleme, risk tablosunun core ile aynı sonucu vermesi, sınav içe aktarma (CSV, Excel),
SMS kuyruğu, sınıf raporu, iki tarayıcı arasında `.lumen` aktarımı, YZ çıktıları, okul kurulum
sihirbazı ve Üyeler sekmesi. `test/rtl_test.dart` her ekranı Arapçada dar ve geniş pencerede çizer.

### Sahte veri
Deneme için uydurma verili bir hub (2 sınıf, 50 öğrenci, her risk rengi):
```powershell
dart run scripts/seed-data/bin/seed.dart --data-dir ./demo/hub-data
dart run apps/hub/bin/lumen_hub.dart --data-dir ./demo/hub-data serve
```
Betik parolaları ve PIN'leri sorar, hiçbir yere yazmaz. Ayrıntılar: `scripts/seed-data/README.md`.
`hub-data/` klasörleri `.gitignore`'dadır; repoya girmez.

### Uçtan uca deneme (sahte veriyle)
Sunumdan önce elle denenecek akış. Her adımın sonunda beklenen yazılıdır.
1. **Kurulum:** yukarıdaki iki komut; `serve` çıktısındaki CA parmak izini not edin, CA'yı ekleyin.
   `https://<hub-ip>:8443/` giriş ekranını açar; durum çubuğu "Hub bağlı".
2. **Müdür:** "Okul kurulumu (müdür)" → `mudur` ile girin. Öğretmenler adımında 2 deneme öğretmeni
   görünür; yeni bir öğretmen ekleyin. Sınıflar adımında yeni bir sınıf açıp ona atayın.
   "Kurulumdan çık" sonrası tarayıcıda müdüre ait hiçbir şey kalmaz.
3. **Yeni öğretmen:** ilk girişi kullanıcı adı, şifre ve PIN'le yapın. Yeni sınıf 0 öğrenciyle
   görünür; risk sekmesi öğrencilerin "Üyeler" sekmesinden ekleneceğini söyler.
4. **Üyeler:** öğrenci ekleyin (6 haneli davet kodu bir kez görünür); SMS tercihli veli ekleyin
   (numara yalnızca maskeli görünür, uygulama kodu üretilmez).
5. **Yoklama ve eşitleme:** öğrenciyi "Gelmedi" kaydedin; risk ışığı hemen değişir, "Hub'a gitmemiş
   kayıt: 1". "Eşitle" → "1 kayıt gönderildi".
6. **SMS:** "Veliye SMS hazırla" → yeni velinin rızası olmadığı için taslak oluşmaz ("Veli rızası
   yok"). `ogretmen1` ile 5-A'da rızalı veliler için taslak oluşur; hiçbiri onaysız gitmez.
7. **`ogretmen1` ile 5-A:** 25 öğrenci, üç renk de var; öğrenci adına tıklayınca risk görünümü ve YZ
   düğmeleri ("Kaynak: şablon" etiketi). Sınavlar sekmesinden CSV/Excel içe aktarma, "Sınıf raporu".
8. **Dil:** sağ üstten العربية; her ekran sağdan sola, telefon numaraları soldan sağa.
9. **Çevrimdışı:** sayfa bir kez "Çevrimdışı kullanıma hazır" dedikten sonra hub'ı durdurun ve sayfayı
   yenileyin: PIN'le girilir, kayıtlar yerelde birikir; hub açılınca "Eşitle" onları gönderir.
   Claude uygulamasının tarayıcı bölmesi gibi gömülü tarayıcılar service worker kuramaz; bu adımı
   Chrome ya da Edge'de deneyin.

## Hub, SMS, YZ (Ş)

Hub'ın ayrıntılı belgesi `apps/hub/README.md`, gateway'inki `apps/sms_gateway/README.md` dosyasındadır.
Kararlar: ADR-009, ADR-013, ADR-014, ADR-016 (hub), ADR-040, ADR-041, ADR-045 (SMS), ADR-043 (YZ),
ADR-044 (yedek hub).

### Hub'ı yerelde çalıştırma
```bash
dart run apps/hub/bin/lumen_hub.dart --data-dir ./hub-data setup
dart run apps/hub/bin/lumen_hub.dart --data-dir ./hub-data serve --backup-dir ./hub-yedek
```
- `setup` okul adını, admin kullanıcısını, şifre ve PIN'i ve anahtar deposu parolasını sorar. Parola
  hiçbir yere kaydedilmez; unutulursa veri açılamaz.
- `serve` her açılışta parolayı sorar. HTTPS API ve web masaüstü 8443'te, CA indirme sayfası
  `http://<ip>:8080/` adresindedir.
- `serve` ve `pairing` eşleşme QR'ını terminale çizer; mobil uygulama bunu "Okul kurulumu (Hub)" ekranında tarar.
- `serve` penceresine `gateway` yazıp Enter'a basmak SMS gateway eşleşme QR'ını gösterir.
- `hub-data/` ve `hub-yedek/` `.gitignore`'dadır; repoya girmez.
- Windows `curl` okul CA'sında iptal denetimi yapamaz: `curl --ssl-no-revoke --cacert ca.pem https://127.0.0.1:8443/health`.
  macOS/Linux: `curl --cacert hub-data/pki/ca.pem https://127.0.0.1:8443/health`.
- **Sabit IP önerilir.** Modemin DHCP ayarlarından hub bilgisayarına sabit bir adres ayırın. Adres
  değişirse telefonlar hub'ı yerel ağda (mDNS) yeniden bulur. Ancak hub'ın sertifikası yeni adresi ancak
  hub yeniden başlatılınca içerir (ADR-016).
- **mDNS (UDP 5353).** `serve` hub'ı `_lumen._tcp` olarak duyurur. Windows Güvenlik Duvarı ilk açılışta
  izin isteyebilir: "Özel ağlar"a izin verin. Port açılamazsa hub uyarı yazar ve çalışmaya devam eder;
  telefonlar QR ile eşleşir. Kapatmak için `serve --no-mdns`.
- **Emülatör:** Android emülatörünün NAT ağı çok noktaya yayını geçirmez. Emülatörde hub arama boş
  döner, `adb reverse` ile 127.0.0.1 kullanılır. mDNS gerçek telefonla aynı Wi-Fi'da denenir.

Hub internet gerektirmez.

### Yedek hub (ADR-044)
`serve --backup-dir <klasör>` her değişiklikten 30 sn sonra şifreli yedek alır. Hub bozulursa başka
bir bilgisayarda:
```bash
dart run apps/hub/bin/lumen_hub.dart --data-dir ./hub-data restore --from <yedek klasörü>
dart run apps/hub/bin/lumen_hub.dart --data-dir ./hub-data serve --backup-dir <yeni yedek yeri>
```
Eski hub'ın parolası sorulur. Hedef klasör boş olmalıdır. Eski hub bilgisayarı bir daha açılmaz. Hub kapalıyken
tek seferlik yedek: `backup --to <klasör>`.

### SMS gateway telefonu (ADR-041)
```bash
cd apps/sms_gateway
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
flutter test
```
Eşleşme: hub penceresinde `gateway` → telefonda "Hub QR kodunu tara" → SMS izni. Ayrıntı ve hata
nedenleri: `apps/sms_gateway/README.md`.

**Gerçek SMS yalnızca kendi test numaranıza gönderilir.** Velilerin numaralarıyla deneme yapılmaz.
Emülatör SMS gönderemez; gerçek gönderim SIM kartlı telefonla denenir.

### Hub modeli (opsiyonel, Katman 2a, ADR-043)
```bash
./scripts/download-model.sh            # Windows: ./scripts/download-model.ps1
dart run apps/hub/bin/lumen_hub.dart --data-dir ./hub-data serve --ai-model gemma3:4b
```
- Betik Ollama ile `gemma3:4b` modelini indirir. Başka bir model adı da verilebilir:
  `download-model.sh qwen2.5:3b`.
- Ollama kurulu değilse betik hiçbir şey indirmez ve hatasız çıkar. Hub da "yerel model bulunamadı"
  yazar; yapay zekâ görevleri şablonlarla (Katman 1) çalışmaya devam eder.
- Model yalnızca hub bilgisayarında çalışır (`--ollama-url` loopback olmalı). Model dosyaları
  Ollama'nın kendi klasörüne iner; repoya girmez.
- 4B model birkaç GB disk ve bellek ister; en az 8 GB RAM önerilir. Gerçek model denemesi E bilgisayarında yapılır.

### Ş testleri
```bash
(cd packages/core && dart test)        # şablonlar, kimliksizleştirme, SMS uzunluğu ve metinler
(cd apps/hub && dart test)             # gerçek HTTPS hub'larıyla uçtan uca
(cd apps/sms_gateway && flutter test)  # gerçek hub'a karşı eşleşme ve gönderim
```
`apps/hub/test/mdns_test.dart` ve `apps/mobile/test/sync_e2e_test.dart`'taki "gerçek UDP" testleri, çok
noktaya yayını engelleyen ağlarda (bazı macOS ve VPN kurulumları) düşebilir; bu ortamdandır.

### Sık sorunlar
| Belirti | Çözüm |
|---|---|
| `parola yanlış veya anahtar deposu bozulmuş` | Parola yanlış; kurtarılamaz |
| `Hata: port 8443 kullanımda` | Başka bir hub açık; kapatın ya da `--https-port`/`--http-port` verin |
| Telefon hub'ı bulamıyor | Aynı Wi-Fi mı, konuk ağı mı? QR adresi yanlışsa `--advertise <ip>` |
| `Yedek: kapalı` | `--backup-dir` verin |
| `yerel model ... bulunamadı` | Ollama çalışmıyor; şablonlar çalışır |
| Gateway "Hub'a ulaşılamıyor" | Telefon Wi-Fi'da mı, hub açık mı? Mesajlar kuyrukta bekler |

Tam tablo: `apps/hub/README.md`, "Sorun giderme".
