# Sahte okul verisi (seed-data)

Adım 12'de bir Dart betiği olarak eklenecek. Üreteceği veri:

- 1 okul, 2 sınıf, 2 öğretmen
- Sınıf başına 25 öğrenci ve velileri (bir kısmı "SMS ile bilgilendir" tercihli)
- Dönem boyunca yoklama, 4 sınav, veli görüşmeleri
- Her risk rengini (yeşil, sarı, kırmızı) ve trend düzeltmesini gösteren öğrenciler

Tüm isimler ve telefon numaraları uydurmadır. Çıktı, `packages/core` olay biçiminde bir günlük
dosyasıdır ve hub'a içe aktarılabilir.
