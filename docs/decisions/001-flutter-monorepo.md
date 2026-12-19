# ADR-001: Flutter monorepo (mobil, web, hub ortak çekirdek)

- **Durum:** Kabul edildi
- **Tarih:** 2026-12-19
- **İlgili spesifikasyon:** §2.1, §5.1, §12.2

## Bağlam
Aynı olay seti Android, iOS ve web'de aynı risk sonucunu üretmelidir (§16). Bunun en güvenilir yolu,
iş kurallarının tek bir kod tabanında olmasıdır. Hub ise Flutter değil, saf Dart (shelf) sunucusudur.

## Karar
- Tek monorepo: `apps/mobile`, `apps/web` (Flutter), `apps/hub` (Dart shelf), `packages/core`.
- **`packages/core` saf Dart paketidir ve Flutter'a bağımlı değildir.** Böylece hub da aynı çekirdeği
  kullanabilir. Başlıktaki "Flutter monorepo" ifadesi bu açıdan daraltılmıştır.
- Paketler Dart **pub workspaces** (Dart ≥ 3.6) ile tek bir çözümlemede yönetilir. Melos gerekmez.
- Test vektörleri JSON dosyasında tutulur (`packages/core/test/vectors/`); her istemci aynı dosyayı koşturur.
- Repo görünürlüğü için bkz. ADR-011.

## Sonuçlar
- Kurallar tek yerde, platformlar yalnızca arayüz ve entegrasyon içerir.
- Core'a Flutter'a özgü bir şey (ör. `Color`, `Locale`) eklenemez; arayüz eşlemesi uygulamalarda yapılır.
