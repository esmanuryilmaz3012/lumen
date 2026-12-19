# ADR-008: Risk eşikleri, trend düzeltmesi ve Öğrenci Risk Durumu

- **Durum:** Kabul edildi
- **Tarih:** 2026-12-19
- **İlgili spesifikasyon:** §7, §16

## Karar
Eşikler §7'deki gibidir ve `risk.json` (`RiskConfig`) ile yapılandırılır:

| Parametre | Yeşil (0) | Sarı (1) | Kırmızı (2) |
|---|---|---|---|
| Devamsızlık (gün, hak 30) | 0–10 | 11–20 | ≥ 21 |
| Sınav ortalaması (%) | ≥ 75 | 50–74,99 | < 50 |
| Veli görüşmesi (dönem) | ≥ 10 | 5–9 | 0–4 |

Genel skor üç puanın ortalamasıdır: `< 0,5` YEŞİL, `0,5 ≤ s < 1,5` SARI, `≥ 1,5` KIRMIZI.

**Risk fonksiyonunun girdileri yalnızca bu üç parametredir** (`RiskInputs` sınıfında başka alan yoktur).

## Varsayımlar (belirsiz noktalar)
1. **Skor kesir olarak tutulur** (`scoreNumerator / scoreDenominator`). 0,5 ve 1,5 sınırları tam sayı
   aritmetiğiyle karşılaştırılır (`2·pay < payda`, `2·pay < 3·payda`); kayan nokta hatası yoktur.
2. **0,5 ve 1,5 skorları:** Üç parametre varken ortalama yalnızca 0, ⅓, ⅔, 1, 1⅓, 1⅔, 2 olabilir;
   bu sınırlara tam olarak düşülmez. Sınır testleri iki yoldan yapılır: (a) `classifyOverall(double)`
   doğrudan 0,5 ve 1,5 ile; (b) sınav verisi yokken payda 2 olduğundan 1/2 = 0,5 ve 3/2 = 1,5
   gerçekten oluşur ve test vektörlerinde yer alır.
3. **Sınav verisi yoksa** parametre "veri yok" sayılır ve ortalamaya katılmaz (payda 2). Gösterimde
   "Sınav yok" yazar. Gerekçe: hiç sınav yapılmamış olması öğrencinin riskini göstermez; sahte alarm üretmeyiz.
4. **Devamsızlık trendi:** son 14 gün (bugün dahil) devamsızlığı, önceki 14 güne göre **kesin artmışsa** +1.
5. **Sınav trendi:** son sınav notu, önceki sınavların ortalamasından **10 puandan fazla** düşükse +1.
   (Tam 10 puan düşüş trend sayılmaz.) En az iki sınav gerekir.
6. Trend eklemesi parametre puanını en fazla 2'ye çıkarır; `trendEnabled: false` ile kapatılır.
7. Skor gösterimi iki ondalıktır: Türkçe "1,33", İngilizce/Arapça "1.33".

## Öğrenci Risk Durumu (kullanıcı kararı)
Her öğrenci için `StudentRiskStatus` üretilir: öğrenci id, üç ayrı ışık, genel ışık, skor ve açıklama
anahtarları (ör. `risk.reason.absence_high`). Öğretmen profilinde üç ışık + genel ışık + skor;
öğrenci ve veli ekranında genel ışık + kısa açıklama gösterilir. Başlık anahtarı: `risk.status.title`.
Uygulama dili "otomatik uyarı" değil "öneri"dir (`risk.disclaimer`).

## Spesifikasyondan sapma (kullanıcı kararı, 2026-12-19)
§7'deki "Cinsiyet, etnik köken, göçmen statüsü, din ve bölge girdi olarak alınmaz. **Bu bir test ile
doğrulanır.**" cümlesinin test kısmı ve §16'daki ilgili kabul kriteri **kaldırılmıştır**. Ayrı bir
adalet testi yazılmaz; yerine Öğrenci Risk Durumu gösterimi gelir. Girdi kısıtı ise yapısal olarak
korunur: `RiskInputs` yalnızca üç parametreyi taşır ve bu ADR ile CONTRIBUTING.md başka girdi eklenmesini yasaklar.
Faz 2 adalet ekranı (§10) kapsamda kalır.
