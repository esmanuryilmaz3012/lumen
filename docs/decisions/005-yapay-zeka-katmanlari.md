# ADR-005: Yapay zeka katmanları ve şablon önceliği

- **Durum:** Kabul edildi
- **Tarih:** 2026-12-19
- **İlgili spesifikasyon:** §4

## Karar
- **Katman 1 (kural + şablon) her zaman çalışır** ve her yapay zeka görevinin varsayılan çıktısıdır.
  Model çalışmasa da ekran boş kalmaz.
- Katman 2a (hub modeli, ör. Ollama + Gemma) Faz 1'de opsiyoneldir; yoksa atlanır.
- Katman 2b (cihaz içi) ve Katman 3 (bulut Gemini) Faz 2'dedir.
- Her çıktıda kaynak etiketi görünür: `ai.source.template | hubModel | deviceModel | cloud`.
- Model çıktısı JSON şemasıyla istenir ve doğrulanır; doğrulama başarısızsa şablon çıktısı kullanılır.
- Modele giden veri kimliksizleştirilir: isim, TC, telefon yerine öğrenci kodu.
- Yapay zeka çıktısı öğretmen onayı olmadan öğrenciye veya veliye gitmez.
- Devamsızlık nedeni yalnızca "öneri listesi"dir; sağlık veya aile durumu hakkında çıkarım yapılmaz ve saklanmaz.

## Sonuçlar
- Türkçe ve Arapça model kalitesi Adım 9'da ölçülmeden Katman 2a varsayılan olarak açılmaz.
