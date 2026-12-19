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
   `JAVA_HOME` bir JDK'yı (17 veya üstü) göstermelidir.
3. Lisansların Flutter tarafından da görüldüğünü doğrulayın:
   ```powershell
   flutter doctor --android-licenses
   ```
4. Flutter'a SDK yerini gösterin ve denetleyin:
   ```powershell
   flutter config --android-sdk "$env:USERPROFILE\Android\Sdk"
   flutter doctor
   ```
5. Emülatör (isteğe bağlı):
   ```powershell
   & "$env:USERPROFILE\Android\Sdk\cmdline-tools\latest\bin\avdmanager.bat" create avd -n lumen -k "system-images;android-36;google_apis;x86_64"
   flutter emulators --launch lumen
   ```
   Emülatörden bilgisayardaki hub'a `10.0.2.2` adresiyle ulaşılır. "Okul kurulumu (Hub)" →
   "Elle gir": adres `10.0.2.2`, parmak izi `lumen_hub pairing` çıktısındaki `caFingerprint`.

## Mobil uygulamayı çalıştırma
```bash
cd apps/mobile
flutter run            # bağlı telefon veya emülatör
flutter build apk --debug
```

## Hub'ı yerelde çalıştırma
```bash
dart run apps/hub/bin/lumen_hub.dart --data-dir ./hub-data setup
dart run apps/hub/bin/lumen_hub.dart --data-dir ./hub-data serve
```
- `setup` okul adını, admin kullanıcısını, şifre ve PIN'i ve anahtar deposu parolasını sorar.
- `serve` her açılışta parolayı sorar. HTTPS API 8443'te, CA indirme sayfası `http://<ip>:8080/` adresindedir.
- `serve` ve `pairing` eşleşme QR'ını terminale çizer; mobil uygulama bunu "Okul kurulumu (Hub)" ekranında tarar.
- `hub-data/` `.gitignore`'dadır. Ayrıntılar: `apps/hub/README.md`, ADR-009, ADR-013, ADR-014.
- Windows `curl` okul CA'sında iptal denetimi yapamaz: `curl --ssl-no-revoke --cacert ca.pem https://127.0.0.1:8443/health`.

Hub internet gerektirmez.

## Sahte veri
`scripts/seed-data/` — bkz. oradaki README.

## Hub modeli (opsiyonel, Katman 2a)
```powershell
./scripts/download-model.ps1
```
Model dosyaları repoya girmez.
