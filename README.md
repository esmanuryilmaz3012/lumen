# Lumen — Çevrimdışı Öncelikli Eğitim Eşitliği Sistemi

Fiziksel, coğrafi, dilsel veya ekonomik engeller yüzünden eğitime erişimi zorlanan öğrencileri,
öğretmen aracılığıyla erken tespit edip desteklemek için tasarlanmış bir sistem.

> **Temel ilke:** İnternet olmadan her şey çalışır. İnternet varsa yapay zeka ile zenginleşir.

## Bileşenler

| Klasör | Ne | Teknoloji |
|---|---|---|
| `apps/hub` | Okul bilgisayarında yerel sunucu, verinin ana kaynağı | Dart + shelf |
| `apps/mobile` | Öğretmen, öğrenci, veli uygulaması | Flutter (Android, iOS) |
| `apps/web` | Hub'dan sunulan öğretmen masaüstü (PWA) | Flutter Web |
| `packages/core` | Risk motoru, olay günlüğü, HLC, roster imzası, SMS, i18n | Saf Dart |

Ayrıntılar: [docs/architecture.md](docs/architecture.md) · Kararlar: [docs/decisions/](docs/decisions/)

## Hızlı başlangıç

```bash
dart pub get
(cd packages/core && dart test)
dart run apps/hub/bin/lumen_hub.dart
```

Kurulum ayrıntıları: [scripts/setup.md](scripts/setup.md) · Katkı kuralları: [CONTRIBUTING.md](CONTRIBUTING.md)

## Durum

Faz 1 (MVP) geliştirme aşamasında. Tamamlananlar:

- [x] Repo iskeleti, CI, ADR'ler
- [x] `packages/core`: risk motoru, Öğrenci Risk Durumu, yoklama, olay günlüğü, HLC, roster imzası, SMS, i18n (tr/ar/en)
- [ ] Hub: kurulum, yerel CA, HTTPS, olay deposu
- [ ] Mobil, Web, SMS gateway, yapay zeka katmanları
