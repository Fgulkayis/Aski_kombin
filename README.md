# Askı — Kombin Öneri Uygulaması

Dolabındaki kıyafetlerin fotoğrafını ekle; uygulama türünü ve rengini tanısın, **hava durumuna ve gideceğin yere göre** puanlı ve açıklamalı 3 kombin önersin. "Giydim" butonuyla hangi parçayı kaç kez giydiğini takip et.

Bu dosya projeyi **sıfırdan çalıştırmak** için adım adım rehberdir. Her adımın **ne yaptığı** ve **neden gerektiği** yazılıdır.

---

## 0. Önce bilmen gerekenler (dürüst durum raporu)

| Bölüm | Durum |
|---|---|
| Python kural motoru (`ml/rule_engine`) | Yazıldı ve **21 testle doğrulandı**. |
| Veri hazırlama (`01_prepare_data.py`) | Sahte veriyle çalıştırılıp **doğrulandı**; gerçek Kaggle verisiyle ilk çalıştırmada küçük bir uyarı çıkabilir. |
| Eğitim, dönüştürme, test betikleri (`02`, `03`, `04`) | Yazıldı, sözdizimi kontrol edildi, ancak **TensorFlow'a erişemediğim için çalıştırılmadı**. Hata çıkarsa Bölüm 9'a bak. |
| Flutter uygulaması (`mobile/`) | Yazıldı, ancak **Flutter/Dart kurulu olmadığı için derlenmedi ve çalıştırılmadı**. İlk çalıştırmada küçük derleme uyarıları çıkabilir. |
| Dart testleri (`mobile/test`) | Beklenen değerler Python motorundan üretildi; **Dart tarafında çalıştırılmadı**. |

Yani "kod hazır ama bilgisayarında ilk çalıştırma senin". Bu normaldir; Bölüm 9 en sık karşılaşılacak sorunları listeliyor.

**Model olmadan da uygulama çalışır.** Model eğitilene kadar kıyafet eklerken kategoriyi kendin seçersin; geri kalan her şey (renk bulma, dolap, kombin, giydim sayacı) çalışır. Bu yüzden önce uygulamayı ayağa kaldırmanı, modeli sonra eklemeni öneririm.

---

## 1. Klasör yapısı

```
aski/
├── README.md                 ← bu dosya
├── .gitignore
├── .vscode/                  ← VS Code ayarları (önerilen eklentiler, çalıştırma ayarı)
├── ml/                       ← YAPAY ZEKA kısmı (Python)
│   ├── requirements.txt      ← gerekli Python paketleri
│   ├── config.py             ← tüm ayarlar tek yerde (kategoriler, boyutlar, yollar)
│   ├── 01_prepare_data.py    ← Kaggle verisini 7 kategoriye göre hazırlar
│   ├── 02_train_model.py     ← MobileNetV2 ile modeli eğitir
│   ├── 03_convert_tflite.py  ← modeli telefon formatına çevirir ve uygulamaya kopyalar
│   ├── 04_test_own_photos.py ← modeli KENDİ fotoğraflarınla dener
│   ├── own_photos/           ← kendi test fotoğraflarını buraya koyarsın (kategori klasörleri)
│   ├── data/raw/             ← indirdiğin Kaggle verisi buraya açılır
│   └── rule_engine/          ← kombin kuralları (Python prototip + testler)
└── mobile/                   ← UYGULAMA kısmı (Flutter / Dart)
    ├── pubspec.yaml          ← paketler ve varlıklar
    ├── assets/model/         ← labels.txt (hazır) ve model.tflite (eğitince gelir)
    ├── lib/
    │   ├── main.dart         ← uygulamanın giriş noktası
    │   ├── theme.dart        ← pembe tema
    │   ├── models/           ← ClothingItem, Category
    │   ├── engine/           ← kombin motoru, renk uyumu, baskın renk (saf Dart)
    │   ├── data/             ← SQLite veritabanı ve dolap deposu
    │   ├── services/         ← model (classifier), renk, hava durumu
    │   ├── screens/          ← 4 ekran: ana iskelet, kombin, dolap, kıyafet ekle
    │   └── utils/            ← renk yardımcıları
    └── test/engine_test.dart ← motor testleri
```

**Neden iki ayrı klasör?** `ml/` bilgisayarda bir kez çalışıp bir model dosyası üretir. `mobile/` telefonda çalışan uygulamadır ve o model dosyasını kullanır. İkisi arasındaki tek bağlantı `mobile/assets/model/` klasörüdür.

---

## 2. Kurulum (bir kez yapılır)

### 2.1 VS Code eklentileri
VS Code'da `aski/` klasörünü aç (File → Open Folder). Sağ altta "önerilen eklentileri yükle" çıkarsa kabul et: **Dart**, **Flutter**, **Python**.
*Neden:* Dart ve Flutter eklentileri kodu renklendirir, hata gösterir, telefonu/emülatörü çalıştırma butonu sağlar.

### 2.2 Flutter SDK
1. https://docs.flutter.dev/get-started/install adresinden işletim sistemine uygun kurulumu yap (Android için **Android Studio** da gerekir; içindeki emülatör ve Android SDK'yı kullanacağız).
2. Terminalde kontrol et:
   ```
   flutter doctor
   ```
   *Ne yapar:* Eksik kurulumları listeler. Hepsinde yeşil tik olmasa da olur; **Flutter** ve **Android toolchain** yeşil olmalı. Kırmızı çıkan satırın altındaki öneriyi uygula.
3. Flutter sürümü **3.27 veya daha yeni** olmalı (kod `CardThemeData` kullanıyor). Kontrol: `flutter --version`.

### 2.3 Python ortamı (sadece model eğitmek için)
`aski/ml` klasöründe:
```
python -m venv .venv
# Windows:        .venv\Scripts\activate
# Mac / Linux:    source .venv/bin/activate
pip install -r requirements.txt
```
*Neden sanal ortam (venv)?* Paketler sadece bu proje için kurulur, bilgisayarındaki diğer Python işlerini bozmaz.
*Not:* TensorFlow her yeni Python sürümünü hemen desteklemez. **Python 3.10–3.12** önerilir. `pip install` hata verirse Python sürümünü kontrol et.

---

## 3. Uygulamayı çalıştır (modelsiz — önce bunu yap)

`aski/mobile` klasöründe terminal aç.

**Adım 1 — Android/iOS klasörlerini oluştur.**
```
flutter create --project-name aski --org com.aski .
```
*Ne yapar:* Bu projede sadece `lib/`, `pubspec.yaml`, `assets/`, `test/` var. Bu komut telefon platformlarının gerektirdiği `android/` ve `ios/` klasörlerini üretir. Sonda nokta (`.`) "bu klasörde" demek.
*Sonra kontrol et:*
- `lib/main.dart` içinde `AskiApp` yazıyor mu? Bir şey değişmişse zip'teki orijinalini geri koy.
- Komutun otomatik oluşturduğu **`test/widget_test.dart` dosyasını sil** (eski örnek koda bağlı, hata verir).

**Adım 2 — İnternet iznini ekle.** `android/app/src/main/AndroidManifest.xml` dosyasında `<application` satırının **hemen üstüne** şunu yaz:
```xml
<uses-permission android:name="android.permission.INTERNET"/>
```
*Neden:* Hava durumu internetten gelir. Bu izin olmazsa uygulama debug modda çalışır ama gerçek telefona kurulan sürümde hava durumu gelmez.

**Adım 3 — Minimum Android sürümünü 24 yap.** `android/app/build.gradle.kts` (eski projelerde `build.gradle`) dosyasında `minSdk` satırını bul ve şöyle yap:
```
minSdk = 24
```
(Eski biçimde: `minSdkVersion 24`.) *Neden:* TFLite paketi (flutter_litert) en az Android 7.0 ister.

**Adım 4 — Paketleri indir.**
```
flutter pub get
```
*Ne yapar:* `pubspec.yaml`'daki paketleri indirir.

**Adım 5 — Testleri çalıştır (kontrol).**
```
flutter test
```
Tüm testler geçmeli. Geçmezse hangi testin neden başarısız olduğu ekranda yazar; Bölüm 9'a bak.

**Adım 6 — Çalıştır.** Android Studio'dan bir emülatör başlat ya da telefonu USB ile bağla (geliştirici modu + USB hata ayıklama açık). VS Code'da `lib/main.dart` dosyasını aç, sağ alttan cihazı seç, **F5**'e bas. Terminalden: `flutter run`.

**Emülatörde fotoğraf denemek için:** Galeri butonunu kullan; emülatörün galerisine fotoğrafı sürükle-bırak yapabilirsin. Kamera butonu emülatörde sanal bir sahne gösterir.

---

## 4. Uygulamayı kullanma (demo akışı)

1. **Dolabım** sekmesi → **Kıyafet ekle** → fotoğraf seç.
2. Renk otomatik bulunur (kenardaki ✨ işaretli yuvarlak). Yanlışsa paletten doğrusunu seç. Model yoksa kategoriyi kendin seç.
3. En az **1 ayakkabı + (1 üst ve 1 alt) ya da 1 elbise** ekle (kombin çıkması için gerekli).
4. **Kombin** sekmesi → şehir seç (sıcaklık otomatik gelir; internet yoksa "Elle ayarla" kaydırıcısı açılır) → etkinlik seç → 3 kombin, uyum puanı ve açıklamalarıyla görünür.
5. **Giydim**'e basınca parçaların sayacı artar; son 3 günde giyilenler bir sonraki önerilerde geri plana düşer (çeşitlilik puanı).

---

## 5. Kombin motoru nasıl çalışıyor? (raporda anlatacağın kısım)

Bu bir "yapay zekâ ile rastgele kombin" değildir; **kural ve puan tabanlı, açıklanabilir** bir sistemdir:

1. **Üret:** Dolaptaki parçalardan tüm geçerli kombinleri çıkarır: (üst + alt + ayakkabı) veya (elbise + ayakkabı); isteğe bağlı dış giyim eklenmiş halleri de.
2. **Ele:** Hava durumuna uymayanları çıkarır (24°C ve üstünde kazak/mont yok; 12°C altında etek/şort yok; 10°C altında elde mont varsa mont şart).
3. **Puanla:** `Puan = 100 × (0,5·renk + 0,2·etkinlik + 0,2·hava + 0,1·çeşitlilik)`
   - **Renk (0,5):** Renkler HSL'e çevrilir. Nötr renkler (siyah, beyaz, gri, bej, lacivert, kot mavisi, haki) her şeyle gider; iki canlı renkte renk çemberindeki ton farkına bakılır; üçten fazla canlı renk cezalıdır.
   - **Etkinlik (0,2):** Parçanın "kullanım" etiketi seçilen etkinlikle eşleşiyor mu ("Günlük" parçalar yarım puanla her yerde idare eder).
   - **Hava (0,2):** Her parçanın "sıcak tutma" değeri var; toplam, sıcaklığa göre ideal değere (`2 + (26 − sıcaklık)·0,25`, 2–9 arası) ne kadar yakınsa o kadar iyi.
   - **Çeşitlilik (0,1):** Son 3 günde giyilen parça oranı azsa yüksek.
4. **Seç:** Puana göre sıralar, birbirine çok benzeyen kombinleri (2'den fazla ortak parça) eler, en iyi 3'ü açıklamasıyla gösterir.

**Yapay zekâ nerede?** Kıyafetin **türünü tanıyan** derin öğrenme modelinde (MobileNetV2, transfer öğrenme). Kombin üretimi kural/puan tabanlıdır; bunun avantajı her önerinin nedenini açıklayabilmesidir. İleride kullanıcı geri bildiriminden öğrenen bir sıralayıcı eklenebilir (planlanan özellik).

**Ayarlama:** Ağırlıklar `ml/rule_engine/outfit_engine.py` (`WEIGHTS`) ve `mobile/lib/engine/outfit_engine.dart` (`kWeight...`) içinde. Bir tarafı değiştirirsen diğerini de aynı yap.

**Python ile deneme (telefon gerekmez):**
```
cd ml
python -m rule_engine.demo                          # örnek dolapla öneriler
python -m unittest rule_engine.test_rule_engine -v  # testler
```

---

## 6. Modeli eğitme (isteğe bağlı, sonra yap)

**Adım 1 — Veriyi indir.** Kaggle'da "Fashion Product Images Dataset" (yazar: paramaggarwal) → indir → zip'i `ml/data/raw/` içine aç. İçinde `styles.csv` ve `images/` klasörü olmalı (bir alt klasörde olsa da bulunur). Yaklaşık 44 bin ürün var.
*Not:* Tam veri büyük bir indirmedir (disk alanını önceden kontrol et). Daha küçük bir sürümünü bulursan onu da kullanabilirsin; `styles.csv` ve `images/` yapısı aynı olduğu sürece betikler çalışır.

**Adım 2 — Hazırla.**
```
cd ml
python 01_prepare_data.py
```
*Ne yapar:* 143 kıyafet türünü bizim 7 kategoriye eşler, diğerlerini (çanta, saat, takı…) atar, her kategoriden en fazla 3000 örnek alıp eğitim/doğrulama/test olarak böler.
*Neden dengeleme?* Veride tişört çok, ceket az; dengelemezsek model hep "tişört" demeyi öğrenir.

**Adım 3 — Eğit.**
```
python 02_train_model.py
```
*Ne yapar:* Önce yeni katmanı, sonra ana ağın son 30 katmanını eğitir. Sonunda test doğruluğunu, sınıf başına başarıyı ve karışıklık matrisini yazar. **Bu çıktıyı rapora koy.** GPU yoksa uzun sürebilir (saatler); sabırlı ol. Çok yavaşsa `config.py` içinde `MAX_PER_CLASS` değerini 1500'e düşür.

**Adım 4 — Çevir ve uygulamaya koy.**
```
python 03_convert_tflite.py
```
*Ne yapar:* Modeli telefon formatına (`.tflite`) çevirir, aynı resimde Keras ile TFLite aynı tahmini veriyor mu diye kontrol eder, `model.tflite` ve `labels.txt` dosyalarını `mobile/assets/model/` içine kopyalar. Ardından uygulamayı yeniden çalıştır (`flutter run`).

**Adım 5 — Kendi fotoğraflarınla test et (önemli!).**
Kaggle fotoğrafları stüdyo çekimi; senin fotoğrafların yatağa serilmiş veya askıdaki kıyafetler. Bu fark başarıyı düşürebilir. `ml/own_photos/<kategori>/` klasörlerine her kategoriden 10–15 fotoğraf koy (toplam ~100), sonra:
```
python 04_test_own_photos.py
```
**Raporda gerçek başarıyı bu sonuçla ver**, sadece Kaggle test doğruluğuyla değil. Düşük çıkarsa bunu "alan farkı (domain gap)" olarak açıkla; kendi fotoğraflarından bir kısmını eğitime ekleyerek iyileştirebilirsin.

**Önemli:** Kategori sırası alfabetiktir: `dress, outerwear, pants, shoes, skirt_shorts, sweater, top`. `labels.txt` ve `config.py` içindeki `CLASSES` aynı sırada kalmalı; yoksa model "pantolon" der, uygulama başka bir şey yazar.

---

## 7. Sunumla farklar (not al)

- Sunumda "~10 kategori" yazıyor; bu projede **7 kategori** var (üst, kazak, pantolon, etek/şort, elbise, dış giyim, ayakkabı). Sunumu 7'ye göre güncelle ya da "7 ana kategori" de.
- Arka plan silme, geçmiş kombin analizi, az giyilen parçaları öne çıkarma, öğrenen sıralayıcı, LLM açıklaması ve takvim bağlantısı **bu sürümde yok**; sunumda "planlanan" olarak durmalı.
- Renk bulma için arka plan silme yerine **basit bir yöntem** var: kenarlardan arka plan rengini tahmin edip atar, ortadaki piksellere k-means uygular. Düz zeminde iyi çalışır; desenli/karışık zeminde zayıflar. Bu yüzden renk düzeltme paleti var.

---

## 8. Bilinen sınırlar

- Renk bulma düz zeminde iyi, karmaşık arka planda zayıf (düzeltilebilir).
- Desenli kıyafetlerde tek baskın renk yetersiz kalabilir.
- Renk uyumu sezgisel kurallara dayanır; kişisel zevki bilmez.
- Model, Kaggle'daki kıyafet türleriyle sınırlıdır; alışılmadık parçalarda yanılabilir.
- Hava durumu sadece anlık sıcaklık ve yağışa bakar.
- Aynı kıyafeti düzenleme (kategori/renk değiştirme) yok; hatalıysa silip yeniden ekle.
- iOS için ek ayar gerekir (kamera/galeri izin açıklamaları `Info.plist` içine). Proje Android odaklı hazırlandı.

---

## 9. Sorun giderme

| Belirti | Olası neden / çözüm |
|---|---|
| `flutter pub get` paket sürümü hatası verir | `pubspec.yaml`'daki sürüm numaralarını hatanın önerdiği sürüme çek (ör. `flutter_litert`). |
| `CardThemeData` bulunamadı | Flutter eski. `flutter upgrade` yap ya da `theme.dart` içinde `CardThemeData` yerine `CardTheme` yaz. |
| `Interpreter` / `flutter_litert` ile ilgili derleme hatası | Paket sürümünü `flutter pub outdated` ile kontrol et; paketin sayfasındaki örneğe göre `classifier_service.dart` içindeki `Interpreter.fromAsset` ve `run` çağrılarını uyarla. Uygulamanın geri kalanı etkilenmez. |
| Android derlemesi `minSdk` hatası verir | Bölüm 3, Adım 3. |
| Uygulama açılıyor ama model hiç tahmin yapmıyor | `assets/model/model.tflite` var mı? `flutter clean` + `flutter pub get` + yeniden çalıştır. Konsolda "Model yüklenemedi" yazısı çıkar. |
| Model yanlış kategori söylüyor | `labels.txt` sırasının alfabetik olduğunu doğrula; kendi fotoğraf testini (`04`) çalıştır. |
| `01_prepare_data.py`: styles.csv bulunamadı | Veriyi `ml/data/raw/` içine açtığından emin ol. |
| `pip install tensorflow` olmuyor | Python sürümü çok yeni olabilir; 3.10–3.12 kullan. |
| `flutter test` çalışmıyor, `MyApp` hatası | `test/widget_test.dart` dosyasını sil (Bölüm 3, Adım 1). |

Takıldığında hata mesajını **olduğu gibi** kopyalayıp bana gönder; hangi dosyada ne değişeceğini söylerim.
