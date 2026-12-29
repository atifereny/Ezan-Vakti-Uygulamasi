# Release rehberi

Sırayla yap. Uygulama açılışta GitHub'daki **son release'in etiketini** kendi sürümüyle karşılaştırır
(`lib/data/services/update_service.dart`); etiket ile `pubspec.yaml` sürümü uyuşmazsa kullanıcıya
yeni sürüm bildirimi gitmez ya da yanlış gider.

## 1. Hazırlık
- [ ] `git status` temiz mi, doğru dalda (`main`) mısın?
- [ ] Veri dosyalarını yenile (gerekiyorsa, internet ister):
  ```bash
  python tools/build_mosque_data.py   # cami listesi (OpenStreetMap)
  python tools/build_dini_gunler.py   # Diyanet dini gün takvimi (yıl değiştiyse mutlaka)
  ```
- [ ] `flutter analyze` ve `flutter test` temiz.

## 2. Sürüm
- [ ] `pubspec.yaml` → `version: X.Y.Z+N` (N, her release'te 1 artar; Android `versionCode`).
- [ ] README'de yeni özellik varsa ekle.

## 3. Build
```bash
flutter build apk --release
```
Çıktı: `build/app/outputs/flutter-apk/app-release.apk`

> **İmzalama (önemli):** release APK'ları `E:/Projects/apps/islamic_app/release-key/ezan-release.keystore`
> ile imzalanır; şifreler `android/key.properties`'te (ikisi de git'e girmez).
> Bu anahtar, v1.0.0–v1.3.0'ı imzalayan anahtarın aynısıdır (SHA-256 `FFDE6770…91FB`); bu yüzden
> kurulu uygulamanın üstüne veri kaybı olmadan güncellenir.
> - **Anahtarı ve `key.properties`'i yedekle** (USB / bulut). Kaybolursa mevcut kullanıcılar
>   uygulamayı silip yeniden kurmak zorunda kalır, kaza/zikir verileri gider.
> - Başka bilgisayardan release çıkarmak için ikisini de oraya kopyala, `storeFile` yolunu düzelt.
> - Kontrol: `apksigner verify --print-certs app-release.apk` → SHA-256 yukarıdakiyle aynı olmalı.

## 4. Telefonda dene
- [ ] APK'yı kur, açılışta vakitler geliyor mu, bildirim izni, kerahat bildirimleri, widget.
- [ ] Sürüm numarası Ayarlar'da doğru mu.

## 5. Commit, etiket, push
```bash
git add -A
git commit -m "feat: vX.Y.Z — kısa özet"
git tag vX.Y.Z
git push origin main --tags
```

## 6. GitHub release
```bash
cp build/app/outputs/flutter-apk/app-release.apk EzanVakti-X.Y.Z.apk
gh release create vX.Y.Z EzanVakti-X.Y.Z.apk --title "Ezan Vakti X.Y.Z" --notes "- değişiklik 1\n- değişiklik 2"
```
- Etiket `v` ile başlar ve `pubspec.yaml` sürümüyle aynıdır.
- Notlar uygulamadaki "Yeni sürüm mevcut" penceresinde gösterilir; kısa ve Türkçe yaz.
- `.apk` dosyasını depoya **commit etme**.

## 7. Sonra
- [ ] Eski bir sürümü olan telefonda açıp güncelleme penceresinin geldiğini doğrula.
- [ ] Uygulama içi güncelleme: "İndir" → ilerleme çubuğu → Android kurulum ekranı. Release'te **tek bir `.apk`** dosyası olmalı;
      uygulama ilk `.apk` dosyasını indirir. (GitHub'ın verdiği SHA-256 özeti varsa doğrulanır.)
