<div align="center" style="padding:24px;border-radius:18px;background:linear-gradient(135deg,#0f172a 0%,#1e293b 35%,#0ea5e9 100%);color:#e2e8f0;">
  <h1 style="margin:0;font-size:28px;">دمو احراز هویت پاسپورت</h1>
  <p style="margin:8px 0 0 0;font-size:16px;">جریان کامل خواندن MRZ پاسپورت با دوربین/گالری، پارس، بازبینی و تأیید</p>
  <p style="margin:10px 0 0 0;font-size:13px;opacity:.9;">Flutter · ML Kit · GetX</p>
</div>

<details>
<summary><b>فهرست مطالب</b></summary>

- [نمای کلی](#نمای-کلی)
- [ویژگی‌ها](#ویژگی‌ها)
- [پیش‌نیازها](#پیش‌نیازها)
- [راه‌اندازی سریع](#راه‌اندازی-سریع)
- [نقشه پروژه](#نقشه-پروژه)
- [جریان کاربر](#جریان-کاربر)
- [پکیج‌ها و معماری](#پکیج‌ها-و-معماری)
- [بیلد و انتشار](#بیلد-و-انتشار)
- [کاهش حجم و R8](#کاهش-حجم-و-r8)
- [عیب‌یابی](#عیب‌یابی)
- [سفارشی‌سازی](#سفارشی‌سازی)
- [تست دستی پیشنهادی](#تست-دستی-پیشنهادی)

</details>

---

## نمای کلی

دمویی از فرایند خواندن MRZ پاسپورت (Machine Readable Zone) با دوربین یا گالری، بررسی صحت اعداد کنترلی و نمایش فرم بازبینی/تأیید.

## ویژگی‌ها

- راهنمای ورود به فرایند و نکات ثبت تصویر
- تشخیص MRZ با ML Kit از پیش‌نمایش زنده یا تصویر گالری
- برش خودکار تصویر متناسب با فریم راهنما و تصحیح جهت
- اعتبارسنجی اعداد کنترلی، حداقل تاریخ اعتبار، و پارس به `MrzResult`
- صفحه مرور اطلاعات پاسپورت با ویرایش/تأیید یا عکاسی مجدد

## پیش‌نیازها

- Flutter SDK سازگار با `sdk: ^3.10.1`
- Android compileSdk 34+ (مقادیر پیش‌فرض Flutter)
- دستگاه یا امولاتور با دوربین/گالری (برای MRZ بهتر است دستگاه واقعی)

## راه‌اندازی سریع

```bash
flutter pub get
flutter run -d <device_id>
```

از صفحه اصلی دکمه «Start» را بزنید؛ جریان: Intro → ثبت تصویر → اسکن → مرور و تأیید.

## نقشه پروژه

- `lib/main.dart` — ورودی اپ، تم، ناوبری اولیه، بایندینگ کنترلر.
- `lib/features/auth/passport_verify/controllers/passport_verification_controller.dart` — منطق دوربین، استریم، تشخیص MRZ، حالت‌ها.
- `lib/features/auth/passport_verify/views/` — صفحات: راهنما، ثبت/پیش‌نمایش، اسکن نمایشی، مرور اطلاعات.
- `lib/features/auth/passport_verify/models/` — مدل‌ها (`MrzResult`, `PassportData`) و پارسر MRZ.
- `lib/features/auth/passport_verify/utils/` — ابزار هندسی و فریم راهنما.
- `lib/features/auth/passport_verify/widgets/` — ویجت‌های کمکی و کارت‌ها.
- `android/app/build.gradle.kts` — پیکربندی اندروید و وابستگی‌های ML Kit.

## جریان کاربر

1. **Intro** (`passport_guide.dart`): نکات عکاسی و دکمه شروع.
2. **ثبت تصویر** (`passport_verification_page.dart`): پیش‌نمایش دوربین، فریم راهنما، کنترل فلش/گالری.
3. **تشخیص MRZ بلادرنگ**: استریم به `TextRecognizer` (Latin)، پیام آماده بودن.
4. **گرفتن/انتخاب تصویر**: برش متناسب با فریم + تصحیح جهت.
5. **پارس و اعتبارسنجی**: استخراج باند MRZ → `MrzParser` → `MrzResult` + چک‌دیجیت‌ها و تاریخ انقضا (حداقل ۶ ماه).
6. **اسکن نمایشی** (`passport_fake_scan_page.dart`) و سپس **مرور/ویرایش** (`passport_info_page.dart`).
7. **تأیید**: تولید `PassportData`، ریست حالت‌ها و Snackbar موفقیت.

## پکیج‌ها و معماری

- GetX برای ناوبری و مدیریت حالت (Rx)
- camera برای استریم و عکاسی
- google_mlkit_text_recognition برای تشخیص MRZ
- wechat_assets_picker برای گالری
- permission_handler برای مجوزها
- image برای برش و تصحیح جهت

## بیلد و انتشار

```bash
flutter build apk --release
```

وابستگی‌های زبان ML Kit (Chinese/Devanagari/Japanese/Korean) فعلاً اضافه شده‌اند و حجم APK را بالا می‌برند.

## کاهش حجم و R8

- **فقط لاتین (حجم کمتر):**

  1. حذف وابستگی‌های زبان در `android/app/build.gradle.kts`:
     ```kotlin
     implementation("com.google.mlkit:text-recognition-chinese:16.0.1")
     implementation("com.google.mlkit:text-recognition-devanagari:16.0.1")
     implementation("com.google.mlkit:text-recognition-japanese:16.0.1")
     implementation("com.google.mlkit:text-recognition-korean:16.0.1")
     ```
  2. ساخت `android/app/proguard-rules.pro` و افزودن:
     ```proguard
     -dontwarn com.google.mlkit.vision.text.chinese.**
     -dontwarn com.google.mlkit.vision.text.devanagari.**
     -dontwarn com.google.mlkit.vision.text.japanese.**
     -dontwarn com.google.mlkit.vision.text.korean.**
     ```
  3. معرفی `proguard-rules.pro` در بخش release و در صورت نیاز `isShrinkResources = true`.
- **پشتیبانی چندزبان:** وابستگی‌ها را نگه دارید؛ حجم بیشتر طبیعی است.

## عیب‌یابی

- **R8/کلاس‌های گم‌شده:** یا وابستگی‌های زبان را اضافه کنید (فعلی) یا قواعد ProGuard بالا را اعمال کنید.
- **مجوز دوربین/گالری رد شده:** از Settings فعال شود؛ کنترلر وضعیت مجوز را نگه می‌دارد.
- **MRZ پیدا نمی‌شود:** نور کافی، کنتراست، فریم دقیق؛ تصویر واضح گالری را امتحان کنید.

## سفارشی‌سازی

- تم و رنگ: `lib/main.dart` (seed color و ThemeData).
- متن‌ها/لottie راهنما: `passport_guide.dart`.
- منطق اعتبارسنجی یا ذخیره‌سازی: `confirmMrzDetails` و `MrzParser`; پیاده‌سازی ذخیره در `_persistDraft`.

## تست دستی پیشنهادی

- سناریوی عکاسی و گالری با پاسپورت واقعی/نمونه MRZ واضح.
- رد و قبول مجوز دوربین/گالری.
- تاریخ انقضای نزدیک برای بررسی هشدار حداقل ۶ ماه.
- ویرایش فیلدها در مرور و تأیید نهایی.

---

## دفترچه کامل ماژول احراز هویت پاسپورت

### ساختار پوشه‌ها (کلیدی)

- `lib/main.dart`: ورودی اپ، تم، ناوبری اولیه، بایندینگ کنترلر.
- `lib/features/auth/passport_verify/controllers/passport_verification_controller.dart`: منطق اصلی دوربین، استریم، تشخیص MRZ، حالت‌ها و رویدادها.
- `lib/features/auth/passport_verify/views/`: صفحات جریان (راهنما، ثبت، اسکن نمایشی، مرور اطلاعات).
- `lib/features/auth/passport_verify/models/`: مدل‌ها (`MrzResult`, `PassportData`) و پارسر MRZ.
- `lib/features/auth/passport_verify/utils/`: ابزارهای هندسی و راهنمای فریم.
- `lib/features/auth/passport_verify/widgets/`: ویجت‌های کمکی و کارت‌ها.
- `android/app/build.gradle.kts`: پیکربندی اندروید، وابستگی‌های ML Kit، تنظیمات R8/ProGuard.

### جریان تفصیلی کاربر

1. **Intro** (`passport_guide.dart`): نمایش نکات عکاسی و دکمه شروع.
2. **ثبت تصویر** (`passport_verification_page.dart`):
   - باز شدن دوربین، نمایش فریم راهنما و کنترل‌ها (عکاسی، فلش، گالری).
   - استریم به ML Kit برای تشخیص بلادرنگ MRZ (Latin) و نمایش پیام آماده بودن.
3. **انتخاب/عکاسی**:
   - عکاسی با `camera` → برش متناسب با فریم → تصحیح جهت با پکیج `image`.
   - یا انتخاب از گالری با `wechat_assets_picker` و تصحیح جهت.
4. **تشخیص و پارس MRZ**:
   - ارسال تصویر بریده به `TextRecognizer` (اسکریپت Latin).
   - استخراج باند MRZ، نرمال‌سازی و پارس در `MrzParser` → تولید `MrzResult`.
   - اعتبارسنجی اعداد کنترلی (document/birth/expiry) و تاریخ انقضا (حداقل ۶ ماه).
5. **اسکن نمایشی** (`passport_fake_scan_page.dart`): انیمیشن کوتاه و آماده‌سازی داده مرور.
6. **مرور و ویرایش** (`passport_info_page.dart`):
   - نمایش کارت تصویر + چیپ‌های اطلاعات.
   - فرم ویرایش فیلدها (کشور، نام‌ها، تاریخ‌ها…) و ارسال برای تأیید.
7. **تأیید نهایی**:
   - به‌روزرسانی `PassportData` و ریست حالت‌ها.
   - Snackbar موفقیت یا پیام خطا در صورت مشکل.

### جزئیات فنی و حالت‌ها

- کنترلر اصلی: `PassportVerificationController`
  - Observables: `isBusy`, `isProcessing`, `pendingMrzResult`, `pendingImageFile`, `mrzText`, وضعیت مجوزها و خطاهای دوربین.
  - چرخه دوربین: init → startImageStream → pause/resume → stopImageStream (در توقف/جابجایی صفحه).
  - برش تصویر: `_cropToGuide` براساس ابعاد پیش‌نمایش؛ پس از عکاسی temp فایل‌ها پاک می‌شوند.
  - تشخیص MRZ: `_detectMrz` (از فریم NV21/YCbCr) و `_recognizeMrzFromFile` (از تصویر بریده).
  - نرمال‌سازی و پارس: `_extractMrz` → `MrzParser.tryParse` → `MrzResult` و `MrzValidity`.
- مدل داده خروجی: `PassportData` شامل کد سند، کشور صادرکننده/ملیت، نام، تاریخ تولد، تاریخ انقضا، شماره پاسپورت و MRZ خام.

### مجوزها و خطاهای رایج

- از `permission_handler` برای دوربین/گالری استفاده می‌شود؛ وضعیت‌ها در کنترلر نگه‌داری می‌شوند.
- سناریوهای خطا:
  - عدم یافتن MRZ: Snackbar راهنما، بازگشت به دوربین برای تلاش مجدد.
  - مجوز دائم رد شده: باید کاربر به Settings هدایت شود.
  - خطای R8: یا وابستگی زبان‌ها را اضافه کنید یا قواعد ProGuard بالا را اعمال کنید.

### راه‌اندازی، تست و بیلد

- توسعه: `flutter run -d <device>`
- تست دستی پیشنهادی:
  - نور کافی و پاسپورت واقعی/نمونه با MRZ واضح.
  - آزمودن سناریوهای گالری و عکاسی، ویرایش فیلدها، رد/قبول مجوز.
  - آزمودن تاریخ انقضای نزدیک (کمتر از ۶ ماه) برای پیام هشدار.
- بیلد ریلیز: `flutter build apk --release`
  - در صورت نیاز به کاهش حجم، بخش «کاهش حجم» را دنبال کنید.

### کاهش حجم و تنظیمات R8

- حالت فعلی: وابستگی‌های زبان ML Kit (Chinese/Devanagari/Japanese/Korean) اضافه شده و حجم را بالا می‌برد.
- حالت سبک (فقط Latin):
  1) حذف `implementation` های زبان در `android/app/build.gradle.kts`
  2) اضافه کردن `android/app/proguard-rules.pro` با `-dontwarn` ها (بالا)
  3) معرفی `proguard-rules.pro` در `build.gradle.kts` + `isShrinkResources = true` در release در صورت نیاز.

### سفارشی‌سازی UI و منطق

- تم و رنگ: `ThemeData` در `lib/main.dart`.
- کپی و متن‌ها: فایل‌های view در `lib/features/auth/passport_verify/...`.
- منطق و خط‌مشی اعتبارسنجی: `MrzParser` و متدهای `PassportVerificationController` (مثل `confirmMrzDetails`، `_hasMinimumPassportValidity`).
- ذخیره‌سازی واقعی: فعلاً در حافظه است؛ می‌توانید در `confirmMrzDetails` یا `_persistDraft` ذخیره‌سازی سرور/لوکال اضافه کنید.

### دیباگ و لاگ

- از `debugPrint` در کنترلر برای ردیابی خطاهای دوربین/استریم/پارس استفاده شده است.
- برای تحلیل بیشتر، می‌توانید لاگ سطح خطا را در `onFailureListener` های ML Kit یا در نقاط بازگشت به دوربین گسترش دهید.
# passport_mrz_scanner
