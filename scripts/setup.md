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

### Öğretmen ekranları
Öğretmen girişinden sonra ana ekranda "Sınıflarım" listesi çıkar. Sınıfa dokununca öğrenciler en
riskli olan üstte sıralanır; "Yoklama" ve "Sınavlar" düğmeleri oradadır. Öğrenciye dokununca profil
trafik ışığıyla açılır (ADR-018). Yoklama, not ve görüşme çevrimdışı kaydedilir; "Eşitle" ile hub'a
gider. "Öğrenciler ve veliler" ekranında ekleme/çıkarma yalnızca hub'a bağlıyken açıktır; eklenen
kişinin davet kodu bir kez gösterilir. "İçerik" ekranında ödev ve ders notu (YouTube linki
isteğe bağlı) eklenir. Risk bileşenleri `packages/lumen_ui`'dadır, testleri:
`cd packages/lumen_ui; flutter test`.

### Öğrenci ve veli ekranları
Öğrenci veya veli, öğretmenin verdiği davet koduyla "Davet koduyla etkinleştir" adımından girer.
Öğrenci sade bir ekran görür: tek büyük trafik ışığı ve kısa açıklama, devamsızlık ve kalan hakkı
(30 gün), ödevler ve ders notları. Veli öğretmenle aynı risk görünümünü, devamsızlık analizini,
sınav sonuçlarını, ödevleri ve ders notlarını görür; birden çok çocuğu varsa üstten seçer
(ADR-019). Her iki ekranın üstünde verinin hangi ana kadar güncel olduğu yazar. Veri cihazdaki
kesitten gelir; hub olmadan da açılır, "Eşitle" ile yenilenir. Açıklamaların altındaki
"Kaynak: Şablon" etiketi metnin model değil kural ile üretildiğini söyler.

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

### Okul CA'sına güven (bilgisayar başına bir kez)
Çevrimdışı mod (service worker) yalnızca güvenilen HTTPS'te çalışır (ADR-009). Sertifika uyarısını
geçmek yetmez; CA'nın Windows'a eklenmesi gerekir.
1. `http://<hub-ip>:8080/` adresinden **Android / Windows (.crt)** düğmesiyle `lumen-ca.crt` dosyasını indirin.
2. Parmak izini denetleyin. Çıkan değer, `serve` çıktısındaki ve CA sayfasındaki
   `CA parmak izi` ile aynı olmalı (iki nokta üst üste olmadan):
   ```powershell
   (Get-FileHash .\lumen-ca.crt -Algorithm SHA256).Hash
   ```
3. Yalnızca kendi Windows hesabınız için ekleyin (yönetici yetkisi gerekmez; Windows bir onay
   penceresi gösterir):
   ```powershell
   Import-Certificate -FilePath .\lumen-ca.crt -CertStoreLocation Cert:\CurrentUser\Root
   ```
4. Tarayıcıyı tamamen kapatıp açın. Durum çubuğunda "Çevrimdışı kullanıma hazır" görünmelidir.

Geliştirmede `http://localhost:<port>/` de güvenli bağlam sayılır; CA eklemeden denenebilir.

### Testler
```powershell
cd apps/web
flutter test
```
Testler gerçek hub API'siyle süreç içinde (ağsız) konuşur: giriş, roster kuralları, PIN kilidi,
toplu yoklama, eşitleme, risk tablosunun core ile aynı sonucu vermesi, sınav içe aktarma (CSV, Excel),
SMS kuyruğu, sınıf raporu ve iki tarayıcı arasında `.lumen` aktarımı.

### Sahte veri
Deneme için uydurma verili bir hub (2 sınıf, 50 öğrenci, her risk rengi):
```powershell
dart run scripts/seed-data/bin/seed.dart --data-dir ./demo/hub-data
dart run apps/hub/bin/lumen_hub.dart --data-dir ./demo/hub-data serve
```
Betik parolaları ve PIN'leri sorar, hiçbir yere yazmaz. Ayrıntılar: `scripts/seed-data/README.md`.
`hub-data/` klasörleri `.gitignore`'dadır; repoya girmez.

## Hub, SMS, YZ (Ş)

### Hub'ı yerelde çalıştırma
```bash
dart run apps/hub/bin/lumen_hub.dart --data-dir ./hub-data setup
dart run apps/hub/bin/lumen_hub.dart --data-dir ./hub-data serve
```
- `setup` okul adını, admin kullanıcısını, şifre ve PIN'i ve anahtar deposu parolasını sorar.
- `serve` her açılışta parolayı sorar. HTTPS API 8443'te, CA indirme sayfası `http://<ip>:8080/` adresindedir.
- `serve` ve `pairing` eşleşme QR'ını terminale çizer; mobil uygulama bunu "Okul kurulumu (Hub)" ekranında tarar.
- `hub-data/` `.gitignore`'dadır. Ayrıntılar: `apps/hub/README.md`, ADR-009, ADR-013, ADR-014.
- Windows `curl` okul CA'sında iptal denetimi yapamaz: `curl --ssl-no-revoke --cacert ca.pem https://127.0.0.1:8443/health`.
- **Sabit IP önerilir.** Modemin DHCP ayarlarından hub bilgisayarına sabit bir adres ayırın. Adres
  değişirse telefonlar hub'ı yerel ağda (mDNS) yeniden bulur. Ancak hub'ın sertifikası yeni adresi ancak
  hub yeniden başlatılınca içerir (ADR-016).
- **mDNS (UDP 5353).** `serve` hub'ı `_lumen._tcp` olarak duyurur. Windows Güvenlik Duvarı ilk açılışta
  izin isteyebilir: "Özel ağlar"a izin verin. Port açılamazsa hub uyarı yazar ve çalışmaya devam eder;
  telefonlar QR ile eşleşir. Kapatmak için `serve --no-mdns`.
- **Emülatör:** Android emülatörünün NAT ağı çok noktaya yayını geçirmez. Emülatörde hub arama boş
  döner, `adb reverse` ile 127.0.0.1 kullanılır. mDNS gerçek telefonla aynı Wi-Fi'da denenir.

Hub internet gerektirmez.

### Hub modeli (opsiyonel, Katman 2a)
```powershell
./scripts/download-model.ps1
```
Model dosyaları repoya girmez.
