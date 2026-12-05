# تطبيق TECHNICIAN AI — Flutter

التطبيق الأساسي للهاتف مبني بـ Flutter، بواجهة عربية أولية وتكامل مصادقة Supabase. تتضمن النسخة الحالية وحدات تأسيسية للعملاء والأجهزة وأوامر الصيانة والمخزون.

## المتطلبات

- Flutter 3.41.5
- Dart المتوافق مع إصدار Flutter المحدد
- مشروع Supabase مخصص للتطبيق عند اختبار المصادقة والبيانات

## إعداد Android لأول مرة

مجلد منصة Android يولّده Flutter. من هذا المجلد نفّذ:

```bash
flutter create --platforms=android --project-name technician_ai --org com.technicianai --no-pub .
```

ثم:

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

## إعداد Supabase

مرّر الإعدادات وقت البناء باستخدام القيم العامة فقط:

```bash
flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

لا تضع Secret أو Service Role key داخل التطبيق. لا تستخدم مخطط SQL الموجود قبل مراجعته وتحويله إلى migration وتطبيقه على مشروع Supabase مستقل.

## بناء APK عبر GitHub Actions

يشغّل workflow إعداد Flutter، ويولّد ملفات Android، ثم ينفذ التحليل والاختبارات وبناء APK تجريبي. عند نجاح العملية يُرفع APK كـ artifact باسم `technician-ai-debug-apk`.

## حدود النسخة الحالية

هذه نسخة تطويرية وليست إصدار إنتاج. وحدات العملاء والأجهزة وأوامر الصيانة والمخزون أولية، ومخطط SQL مسودة لم تُطبق على قاعدة حية. لا توجد بعد دورة فواتير ومدفوعات ومحاسبة مكتملة، أو إدارة فروع وشركات واشتراكات، أو بوابة AI منشورة، أو إعداد توقيع إصدار Android.
