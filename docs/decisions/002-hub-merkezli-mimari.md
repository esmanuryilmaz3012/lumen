# ADR-002: Hub merkezli mimari; bulut opsiyonel

- **Durum:** Kabul edildi
- **Tarih:** 2026-12-19
- **İlgili spesifikasyon:** §1, §2.1

## Bağlam
Hedef okulların internet bağlantısı yok veya güvenilmez. Velilerin bir kısmının akıllı telefonu yok.

## Karar
- Okul bilgisayarındaki **Lumen Hub** verinin ana kaynağıdır; internet gerektirmez.
- Cihazlar hub ile LAN üzerinden eşitler; hub yoksa QR veya `.lumen` dosyasıyla eşler arası eşitlenir.
- Bulut bu sürümde yoktur. Faz 2'de yalnızca yedekleme ve merkezi Gemini erişimi için eklenebilir;
  API anahtarı yalnızca hub'da tutulur, istemci build'lerine girmez (CI'da kontrol edilir).
- Hub bozulursa bir **öğretmen cihazı** yedek hub olarak atanabilir (bkz. ADR-010).

## Sonuçlar
- Tüm Faz 1 akışları internet olmadan çalışmak zorundadır; her özellik bu ölçütle kabul edilir.
- Hub'ın kurulumu ve anahtar yedeği okul yöneticisinin sorumluluğundadır; belgelenmelidir.
