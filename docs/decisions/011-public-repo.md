# ADR-011: Repo public; `main` ruleset ile korunur

- **Durum:** Kabul edildi (kullanıcı kararı, 2026-12-19)
- **Tarih:** 2026-12-19
- **İlgili spesifikasyon:** §12.1

## Bağlam
§12.1 private repo ve korumalı `main` istiyor. GitHub'ın ücretsiz kişisel planında private repolar
için dal koruması / ruleset bulunmuyor.

## Karar
- Repo **public** olarak oluşturulur (§12.1'deki "private" ifadesinden bilinçli sapma).
- `main` bir ruleset ile korunur: doğrudan push yok, PR zorunlu, en az 1 onay, CI (`dart` işi) geçmeli.
- Sırlar repoya hiçbir koşulda girmez; `.gitignore` ve CI'daki `secrets-guard` işi bunu denetler.
- Sahte veri dışında gerçek öğrenci verisi repoya, issue'lara veya test dosyalarına konmaz.

## Sonuçlar
- Kod herkese açıktır; güvenlik "gizli kod"a değil, anahtarların gizliliğine dayanır (zaten doğru model).
