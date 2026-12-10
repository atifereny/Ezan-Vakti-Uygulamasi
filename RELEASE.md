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

> **İmzalama:** release şu an **debug anahtarıyla** imzalanıyor (`android/app/build.gradle.kts`).
> Anahtar değişirse kullanıcılar güncelleyemez, kaldırıp yeniden kurması gerekir. Kendi anahtarına
> geçmeden önce bunu göze al; geçtikten sonra aynı anahtarı **her zaman** kullan ve yedekle.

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
