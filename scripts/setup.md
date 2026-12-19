# Geliştirici Kurulumu

## Gereksinimler
- Git
- Flutter (stable). Dart SDK Flutter ile birlikte gelir (Dart ≥ 3.6, pub workspaces için).
- Android geliştirme için Android Studio + SDK (Adım 4'ten itibaren).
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
dart pub get
(cd packages/core && dart test)
(cd apps/hub && dart test)
```
Windows'ta repoyu kısa bir yola klonlayın (ör. `C:\src\lumen`); çok derin yollarda `dart test`
`MAX_PATH` sınırı yüzünden SDK'yı bulamayabilir.

## Hub'ı yerelde çalıştırma
```bash
dart run apps/hub/bin/lumen_hub.dart --data-dir ./hub-data setup
dart run apps/hub/bin/lumen_hub.dart --data-dir ./hub-data serve
```
- `setup` okul adını, admin kullanıcısını, şifre ve PIN'i ve anahtar deposu parolasını sorar.
- `serve` her açılışta parolayı sorar. HTTPS API 8443'te, CA indirme sayfası `http://<ip>:8080/` adresindedir.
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
