# apps/hub — Lumen Hub (Dart shelf)

Okul bilgisayarında (Windows, macOS, Linux) çalışan yerel sunucu; tüm verinin ana kaynağı.

```bash
dart run bin/lumen_hub.dart     # http://127.0.0.1:8080/health
dart test
```

Adım 3'te eklenecekler: ilk kurulum (admin hesabı), yerel CA (ECDSA P-256), Ed25519 roster imza
anahtarı, şifreli anahtar deposu, HTTPS, mDNS duyurusu, olay deposu, roster yayını ve web uygulamasını sunma.
Anahtarlar `apps/hub/secrets/` altında tutulur ve repoya girmez.
