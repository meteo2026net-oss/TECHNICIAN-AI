# تطبيق TECHNICIAN AI — Flutter

Flutter هو تطبيق الهاتف الأساسي. يتضمن المصدر الحالي واجهات العملاء والأجهزة وأوامر الصيانة والمخزون، والمشتريات والفواتير والمدفوعات والمصروفات، وإدارة المؤسسات والفروع والتخصصات. بعض وحدات الخلفية ما زالت مسودات غير منشورة؛ راجع حدود الاتصال أدناه قبل اعتبار النسخة تشغيلية على خادم حقيقي.

## المتطلبات

- Flutter 3.41.5
- Java 17 وAndroid SDK لبناء Android
- مشروع Supabase مخصص لـ TECHNICIAN AI بعد نشر migrations المعتمدة

## إعداد Android والتحقق

يُنشأ مجلد Android من Flutter في بيئة البناء:

```powershell
cd apps/mobile
flutter create --platforms=android --project-name technician_ai --org com.technicianai --no-pub .
flutter pub get
flutter analyze
flutter test
```

## تشغيل التطبيق مع Supabase

استبدل القيم ببيانات مشروع Supabase المخصص:

```powershell
flutter run --dart-define=SUPABASE_URL=https://YOUR-PROJECT-REF.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_YOUR_PUBLIC_KEY
```

إذا لم تُمرر القيمتان، يعرض التطبيق شاشة «يلزم إعداد الاتصال بالخلفية» بدلاً من محاولة اتصال غير مهيأ.

## بناء APK وAAB

```powershell
flutter build apk --debug
```

لبناء APK إصدار اختبار أو إصدار مضبوط ببيانات مشروع مخصص:

```powershell
flutter build apk --release --dart-define=SUPABASE_URL=https://YOUR-PROJECT-REF.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_YOUR_PUBLIC_KEY
```

ولإنشاء App Bundle:

```powershell
flutter build appbundle --release --dart-define=SUPABASE_URL=https://YOUR-PROJECT-REF.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_YOUR_PUBLIC_KEY
```

المخرجات:
- APK: `build/app/outputs/flutter-apk/app-release.apk`
- AAB: `build/app/outputs/bundle/release/app-release.aab`

## إعداد بناء GitHub Actions باتصال Backend

بعد إنشاء مشروع Supabase المخصص ونشر migrations المعتمدة على staging، يمكن جعل حزم CI تتضمن إعداد الاتصال دون وضع القيم في المستودع:

1. افتح إعدادات المستودع في GitHub ثم **Settings → Secrets and variables → Actions**.
2. أضف Repository Secrets باسم `TECHNICIAN_AI_SUPABASE_URL` و`TECHNICIAN_AI_SUPABASE_PUBLISHABLE_KEY`.
3. استخدم رابط المشروع ومفتاح `sb_publishable_...` فقط. يتحقق CI من وجود القيمتين وصيغة الرابط والمفتاح قبل البناء، ولا يطبع قيمة المفتاح في السجلات.
4. إذا لم تضف القيمتين، يستمر CI بإنتاج حزم اختبار غير مهيأة وتعرض شاشة إعداد الاتصال. إذا أضفت واحدة فقط، يفشل فحص الإعداد بدلاً من إنتاج حزمة مضللة.

هذه الآلية لا تنشر قاعدة البيانات ولا تجعلها موجودة تلقائياً؛ هي فقط تمرر إعدادات مشروع مخصص موجود إلى Flutter وقت البناء.

## قواعد المفاتيح

- استخدم مفتاح `sb_publishable_...` العام فقط في تطبيق الهاتف.
- لا تضع `service_role` أو `sb_secret_...` أو كلمة مرور قاعدة البيانات في Flutter أو Git.
- المفتاح العام لا يمنح صلاحية الوصول وحده؛ يجب أن تفرض RLS وRPCs التحقق من الهوية والعضوية والنطاق.

## حالة Backend

الملفات تحت `supabase/schema/` مسودات تصميم واختبار، وليست migrations منشورة. اجتياز اختبارات PostgreSQL 16 المؤقتة لا يعني أن التطبيق متصل بخادم مستضاف. قبل التشغيل المتصل يلزم مشروع Supabase مخصص، وتحويل المسودات إلى migrations مراجعة، ونشرها على staging، واجتياز اختبارات RLS والعزل والتزامن على الخادم المستضاف.

راجع:
- [بيان ترتيب المسودات](../../supabase/MIGRATION_MANIFEST.md)
- [دليل نشر Supabase](../../supabase/DEPLOYMENT_RUNBOOK.md)
- [حالة التسليم](../../docs/DELIVERY_STATUS.md)

حزم GitHub Actions العامة لا تحتوي على إعدادات مشروع أو مفاتيح؛ وهي حزم اختبار وليست إصدارات إنتاج موقعة بمفتاح المالك.
