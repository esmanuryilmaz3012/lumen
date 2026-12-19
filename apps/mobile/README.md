# apps/mobile — Flutter (Android, iOS)

Adım 4'te `flutter create` ile oluşturulacak. Planlanan içerik:

- Şifreli yerel veritabanı (SQLCipher)
- Ana ekran: Öğretmen / Öğrenci / Veli kartları, "Okul kurulumu (Hub)", "Eşitle", ağ durumu
- **Genel dil butonu** her ekranın üst çubuğunda (tr, ar, en); Arapça'da sağdan sola düzen
- Roster tabanlı giriş (`VerifiedRoster`), çevrimdışı PIN, 5 dk kilit, 30 günlük belirteç
- Öğretmen ekranları, Öğrenci Risk Durumu trafik ışığı, öğrenci ve veli ekranları

Tüm iş kuralları `packages/core` içindedir; bu uygulama yalnızca arayüz ve platform entegrasyonudur.
