# إعداد بناء Android وربط Supabase — TECHNICIAN-AI

هذا الدليل يميز بين **نسخة اختبار تعمل محلياً بواجهة الإعداد** وبين نسخة مرتبطة فعلياً بخادم Supabase. لا يحتوي المستودع حالياً على عنوان مشروع مخصص أو مفاتيح اتصال صالحة لهذا التطبيق.

## 1. بناء التطبيق دون Backend

المتطلبات: Flutter 3.41.5، Java 17، Android SDK.

```powershell
cd apps/mobile
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

الناتج:
`apps/mobile/build/app/outputs/flutter-apk/app-release.apk`

هذه النسخة تُظهر شاشة إعداد الاتصال إذا لم تُمرر إعدادات Supabase. لا تعتبر نسخة متصلة أو جاهزة للاستخدام التشغيلي متعدد المستخدمين.

## 2. بناء نسخة مرتبطة بمشروع Supabase مخصص

بعد اعتماد وإنشاء مشروع Supabase مستقل باسم TECHNICIAN-AI، وبعد تطبيق migrations المراجعة على بيئة staging واجتياز اختبارات الوصول:

```powershell
cd apps/mobile
flutter build apk --release --dart-define="SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co" --dart-define="SUPABASE_PUBLISHABLE_KEY=sb_publishable_YOUR_PUBLIC_KEY"
```

استبدل القيمتين ببيانات مشروع TECHNICIAN-AI الفعلية. عنوان المشروع ومفتاح Publishable مخصصان للعميل ويمكن تضمينهما في تطبيق الهاتف. **لا تضع مطلقاً** مفتاح Secret أو Service Role أو كلمة مرور قاعدة البيانات أو مفاتيح مزود AI في Flutter أو GitHub أو ملف APK.

لا تستخدم بيانات مشروع Meteorology Science Academy أو أي منتج آخر.

## 3. تحقق قبل الاستخدام

- تأكد من أن عنوان المشروع يستخدم HTTPS وعلى النطاق `<project-ref>.supabase.co`.
- تأكد من أن المفتاح يبدأ بـ `sb_publishable_`.
- أنشئ حسابين اختباريين على الأقل ضمن مؤسستين منفصلتين، وحسابات بأدوار وفروع مختلفة.
- اختبر العزل: لا يستطيع المستخدم قراءة أو تعديل بيانات مؤسسة أو فرع غير مخول له.
- اختبر عمليات إنشاء أوامر الصيانة، حركات المخزون، استلام المشتريات، الفواتير والمدفوعات.
- تحقق من سجلات Supabase Security Advisor والنسخ الاحتياطي والاستعادة.
- لا تنقل بيانات حقيقية قبل نجاح الاختبارات على staging.

## 4. الحالة الحالية والبوابات المتبقية

- Flutter: تم بناء Debug وRelease test APK وAAB في GitHub Actions، واجتاز التحليل والاختبارات الآلية.
- الاختبارات: 376 اختبار Flutter، إضافة إلى اختبارات SQL/PostgreSQL مؤقتة.
- Backend: ملفات SQL الحالية مسودات تصميم واختبار، وليست migrations منشورة.
- Hosting: لا يوجد مشروع Supabase مخصص منشور لهذا التطبيق حتى الآن.
- Release: ملفات CI موقعة بتوقيع اختبار، وليست موقعة بمفتاح مالك التطبيق للإنتاج.
- AI: لا يوجد تكامل مزود AI أو Edge Function فعلي في المصدر الحالي.

لا يمكن الادعاء بأن النظام متصل فعلياً أو أن Backend مستضاف قبل إكمال البوابات أعلاه. إنشاء مشروع Supabase مستقل أو أي مورد مدفوع يحتاج موافقة المالك على التكلفة والملكية أولاً.
