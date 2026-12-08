# TECHNICIAN AI

منصة متعددة التخصصات لدعم الفنيين وإدارة الورش ومراكز الصيانة.

 > **أحدث تحقق كامل (8 ديسمبر 2026):** [CI #47953820604](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47953820604)؛ نجحت mobile وpostgres-drafts، Flutter Analyze، 374 اختبار Flutter، SQL guard، واختبارات PostgreSQL 16 المؤقتة، وبناء ورفع Debug APK وRelease Test APK وAAB. الحزم اختبارية وموقعة بتوقيع CI وليست إنتاجية. لا يوجد مشروع Supabase مخصص منشور لهذا التطبيق؛ يلزم إعداد Backend مستضاف ومراجعته واختباره، ثم توقيع Android بمفتاح المالك قبل النشر النهائي.net-oss/TECHNICIAN-AI/actions/runs/47834115497)؛ نجحت وظيفتا mobile وpostgres-drafts بالكامل، بما في ذلك Flutter Analyze وFlutter Tests وPostgreSQL 16 وSQL guard وبناء ورفع Debug APK وRelease Test APK وAAB. الحزم اختبارية وليست إنتاجية. لا يوجد مشروع Supabase مخصص منشور لهذا التطبيق، لذلك لا تتصل الحزم الحالية بخلفية مستضافة. يلزم نشر ومراجعة migrations على مشروع مخصص، واختبارات staging حية، وإعداد توقيع Android إنتاجي قبل التسليم النهائي.

## القرارات المعتمدة
- تطبيق الهاتف: Flutter.
- الخلفية وقاعدة البيانات: Supabase + PostgreSQL.
- بوابة ذكاء اصطناعي خلفية؛ يمنع وضع مفاتيح مزودي الذكاء الاصطناعي داخل تطبيق الهاتف.
- دعم العربية والإنجليزية وقابلية إضافة لغات أخرى.
- حساب فني واحد يمكنه الاشتراك في تخصصات متعددة.
- فصل صلاحيات الموظفين عن اشتراكات التخصصات.
- عزل البيانات باستخدام PostgreSQL Row Level Security.
- دعم الورش والشركات متعددة الفروع.

## التخصصات السبعة عشر
1. الهواتف المحمولة
2. الكمبيوتر واللابتوب
3. الشاشات والتلفزيونات
4. الأجهزة المنزلية
5. السيارات
6. الإلكترونيات العامة
7. الشبكات والاتصالات
8. الطابعات وأجهزة المكتب
9. الكهرباء والطاقة
10. الكاميرات وأنظمة المراقبة
11. أجهزة الألعاب
12. الأجهزة الطبية غير الحرجة
13. المعدات الصناعية
14. أجهزة الصوت والمسرح المنزلي
15. الساعات الذكية والأجهزة القابلة للارتداء
16. التكييف والتبريد
17. ملحقات الكمبيوتر

## نطاق المنتج
- حسابات الفنيين والملفات المهنية.
- اشتراكات تخصصية متعددة لكل فني.
- العملاء والأجهزة وسجل الصيانة.
- أوامر العمل ومراحل الإنجاز.
- قطع الغيار والمخزون وحركاته.
- الموردون والمشتريات.
- عروض الأسعار والفواتير والمدفوعات.
- الفروع والمستخدمون والصلاحيات.
- التقارير ولوحة الإدارة.
- مساعد فني ذكي مع حدود سلامة واضحة.

## بنية المستودع الحالية
```text
apps/mobile/          تطبيق Flutter
supabase/schema/      مسودات مخطط SQL وRLS وRPCs
supabase/             تعليمات النشر وبيان ترتيب المسودات
scripts/              حراس SQL واختبارات PostgreSQL 16 المؤقتة
.github/workflows/    تحليل Flutter واختبارات وبناء Android
docs/                 المعمارية وخارطة الطريق وحالة التسليم
```

لا توجد حالياً لوحة إدارة ويب مستقلة أو Edge Functions أو مجلد migrations منشور؛ هذه عناصر مستقبلية وليست أجزاء مكتملة.

## ما تم بناؤه واختباره
- تطبيق Flutter للهاتف وبوابة المصادقة وواجهات العملاء والأجهزة وأوامر الصيانة والمخزون.
- كتالوج 17 تخصصاً وشاشة اختيار متعدد.
- حفظ تفضيلات التخصصات لكل مستخدم ومؤسسة عبر RPCs محمية، مع فصلها عن الاستحقاقات المدفوعة.
- شاشة قراءة فقط لحالة اشتراكات التخصصات تعرض الحالة والفترة ومهلة السماح؛ لا يوجد شراء أو تجديد حتى ربط مزود الفوترة.
- شاشة صلاحيات التخصصات تستعلم من RPC خادمي مستقل لكل تخصص، وتغلق عند تعذر التحقق بدلاً من افتراض وجود استحقاق.
- محدد المؤسسة والفرع النشطين في مساحة الورشة، وتمرير النطاق إلى مستودعات الورشة والتجارة.
- قراءات وكتابات الورشة والمخزون والمشتريات والفواتير والمدفوعات والمصروفات مقيدة في الكود بنطاق المؤسسة والفرع.
- مسودات RLS تغطي 13 جدولاً تشغيلياً، و16 علاقة أب/ابن تعتمد تطابق المؤسسة والفرع لا منشئ السجل.
- RPCs scoped ذرية لحالات أوامر الصيانة، المخزون وصرف القطع، الفواتير والمدفوعات والمصروفات والملخص المالي، وأوامر الشراء والاستلام.
- اختبارات PostgreSQL 16 مؤقتة لعزل الفروع والمؤسسات، وتدفقات متعددة الأعضاء، ومنع الدفع الزائد والاستلام الزائد ونقص المخزون.
- GitHub Actions لتحليل Flutter والاختبارات وبناء APK Debug وRelease Test وAAB تجريبي.
- [CI #862](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47834115497): أحدث تحقق كامل؛ اجتاز PostgreSQL 16 وSQL guard وFlutter Analyze وFlutter Tests وبناء حزم Android الثلاث.

### آخر دليل CI
- **أحدث تحقق كامل مؤكد:** [CI #862](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47834115497)؛ نجحت وظيفتا mobile وpostgres-drafts بالكامل، بما في ذلك Flutter Analyze وFlutter Tests وPostgreSQL 16 وSQL guard وبناء ورفع Debug APK وRelease Test APK وAAB. الحزم اختبارية وليست إنتاجية.
- [حزم CI #862](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47834115497): Debug APK وRelease Test APK وRelease Test AAB متاحة في Artifacts حتى 21 ديسمبر 2026.
- هذه الملفات موقعة بمفاتيح اختبار، وليست إصدار إنتاج بمفتاح المالك.
- [بيان ترتيب مسودات قاعدة البيانات](supabase/MIGRATION_MANIFEST.md) و[دليل النشر](supabase/DEPLOYMENT_RUNBOOK.md).

## الحالة والتنفيذ
راجع [خارطة الطريق](docs/ROADMAP.md) و[حالة التسليم](docs/DELIVERY_STATUS.md).
لا تعتبر أي ميزة مكتملة إلا بعد وجود ملفاتها الفعلية واجتياز اختبارات مناسبة. لا تُرفع أسرار Supabase أو مفاتيح مزودي الذكاء الاصطناعي أو مفاتيح التوقيع إلى Git.

## الترخيص
يُحدد الترخيص النهائي قبل التوزيع العام. لا تفترض أن هذا المستودع يمنح حق إعادة الاستخدام التجاري قبل إضافة ملف LICENSE مناسب.


### أحدث تحقق للمشتريات والبيانات المالية
- CI #786 و#787 و#788 و#789 اكتملت بنجاح، بما يشمل SQL guard وPostgreSQL 16 وFlutter Analyze وFlutter tests وبناء حزم Android التجريبية.
- أضيف تشديد جديد للتحقق من الأعداد المالية الدقيقة وحالات الفواتير وصحة تواريخ التقويم؛ التشغيلات #790–#795 تتحقق من هذه التعديلات.
- قاعدة Supabase ما زالت مسودات غير منشورة، وحزم Android الحالية موقعة للاختبار وليست إنتاجية.

- تحديث: CI #794 و#795 فشلا في اختبار التاريخ بسبب نمط Regex غير صحيح؛ صُحح في commit `b08cccc`، وCI #796 وصل إلى بناء Android Debug بعد نجاح الاختبارات. لا تُعد نتيجة #796 نهائية حتى اكتمال APK/AAB.

- CI #796 اكتمل بنجاح: Flutter Analyze وFlutter Tests وPostgreSQL 16 وSQL guard وبناء Debug APK وRelease Test APK وAAB. أحجام الحزم: 72.53 MB و24.86 MB و43.46 MB على الترتيب. الحزم اختبارية وليست إنتاجية.
- [فتح CI #796 وتنزيل Artifacts](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47807160624).
- تم توضيح أن اختبارات RLS والعزل المؤسسي على PostgreSQL 16 المؤقت اكتملت، بينما النشر واختبارات Supabase staging المستضاف لم تكتمل.


### تحقق حديث — 7 ديسمبر 2026
- CI #797–#801 فشلت في Flutter Analyze بسبب جزء نحوي زائد في نهاية `commerce_input_validator.dart`. حُذف الجزء غير الصالح في commit `dbc31c4`.
- CI #802 نجح بالكامل بعد التصحيح: PostgreSQL 16، SQL guard، Flutter Analyze، Flutter Tests، Debug APK، Release Test APK، وAAB.
- Artifacts #802: Debug APK 72,535,023 bytes؛ Release Test APK 24,860,754 bytes؛ Release Test AAB 43,461,481 bytes. الصلاحية حتى 21 ديسمبر 2026.
- التنزيل من [CI #802](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47808783484). الحزم موقعة بمفتاح اختبار CI وليست إصدار إنتاج.
- قاعدة Supabase ما زالت مسودات غير منشورة؛ لا توجد بيئة مستضافة متصلة بالتطبيق ولا اختبار E2E مستضاف.


### تحقق أحدث — CI #804 و#805
- اكتمل التشغيلان #804 و#805 بنجاح كامل؛ أُضيف تنسيق دقيق للمبالغ المالية دون floating-point، مع اختبارات للقيم الكبيرة والسالبة.
- Artifacts #805: Debug APK 72,535,750 bytes؛ Release Test APK 24,858,913 bytes؛ Release Test AAB 43,462,074 bytes. تنتهي صلاحيتها في 21 ديسمبر 2026.
- [فتح CI #805 وتنزيل حزم الاختبار](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47810232281).
- تشغيل #806 و#807 يضيفان اختبار الحد الأدنى لـ BIGINT؛ اجتازا SQL guard وPostgreSQL وFlutter Analyze والاختبارات، وبناء Android جارٍ عند آخر تحقق.
- جميع حزم CI موقعة بمفتاح اختبار، وليست إنتاجية. لا توجد قاعدة Supabase مستضافة مخصصة أو اختبارات E2E حية أو توقيع إنتاجي.


### أحدث حزم الاختبار المتحققة
- CI #807 نجح بالكامل، بما في ذلك اختبارات Flutter وPostgreSQL 16 وبناء Android.
- [تنزيل Debug APK وRelease Test APK وAAB من CI #807](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47811618627).
- الحزم موقعة بمفتاح اختبار GitHub Actions، وليست إصداراً إنتاجياً بمفتاح المالك. مسودات Supabase لم تُنشر إلى مشروع مستضاف بعد.


## تحديث التسليم — CI #858 (7 ديسمبر 2026)
- آخر نجاح كامل موثق: [CI #858](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47827318609)، على commit `f52447ab3fd4524855998e1e1c7c06265f60dd21`.
- اجتاز PostgreSQL 16 المؤقت، SQL guard، Flutter Analyze، Flutter Tests، وبناء Debug APK وRelease test APK وAAB.
- الحزم الناتجة اختبارية وموقعة بمفتاح CI؛ لا تتضمن إعداد اتصال بمشروع Supabase مخصص.
- مسودات SQL لم تُنشر، ولا يوجد backend مستضاف لهذا التطبيق حتى الآن. لا تضع أي بيانات اعتماد إنتاجية في التطبيق أو المستودع.

- **تدقيق إعداد الاتصال:** أضيف مدقق مستقل لاختبار صحة رابط Supabase ومفتاح Publishable، مع اختبارات سلبية وإيجابية وربطها بـ CI. في [CI #869](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47836023931) نجح التحليل والاختبارات وفحص PostgreSQL؛ بناء Android كان لا يزال جارياً عند آخر تحديث. لا تستبدل هذه الخطوة نشر الخلفية أو اختبارها على مشروع حي.

### أحدث تحقق كامل — CI #862
- [CI #862 نجح بالكامل](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47834115497): Flutter Analyze وFlutter Tests وSQL guard واختبارات PostgreSQL 16 وبناء ورفع Debug APK وRelease Test APK وRelease Test AAB.
- [Debug APK](https://api.github.com/repos/meteo2026net-oss/TECHNICIAN-AI/actions/artifacts/16066432388/zip) · [Release Test APK](https://api.github.com/repos/meteo2026net-oss/TECHNICIAN-AI/actions/artifacts/16066101859/zip) · [Release Test AAB](https://api.github.com/repos/meteo2026net-oss/TECHNICIAN-AI/actions/artifacts/16067340034/zip). تنتهي صلاحية الحزم في 21 ديسمبر 2026.
- هذه حزم اختبار وليست إصدار إنتاج. لا يزال نشر Supabase المخصص والتوقيع الإنتاجي بوابتين مطلوبتين قبل التسليم النهائي.


## أحدث تحقق وتسليم Android — CI #869

- نجح [CI #869](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47836023931) بالكامل: Flutter Analyze/Tests، SQL guard، PostgreSQL 16، وبناء Debug APK وRelease test APK وAAB.
- [Debug APK](https://api.github.com/repos/meteo2026net-oss/TECHNICIAN-AI/actions/artifacts/16068260331/zip) · [Release test APK](https://api.github.com/repos/meteo2026net-oss/TECHNICIAN-AI/actions/artifacts/16066793275/zip) · [Release test AAB](https://api.github.com/repos/meteo2026net-oss/TECHNICIAN-AI/actions/artifacts/16067907010/zip). تنتهي صلاحية الحزم في 21 ديسمبر 2026.
- الحزم تجريبية وموقعة بمفتاح CI. لا يوجد حتى الآن مشروع Supabase مخصص منشور لهذا التطبيق؛ ملفات SQL مسودات، لذلك لا تدّعي هذه الحزم وجود Backend حي. راجع [سجل التسليم](docs/DELIVERY_STATUS.md) و[دليل النشر](supabase/DEPLOYMENT_RUNBOOK.md).


## Latest verified Flutter delivery — 7 Dec 2026

- [CI #47837383036](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47837383036) completed successfully, including Flutter analysis/tests, PostgreSQL 16, and all three Android artifacts. It includes the password-recovery completion screen and validation tests.
- [Debug APK](https://api.github.com/repos/meteo2026net-oss/TECHNICIAN-AI/actions/artifacts/16067703959/zip) · [Release test APK](https://api.github.com/repos/meteo2026net-oss/TECHNICIAN-AI/actions/artifacts/16067048486/zip) · [Release test AAB](https://api.github.com/repos/meteo2026net-oss/TECHNICIAN-AI/actions/artifacts/16068850472/zip).
- Backend order/guard verification: [CI #47838517885](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47838517885). SQL guard, PostgreSQL 16, Flutter analysis/tests, and all three Android build/upload steps passed; final cleanup has since completed successfully; both workflow jobs are green.
- Artifacts are CI test-signed, not owner-production-signed. Supabase SQL remains unpublished drafts; password-recovery deep-link round-trip requires a dedicated staging project.


## أحدث تحقق وتسليم Android — 7 ديسمبر 2026

CI [#47841442115](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47841442115) اكتمل بنجاح على commit `233fc9b67cd31048c1030632a2f3c8b41bd8c127`: PostgreSQL 16 draft tests، SQL guard، Flutter Analyze، Flutter Tests، Debug APK، Release test APK وRelease test AAB.

Artifacts المؤقتة متاحة حتى 2026-12-21: [Debug APK](https://api.github.com/repos/meteo2026net-oss/TECHNICIAN-AI/actions/artifacts/16070590576/zip)، [Release test APK](https://api.github.com/repos/meteo2026net-oss/TECHNICIAN-AI/actions/artifacts/16070890431/zip)، [Release test AAB](https://api.github.com/repos/meteo2026net-oss/TECHNICIAN-AI/actions/artifacts/16069564153/zip). هذه حزم اختبار وليست موقعة بمفتاح إنتاج.

لا يزال Backend المستضاف غير جاهز: لا يوجد مشروع Supabase مخصص نشط للتطبيق، وملفات SQL مسودات غير منشورة. لا تستخدم مشروع Meteorology Science Academy لهذا التطبيق. يلزم مشروع مخصص، migrations مراجعة، واختبارات staging متعددة الحسابات قبل تفعيل الاتصال الإنتاجي.
