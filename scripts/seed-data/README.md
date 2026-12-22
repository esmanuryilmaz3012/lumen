# Sahte okul verisi (seed-data)

Deneme ve sunum için uydurma verili bir hub kurar (A-2, ADR-033). **Tüm adlar ve telefon numaraları
uydurmadır**; gerçek okul verisiyle kullanılmaz.

## Kullanım
Depo kökünden, boş bir klasörle:
```powershell
dart run scripts/seed-data/bin/seed.dart --data-dir ./demo/hub-data
dart run apps/hub/bin/lumen_hub.dart --data-dir ./demo/hub-data serve
```
Sonra web'de denenecek akış: `scripts/setup.md` → "Web (A)" → "Uçtan uca deneme".
- `--demo`: hiçbir şey sormaz; ana [README](../../README.md#demo-giriş-bilgileri)'deki herkese açık giriş
  bilgilerini ve davet kodlarını kullanır. Aşağıdaki maddeler `--demo` kullanılmadığında geçerlidir.
- Betik hub anahtar deposu parolasını, müdür (admin) şifresi ve PIN'ini, deneme öğretmenlerinin şifresi
  ve PIN'ini sorar. Bunlar hiçbir dosyaya yazılmaz; belgelerde de yer almaz. Hub parolası
  `LUMEN_HUB_PASSPHRASE` ortam değişkeninden de okunabilir (yalnızca geliştirme).
- Kullanıcı adları: müdür `mudur`, öğretmenler `ogretmen1` (5-A) ve `ogretmen2` (5-B).
- `--today YYYY-AA-GG`: verinin biteceği gün (varsayılan bugün). Dönem core'daki `termFor`'dan gelir;
  yoklama dönem başından bu güne kadardır.
- `hub-data/` klasörleri `.gitignore`'dadır.

## Üretilen veri
Sabit tohumla üretilir; her çalıştırmada aynı okul çıkar.
- 1 okul, 2 sınıf, 2 öğretmen; sınıf başına 25 öğrenci ve birer veli.
- Velilerin bir kısmı "SMS ile bilgilendir" tercihli ve uydurma numaralı (`0500 000 …`, operatöre
  ayrılmamış önek). Bunların çoğu SMS rızası vermiş, birkaçı vermemiş (SMS kuyruğunda "rıza yok"
  görünür). Birkaç veli Arapça konuşur (SMS metni Arapça gider).
- Dönem boyunca yoklama, 4 sınav ("1. Yazılı"…), veli görüşmeleri.
- Her sınıfta öğrenciler dört örüntüye bölünür: 10 yeşil, 6 sarı, 5 kırmızı ve 4 **trend** öğrenci
  (dönem iyi geçmiş, ama son iki haftada devamsızlık artmış ve son sınav belirgin düşük; trend
  düzeltmesi görünür).

## Testler
```powershell
cd scripts/seed-data
dart test
```
Aynı tohumun aynı okulu verdiğini, numaraların geçerli ve uydurma olduğunu, kurulan hub'da her rengin
ve trend düzeltmesinin göründüğünü denetler.
