# Katkı Rehberi

## Dal ve PR akışı
- `main` korumalıdır: doğrudan push yoktur.
- Her iş `feature/<kisa-ad>` (veya `fix/<kisa-ad>`, `docs/<kisa-ad>`) dalında yapılır.
- Birleşme yalnızca Pull Request ile, **en az 1 onay** ve **yeşil CI** ile olur.
- **`packages/core` değişikliklerinde iki modül sahibinin onayı gerekir** (§12.3). GitHub CODEOWNERS
  yalnızca "en az bir sahip" kuralını zorunlu kılabildiği için bu kural incelemecilerin sorumluluğundadır.
  PR şablonundaki kutu işaretlenmeden core PR'ı birleştirilmez.

## Commit mesajları (Conventional Commits)
`feat:`, `fix:`, `docs:`, `test:`, `chore:`, `refactor:`, `ci:`

Örnek: `feat(core): yoklama çakışmasında son HLC kazanır`

## Yerelde CI ile aynı kontroller
```bash
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
(cd packages/core && dart test)
(cd apps/hub && dart test)
```

> **Windows notu:** Repo çok derin bir klasördeyse `dart test` SDK'yı bulamayabilir
> (`MAX_PATH` sınırı). Repoyu kısa bir yola alın (ör. `C:\src\lumen`) veya `subst L: <repo>` kullanın.

## Kurallar
- Sırlar (anahtar, `.env`, CA dosyaları) repoya girmez.
- Büyük model dosyaları repoya girmez: `scripts/download-model.*` kullanılır.
- Mimari kararlar `docs/decisions/` altında ADR olarak yazılır.
- Risk motorunun girdileri yalnızca devamsızlık, sınav ve veli görüşmesidir; başka girdi eklenmez.
- Kullanıcıya görünen her metin `packages/core/lib/src/i18n/keys.dart` içindeki anahtarlardan gelir
  ve üç dilde (tr, ar, en) bulunur.

## Etiketler
`faz-1`, `faz-2`, `mobil`, `web`, `hub`, `ai`, `sms`, `senkron`, `guvenlik`
