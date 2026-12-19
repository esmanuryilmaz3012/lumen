# ADR-017: Mobil uygulamada okul yöneticisi (müdür) ekranı

- **Durum:** Kabul edildi
- **Tarih:** 2026-12-19
- **İlgili spesifikasyon:** §3.3, §5.6, §11 (Faz 1 madde 1 ve 3), ADR-010, ADR-014, ADR-015

## Bağlam
§3.3: "Okul yöneticisi (kurulumu yapan kişi) öğretmen hesabı açar." Spesifikasyon bunun nerede
yapılacağını söylemiyor. Adım 3'te hub'a `POST /admin/teachers` ve `POST /classes` eklendi, ama bunları
çağıran bir ekran yoktu. ADR-015 "admin hesabı mobilde kullanılmaz" diyordu. Sonuç: kurulumdan sonra
müdür yeni öğretmen ekleyemiyor, öğretmen de sınıfı olmadığı için giriş yapamıyordu.

Kullanıcı üç seçenek arasından mobil uygulamada yönetici ekranını seçti. Hub bilgisayarında komut ve
tarayıcı yönetim sayfası değerlendirildi (aşağıda).

## Karar
- **Ana ekrana "Okul yöneticisi" kartı eklenir.** Müdür kullanıcı adı, şifre ve PIN ile girer. Giriş her
  zaman hub ile yapılır; yönetici için çevrimdışı PIN girişi yoktur.
- **Cihaza hiçbir şey yazılmaz.** Belirteç yalnızca açık oturumun belleğinde durur. Çıkışta (geri tuşu veya
  "Çıkış yap") `POST /auth/logout` ile hub'da da geçersiz kılınır. Bu, ADR-015'teki "admin hesabı mobilde
  kullanılmaz" kararının yerini alır: admin mobilde kullanılır ama mobilde saklanmaz.
- **Yönetici ne yapar:** öğretmen hesabı açar, sınıf açar (en az bir öğretmenle), var olan sınıfa öğretmen
  atar. Öğrenci ve veli verisini görmez; roster ve olay uç noktaları hâlâ yalnızca sınıfın öğretmenine
  açıktır (ADR-010).
- **Hub'a eklenenler:**
  - `GET /admin/teachers`: öğretmen hesapları (şifre/PIN özeti olmadan).
  - `POST /classes/{id}/teachers` `{teacherId}`: öğretmeni sınıfa ekler, roster'ı yeni sürümle imzalar.
    Öğretmen zaten sınıftaysa hiçbir şey değişmez.
  - Alınmış kullanıcı adı artık `409 username_taken` döner (önceden genel `400`), ekran bunu kendi dilinde
    gösterebilsin diye.
  - Sınıf açarken ve atarken yalnızca öğretmen hesapları kabul edilir; yönetici kendini sınıfa ekleyemez.
- **Yanlış giriş kartı:** öğretmen kartından yönetici, yönetici kartından öğretmen girmeye çalışırsa
  "Bu hesap bu giriş için değil" mesajı gösterilir (önceden "roster'da yok" deniyordu).
- Kullanıcı adı, şifre ve PIN kuralları (ADR-014) cihazda da denetlenir, hata mesajı seçili dilde çıksın diye.
  Son söz hub'dadır.

## Sonuçlar
- Müdür kurulumdan sonra telefondan öğretmen ve sınıf yönetebilir; ilk kurulum hâlâ hub bilgisayarında
  (`lumen_hub setup`).
- Kayıp ya da çalınan telefonda yönetici bilgisi kalmaz. Bedeli: yönetici her seferinde şifre girer ve hub'a
  bağlı olmak zorundadır. Yönetim işleri zaten hub'da yapıldığı için bu kabul edilebilir.
- Henüz yok: öğretmen hesabını kapatma, şifre/PIN sıfırlama, sınıftan öğretmen çıkarma, sınıf silme.
  Bunlar ayrı bir iş olarak eklenecek.

## Değerlendirilen alternatifler
- **Hub bilgisayarında komut** (`lumen_hub ogretmen-ekle`): en hızlısı, ama müdürün terminal kullanması
  okulda gerçekçi değil.
- **Hub'ın tarayıcıda açılan yönetim sayfası:** Adım 7'deki web'in bir parçasını öne çeker; tarayıcının
  okul sertifikasına güvenmesi gerekir. Kurulumda yaşanan sertifika uyarısı sorunu tekrar çıkardı.
  Web istemcisi gelince aynı uçlar orada da kullanılabilir.
