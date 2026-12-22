# Lumen

**Çevrimdışı öncelikli eğitim eşitliği sistemi**

Lumen, eğitime erişimi zorlaşan öğrenciyi öğretmenin erken fark etmesine yardım eder. Merkezinde okulun
kendi bilgisayarında çalışan **Lumen Hub** vardır: yoklama, sınav ve veli görüşmesi kayıtları burada
toplanır, telefonlar ve web paneli buraya bağlanır. İnternet bağlantısı gerekmez, okulun yerel ağı yeter.
Bu sistemde yapay zeka sistemi zenginleştiren bir araçtır. Ana hedefimiz ise öğretmenlerimizi sistemin
kilit noktasına koymak ve eğitim sürecine uzak kalmış ebeveynlerle devamlı iletişimde kalmalarını
sağlayarak öğrencileri sisteme ve ülkemize geri kazandırabilmektir.

**[⬇ Android uygulamasını indir (Lumen.apk)](https://github.com/esmanuryilmaz3012/lumen/releases/latest/download/Lumen.apk)**
· [Kurulum](#kurulum) · [Demo giriş bilgileri](#demo-giriş-bilgileri) · [Dikkat edilmesi gerekenler](#dikkat-edilmesi-gerekenler) · [Teknolojiler](#kullanılan-teknolojiler)

![Web panelinde bir sınıfın risk ışıkları](docs/images/web-risk.png)

| Öğretmen | Öğrenci | Veli (Arapça) |
|:---:|:---:|:---:|
| <img src="docs/images/ogretmen.png" width="230" alt="Öğretmen uygulamasında öğrenci risk durumu"> | <img src="docs/images/ogrenci.png" width="230" alt="Öğrencinin kendi durum ekranı"> | <img src="docs/images/veli-arapca.png" width="230" alt="Velinin Arapça ekranı"> |

*Ekranlardaki bütün kişiler ve veriler uydurmadır.*

## Neler yapar?

- **Risk ışığı:** Devamsızlık, sınav ortalaması ve veli görüşmesi sayısından her öğrenci için yeşil, sarı
  veya kırmızı ışık ve gerekçesi üretilir. Bu bir öneridir; son karar öğretmenindir.
- **Çevrimdışı kayıt:** Öğretmen yoklama, not ve görüşmeyi bağlantı yokken de kaydeder. Kayıtlar hub'a
  ulaşılınca eşitlenir.
- **Herkese kendi ekranı:** Müdür, öğretmen, öğrenci ve veli yalnızca kendi yetkisindeki bilgiyi görür.
- **Veliye SMS:** Akıllı telefonu olmayan veliye, rızası varsa ve öğretmen onaylarsa SMS gider.
- **Yapay zekâ desteği:** Sınav analizi, devamsızlık kontrol listesi ve veli mesajı taslağı hazırlar.
  API anahtarı gerekmez.
- **Üç dil:** Türkçe, Arapça (sağdan sola) ve İngilizce.

## Nasıl çalışır?

```mermaid
flowchart LR
  T["Öğretmen telefonu"] <--> HUB
  W["Web paneli<br/>(tarayıcı)"] <--> HUB
  O["Öğrenci ve veli<br/>telefonları"] <--> HUB
  HUB["Lumen Hub<br/>(okul bilgisayarı)"] --> G["SMS gateway<br/>(SIM kartlı telefon)"]
  G --> V["SMS alan veli"]
```

Bütün cihazlar aynı hub'ın verisini kullanır. Telefondan girilen yoklama, eşitlemeden sonra web
panelinde de görünür.

## Kurulum

### Gerekenler

| Ne | Ne için |
|---|---|
| Windows, macOS veya Linux bilgisayar | Hub |
| [Git](https://git-scm.com/downloads) ve [Flutter](https://docs.flutter.dev/get-started/install) (önerilen sürüm 3.50.3, Dart birlikte gelir) | Hub'ı ve web panelini hazırlamak |
| Android 7.0 veya üstü telefon | Mobil uygulama |
| Wi-Fi ağı | Hub ile telefonları buluşturmak |

İnternet yalnızca kurulum sırasında, dosyaları indirmek için gerekir.

### 1. Projeyi indirin

Windows'ta `C:\lumen` gibi kısa bir klasör kullanın; uzun yollarda derleme hata verebilir.

```powershell
git clone https://github.com/esmanuryilmaz3012/lumen.git C:\lumen
cd C:\lumen
flutter pub get
```

### 2. Web panelini derleyin

```powershell
cd apps/web
dart run tool/build.dart
cd ../..
```

### 3. Hub'ı kurun

Aşağıdaki iki yoldan **birini** seçin.

**Denemek için, uydurma verilerle** (2 sınıf, 50 öğrenci):

```powershell
dart run scripts/seed-data/bin/seed.dart --data-dir ./demo/hub-data --demo
dart run apps/hub/bin/lumen_hub.dart --data-dir ./demo/hub-data serve
```

İlk komut birkaç dakika sürebilir. İkinci komut hub parolasını sorar: `demo-anahtar-deposu-parolasi`.
Hazır hesaplar ve davet kodları [Demo giriş bilgileri](#demo-giriş-bilgileri) bölümündedir.

**Kendi okulunuz için, boş olarak:**

```powershell
dart run apps/hub/bin/lumen_hub.dart --data-dir ./hub-data setup
dart run apps/hub/bin/lumen_hub.dart --data-dir ./hub-data serve --backup-dir ./hub-yedek
```

`serve` komutunun penceresi açık kaldığı sürece hub çalışır. Pencerede hub'ın adresi, CA parmak izi ve
telefonların okutacağı **QR kodu** görünür. Windows güvenlik duvarı sorarsa **Özel ağlar**'a izin verin.

### 4. Web panelini açın

1. Tarayıcıda (Chrome veya Edge) `https://<hub-ip>:8443/` adresini açın. `<hub-ip>`, hub penceresinde yazan
   adrestir.
2. Tarayıcı ilk açılışta sertifika uyarısı verir, çünkü sertifikayı okulun kendi hub'ı üretir. Uyarıyı
   kaldırmak ve çevrimdışı kullanımı açmak için
   [okul sertifikasını bilgisayara ekleyin](scripts/setup.md#okul-casına-güven-bilgisayar-başına-bir-kez).
3. Müdür, **Okul kurulumu (müdür)** ile girip öğretmenleri ve sınıfları ekler. Öğretmenler öğrenci ve
   velileri **Üyeler** sekmesinden ekler.

### 5. Telefona kurun

1. Telefonu hub bilgisayarıyla **aynı Wi-Fi ağına** bağlayın.
2. [Lumen.apk](https://github.com/esmanuryilmaz3012/lumen/releases/latest/download/Lumen.apk) dosyasını
   indirip açın. Android sorarsa bu kaynaktan yüklemeye izin verin.
3. Uygulamada **Okul kurulumu (Hub)** → **QR kodu tara** adımıyla hub penceresindeki kodu okutun. Kod
   okunmazsa **Ağdaki hub'ları ara** seçeneğini kullanın veya adresi ve parmak izini elle girin.
4. Giriş yapın:

| Kim | Nasıl girer |
|---|---|
| Öğretmen ve müdür | Kullanıcı adı, şifre ve PIN |
| Öğrenci ve veli | Öğretmenin verdiği 6 haneli davet kodu (7 gün geçerli, tek kullanımlık) |

### İsteğe bağlı eklentiler

- **SMS:** SIM kartlı ayrı bir Android telefona gateway uygulaması kurulur:
  [apps/sms_gateway/README.md](apps/sms_gateway/README.md)
- **Yerel yapay zekâ modeli:** Ollama ile hub bilgisayarında çalışır:
  [scripts/setup.md](scripts/setup.md#hub-modeli-opsiyonel-katman-2a-adr-043)

## Demo giriş bilgileri

Sistemi hesap açmadan incelemek için hazır girişler. Yalnızca kendi bilgisayarınızda
[`--demo` ile kurduğunuz hub'da](#3-hubı-kurun) çalışırlar.

**Müdür ve öğretmenler** (web paneli ve telefon)

| Kim | Kullanıcı adı | Şifre | PIN |
|---|---|---|---|
| Müdür | `mudur` | `admin-sifresi` | `9876` |
| 5-A öğretmeni | `ogretmen1` | `ogretmen-sifre` | `1234` |
| 5-B öğretmeni | `ogretmen2` | `ogretmen-sifre` | `1234` |

**Öğrenci ve veli davet kodları** (telefon)

| Kim | Sınıf | Davet kodu |
|---|---|---|
| Öğrenci Aylin Koç | 5-A | `510001` |
| Öğrenci Eren Yazıcı | 5-A | `510002` |
| Öğrenci Emir Bulut | 5-B | `520001` |
| Öğrenci Selin Ilgaz | 5-B | `520002` |
| Umut Güneş'in velisi | 5-A | `510011` |
| Ozan Sarı'nın velisi (Arapça) | 5-A | `510012` |
| Aylin Erdem'in velisi | 5-B | `520011` |
| Nehir Işık'ın velisi (Arapça) | 5-B | `520012` |

- Her kod **bir kez** kullanılır ve kurulumdan sonra 7 gün geçerlidir. Yeni kod için öğretmen hesabıyla
  web panelindeki **Üyeler** sekmesinden **Yeni davet kodu**'nu seçin veya demo hub'ını boş bir klasöre
  yeniden kurun.
- Bu bilgiler herkese açıktır. Demo hub'ına **gerçek öğrenci bilgisi girmeyin**; kendi okulunuz için
  `setup` ile yeni bir hub kurun.

## Dikkat edilmesi gerekenler

**Ağ**

- **Hub ile telefon aynı yerel ağda olmalıdır.** Ağın internete çıkması gerekmez. Telefon mobil verideyken
  veya başka bir Wi-Fi'dayken hub'a ulaşamaz.
- **Konuk Wi-Fi'ı kullanmayın.** Bu ağlar çoğunlukla cihazların birbirini görmesini engeller.
- Güvenlik duvarında TCP 8443, TCP 8080 ve UDP 5353 portları yalnızca özel ağ için açık olmalıdır.
- Hub bilgisayarına modemden **sabit IP** ayırın. Adres değişirse hub'ı yeniden başlatın.
- Hub penceresindeki adres yanlış ağa aitse (VPN veya sanal makine kuruluysa olabilir) `serve` komutuna
  `--advertise <doğru-ip>` ekleyin.

**Hub**

- **Eşitleme sırasında hub açık olmalıdır.** Bilgisayar uyku moduna geçerse telefonlar bağlanamaz.
- **Hub parolasını kaybetmeyin.** Her açılışta sorulur, hiçbir yere kaydedilmez ve kurtarılamaz; unutulursa
  veriler açılamaz.
- **Okul başına tek hub çalıştırın.** İki hub iki ayrı okul gibidir ve verileri birleşmez.
- **Yedek alın.** `--backup-dir` ile başka bir diske veya USB belleğe sürekli şifreli yedek yazılır.

**Telefon**

- **İlk giriş hub'a bağlıyken yapılır.** Öğretmen sonraki girişlerini PIN ile çevrimdışı yapabilir.
- **Uygulamayı silmeden önce eşitleyin.** Hub'a gitmemiş kayıtlar uygulamayla birlikte silinir.
- Telefonu başka bir hub'a bağlamak, önceki hub'ın hesaplarını telefondan siler. Uygulama önce uyarır.
- **iOS için hazır kurulum dosyası yoktur.** Derlemek için macOS ve Xcode gerekir.

**Veri**

- Gerçek öğrenci verisi kullanmadan önce okulun KVKK yükümlülüklerini yerine getirin.
- SMS denemelerini yalnızca kendi numaranızla yapın.

Sorun yaşarsanız: [sık sorunlar tablosu](scripts/setup.md#sık-sorunlar)

## Kullanılan teknolojiler

| Alan | Teknoloji |
|---|---|
| Dil | Dart: hub, mobil ve web aynı çekirdek kodu kullanır |
| Hub | Dart, shelf, shelf_router |
| Mobil uygulama | Flutter |
| Web paneli | Flutter Web (WebAssembly), çevrimdışı çalışabilen PWA |
| Veri saklama | Hub'da şifreli olay günlüğü, telefonda şifreli SQLite (SQLite3MultipleCiphers), tarayıcıda şifreli IndexedDB |
| Eşitleme | Yerel ağda HTTPS; hub'a ulaşılamadığında öğretmen cihazları arasında animasyonlu QR veya şifreli `.lumen` dosyası |
| Hub'ı bulma | QR kodu, mDNS |
| Şifreleme ve imza | AES-256-GCM, X25519, Ed25519, Argon2id |
| SMS | Android `SmsManager` kullanan gateway uygulaması |
| Yapay zekâ | Kural ve şablonlar; isteğe bağlı olarak Ollama ile yerel model (ör. `gemma3:4b`) |
| Test ve CI | `dart test`, `flutter test`, GitHub Actions |

## Güvenlik ve gizlilik

- Öğrenci verileri okulda kalır; bulut hesabı veya API anahtarı kullanılmaz.
- Hub, telefon ve tarayıcıdaki kayıtlar şifreli saklanır.
- Hub kendi sertifikasını üretir. Telefon, QR'daki parmak izi tutmazsa bağlanmaz.
- Öğrenci ve veli cihazına yalnızca o öğrenciyi ilgilendiren bilgi gönderilir.
- Yapay zekâ çıktısı, öğretmen onaylamadan öğrenciye veya veliye gitmez. Veri modele gitmeden önce
  kimliksizleştirilir.

## Proje yapısı

| Klasör | İçerik |
|---|---|
| [`apps/hub`](apps/hub) | Okul bilgisayarında çalışan yerel sunucu |
| [`apps/mobile`](apps/mobile) | Öğretmen, müdür, öğrenci ve veli uygulaması |
| [`apps/web`](apps/web) | Hub'ın sunduğu web paneli |
| [`apps/sms_gateway`](apps/sms_gateway) | SMS gönderen Android uygulaması |
| [`packages/core`](packages/core) | Ortak çekirdek: risk hesabı, olay günlüğü, imza, eşitleme, diller |
| [`packages/lumen_ui`](packages/lumen_ui) | Ortak arayüz bileşenleri (trafik ışığı, risk görünümü) |
| [`scripts`](scripts) | Kurulum rehberi, sahte veri ve model indirme betikleri |

## Belgeler

- [Ayrıntılı kurulum ve geliştirici rehberi](scripts/setup.md)
- [Mimari](docs/architecture.md) ve [tasarım kararları](docs/decisions/)
- [Hub komutları ve API](apps/hub/README.md)
- [Katkı kuralları](CONTRIBUTING.md)

## Lisans

© 2026 Esmanur Yılmaz, Şevval Duran, Elif Azra Sarcan

Bu proje [GNU Affero Genel Kamu Lisansı, sürüm 3](LICENSE) (AGPL-3.0) ile paylaşılmaktadır. Kodu
kullanabilir, değiştirebilir ve dağıtabilirsiniz. Değiştirdiğiniz sürümü dağıtır veya ağ üzerinden
kullanıma sunarsanız kaynak kodunu aynı lisansla paylaşmanız ve telif bilgisini korumanız gerekir.
Bu özet bilgi içindir; geçerli olan [LICENSE](LICENSE) metnidir.
