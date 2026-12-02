# Apprisal

تقييم أداء مندوبي المبيعات. تطبيق واحد يعمل على ويندوز وأندرويد، محلي بالكامل:
لا خادم ولا تسجيل دخول، والبيانات في ملف على الجهاز.

## البناء

```
flutter pub get
flutter test --exclude-tags mockups
flutter build windows --release      # ثم installer/apprisal.iss
flutter build apk --release
```

مجلدا `android/` و`windows/` بيتولدوا في CI بـ`flutter create` لأنهم مش محتاجين تعديل يدوي.

## الصور التصويرية

```
flutter test --tags mockups --update-goldens
```
بتطلع PNG في `test/mockups/goldens/`.
