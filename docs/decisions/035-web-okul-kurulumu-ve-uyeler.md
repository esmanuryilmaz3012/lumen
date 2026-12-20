# ADR-035: Web'de okul kurulum sihirbazı, Üyeler sekmesi ve Arapça denetimi

- **Durum:** Kabul edildi
- **Tarih:** 2026-12-20
- **İlgili kararlar:** ADR-017 (mobilde okul yöneticisi), ADR-030 (web masaüstü),
  ADR-042 (müdür risk görünümü, davet yenileme)

## Bağlam
Spesifikasyon §5.5 web'de bir kurulum sihirbazı ister ("hub ilk kurulum ekranı burada da erişilebilir").
Hub'ın ilk kurulumu (anahtar deposu parolası, yerel CA, admin) komut satırındadır ve hub kurulmadan web
sunulamaz. Mobilde müdür ekranları ve öğretmenin üye ekranı vardır; web'de yoktu. Adım 11 her ekranın
Arapçada (sağdan sola) denetlenmesini ister.

## Karar (kullanıcı onayıyla)
- **Kurulum sihirbazı = okul kurulumu.** Giriş ekranındaki "Okul kurulumu (müdür)" bağlantısı müdür
  girişine götürür. Sihirbaz üç adımdır: öğretmen hesapları → sınıflar ve öğretmen atama → sonraki
  adımlar. Var olan hub uçlarıyla (`/admin/teachers`, `/classes`, `/classes/{id}/teachers`); yeni hub
  ucu gerekmedi.
- Hub'ın kendi ilk kurulumu komut satırında kalır (`lumen_hub setup`). Tarayıcıdan ilk kurulum Ş'nin bir
  "kurulum modu" yazmasını gerektirirdi; seçilmedi.
- **Müdür oturumu saklanmaz:** belirteç yalnızca bellekte; tarayıcıya hesap, PIN özeti ya da veri
  yazılmaz. Hub kimliği öğretmen girişindeki gibi sabitlenir (aynı hub denetimi). Öğrenci bilgisi
  sihirbazda görünmez.
- Kullanıcı adı ve şifre kuralları hub'ınkinin aynısıdır (mobil ile aynı); hata metni dile göre
  gösterilsin diye tarayıcıda da denetlenir. Kesin denetim hub'dadır.
- **Üyeler sekmesi** sınıf ekranındadır: öğrenci/veli ekleme ve çıkarma, davet kodu yenileme, veli dili
  ve iletişim tercihi, SMS velisinin numarası. Davet kodu yalnızca bir kez gösterilir, saklanmaz. Numara
  yalnızca maskeli görünür. Roster değişikliğinden sonra eşitleme yapılır; yerel roster yalnızca hub
  imzalı yeni sürümle değişir. Hub bağlantısı gerekir.
- **Arapça denetimi:** `test/rtl_test.dart` her ekranı (giriş, müdür girişi, sihirbaz, sınıflar, altı
  sekme, öğrenci penceresi ve YZ kartı, aktarım ekranı, veli diyaloğu) Arapçada 800 ve 1440 piksel
  genişlikte çizer; yön `rtl` olmalı, taşma testi düşürür. Tarayıcıda da gözle denetlendi.
- Denetimde bulunan hata: harf içermeyen telefon numarası Arapçada ters diziliyordu ("+90 5**" →
  "**5 90+"). Web'in metin motoru yön yalıtım işaretlerini (LRI/PDI) uygulamadığı için numara ayrı bir
  metin olarak sabit soldan sağa yönle çizilir (`PhoneText`).

## Sonuçlar
- Okul, hub kurulduktan sonra tamamen web'den kurulabilir: müdür öğretmenleri ve sınıfları, öğretmenler
  öğrencileri ve velileri ekler.
- Yeni ekranlar `rtl_test.dart`'a eklenmelidir.
