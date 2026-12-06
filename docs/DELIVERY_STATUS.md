# حالة التسليم — 2026-12-06

## ما هو موجود فعلياً
- مستودع عام: `meteo2026net-oss/TECHNICIAN-AI`.
- تطبيق Flutter تأسيسي مع إعداد اتصال Supabase يستخدم Publishable key عبر compile-time configuration، دون تضمين service-role key.
- تدفقات البريد الإلكتروني للتسجيل والدخول واستعادة كلمة المرور، وبوابة جلسة Auth.
- شاشة ورشة أولية بأقسام العملاء والأجهزة وأوامر الصيانة والمخزون.
- عمليات أولية لعرض وإضافة العملاء والأجهزة وأوامر الصيانة وأصناف المخزون وتحديث حالات الصيانة.
- دفتر حركات مخزون في الكود ومسودة RPC ذرية للإدخال والصرف تمنع الرصيد السالب وتسجل الحركة؛ أضيفت أيضاً RPC لإنشاء الصنف وتسجيل الرصيد الافتتاحي كحركة مخزون ضمن العملية نفسها.
- انتقال حالات أوامر الصيانة أصبح مصمماً عبر RPC يتحقق من تسلسل الحالات ويسجل سجل انتقالات غير قابل للكتابة المباشرة من العميل؛ أضيفت واجهة لعرض التاريخ مع أسماء الحالات بالعربية.
- كتالوج التخصصات الـ17، وشاشة تفاعلية تسمح بتحديد تخصصات متعددة، مرتبطة من لوحة الورشة.
- مسودة تصميم SQL للمؤسسات والعضويات والفروع والاشتراكات المستقلة لكل فني وتخصص في `supabase/schema/ORGANIZATION_MODEL_DRAFT.sql`؛ ليست migration مطبقة.
- أضيفت شاشة Flutter أولية لإدارة المؤسسات والفروع، ومستودع بيانات لإنشاء المؤسسة عبر RPC وإنشاء الفروع وعرض العضوية والفروع؛ أضيفت اختبارات نماذج. تعتمد هذه الشاشة على تطبيق مسودة SQL بعد تحويلها إلى migrations واختبارها.
- اختبارات وحدات وواجهة أولية وGitHub Actions لتحليل Flutter وتشغيل الاختبارات وبناء APK تجريبي؛ أضيفت خطوة بناء AAB تجريبي وما زال تحققها جارياً.

## أدلة البناء
- [Run #47584811088](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47584811088): **success** على commit `a520725`؛ نجح Flutter analyze والاختبارات وبناء APK Debug وRelease test-signing ورفع الملفين.
- Artifact [technician-ai-release-test-apk](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47584811088): 24,169,374 bytes، صالح حتى 2026-12-19 وفق GitHub.
- Artifact [technician-ai-debug-apk](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47584811088): 72,327,094 bytes، صالح حتى 2026-12-19 وفق GitHub.
- [Run #47585379165](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47585379165): بدأ على commit `43752b8` لإضافة بناء Android App Bundle (AAB) ورفعه كـ artifact؛ النتيجة لم تكن قد ظهرت عند تحديث هذا الملف.
- البناء Release test-signing ليس إصداراً إنتاجياً موقعاً بمفتاح نشر خاص، كما أن AAB التجريبي لا يعد جاهزاً للنشر في المتجر.

## أحدث تغييرات واجهة التخصصات
- `apps/mobile/lib/features/specialties/specialty_catalog.dart`: بيانات 17 تخصصاً ومعرّفات ثابتة والتحقق من الاختيار المتعدد.
- `apps/mobile/lib/features/specialties/specialty_catalog_page.dart`: شاشة عرض واختيار متعددة التخصصات.
- `apps/mobile/test/specialty_catalog_page_test.dart`: اختبار واجهة الاختيار المتعدد.
- `apps/mobile/lib/features/workshop/workshop_home_page.dart`: رابط شاشة التخصصات من شريط لوحة الورشة.
- هذه الشاشة لا تحفظ اشتراكاً ولا تمنح استحقاقاً تجارياً؛ ذلك يتطلب تحققاً وتخزيناً على الخادم.

## تشغيلات CI الأحدث
- [#47585823086](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47585823086): تحقق من شاشة المؤسسات والفروع واختبارات النماذج الجديدة، قيد الانتظار عند آخر تحديث.
- [#47585379165](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47585379165): تشغيل جديد لاختبار خطوة بناء App Bundle ورفع artifact، قيد التنفيذ عند آخر تحديث.
- [#47584604781](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47584604781): نجح `flutter analyze` و`flutter test`، وبناء Debug كان جارياً عند آخر تحقق.
- [#47584756743](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47584756743): تشغيل اختبارات نموذج سجل الحالات والواجهة الجديدة، قيد التنفيذ عند آخر تحقق.
- [#47584093026](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47584093026): فشل التحليل بسبب API غير متاحة في اختبار الواجهة؛ تم إصلاح الاستدعاء في commit `719a07b`.
- [#47584243625](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47584243625): نجح `flutter analyze`، وفشل اختبار واجهة بسبب توقع نص مطابق تماماً؛ تم تصحيح assertion في commit `f6bfad7` وإعادة تشغيل CI.
- [#47584359134](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47584359134): تحقق من الإصلاح الأخير، قيد التنفيذ عند آخر تحقق.
- [#47584062185](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47584062185): قيد التنفيذ عند آخر تحقق.
- [#47584071519](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47584071519): قيد التنفيذ عند آخر تحقق.
- [#47584093026](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47584093026): قيد الانتظار عند آخر تحقق.
- لم يظهر artifact لهذه التشغيلات عند آخر تحقق؛ لا تعتبر اختبارات واجهة التخصصات ناجحة حتى يكتمل أحدث CI.

## Supabase والأمان
- تم تدقيق مسودتي SQL في 6 ديسمبر: تصحيح اقتباس أجسام الدوال، ونقل منطق الدوال ذات الامتيازات إلى schema غير مكشوفة باسم `private`، مع أغلفة RPC عامة من نوع `SECURITY INVOKER`؛ كما ينشئ إجراء المؤسسة فرعاً رئيسياً افتراضياً. هذه مراجعة نصية للمسودات فقط وليست إثباتاً لتطبيقها أو تنفيذها على قاعدة حقيقية.
- لم يتم إنشاء مشروع Supabase مستقل للتطبيق أو ربطه. المشروع الوحيد الظاهر في الاتصال الحالي يخص منتجاً آخر وهو غير نشط، لذلك لم يُستخدم.
- `WORKSHOP_SCHEMA_DRAFT.sql` مسودة تصميم، وليست migration مطبقة.
- لم تُختبر سياسات RLS على قاعدة فعلية ومستخدمين منفصلين.
- لم تُنشر Edge Functions أو بوابة AI.
- لا تضع مفاتيح service-role أو مفاتيح مزودي AI داخل تطبيق الهاتف.

## ما لا يزال مطلوباً قبل الإصدار النهائي
1. إنشاء مشروع Supabase مستقل للتطبيق ثم إعداد migrations قابلة للتكرار وتطبيقها واختبار RLS.
2. إكمال نموذج الشركات والفروع وعضويات الموظفين والأدوار والصلاحيات.
3. تنفيذ الاشتراكات المنفصلة لكل تخصص، مع انتهاء اشتراك دون حذف البيانات أو تعطيل التخصصات الأخرى.
4. إكمال ملفات العملاء والأجهزة وأوامر الصيانة وسجل الحالة والقطع المستخدمة والمرفقات والضمان.
5. إكمال المخزون والمشتريات والموردين والجرد والتنبيهات والربط بين صرف القطع وأوامر الصيانة.
6. تنفيذ عروض الأسعار والفواتير والمدفوعات والمصروفات والتقارير.
7. بناء قوالب سير العمل لكل تخصص؛ مع قصر الأجهزة الطبية على الفئة غير الحرجة.
8. بناء بوابة AI آمنة على الخادم مع حدود استخدام وسجل تدقيق.
9. استكمال الترجمة وإمكانية الوصول والعمل دون اتصال والمزامنة والنسخ الاحتياطي.
10. إعداد الهوية والأيقونة وبيانات المتجر وسياسة الخصوصية وشروط الاستخدام.
11. إعداد توقيع Android وإنتاج APK/AAB Release واختبارات أجهزة فعلية واختبارات قبول وأمان.
12. إنشاء إصدار GitHub Release بعد اجتياز بوابات الجودة والأمان.

## تغييرات تشغيل الورشة الأخيرة
- تم منع إدخال حالة أولية لأمر الصيانة من العميل؛ قاعدة البيانات تضبط الحالة الافتراضية إلى `received`.
- يحدد التطبيق انتقالات مسموحة، ويعيد الخادم التحقق منها مع قفل السجل وكتابة سجل الحالة ضمن معاملة واحدة.
- إنشاء صنف مخزون يستخدم RPC لتسجيل الرصيد الافتتاحي في دفتر الحركات بدلاً من تعديل الرصيد مباشرة.
- هذه تغييرات في الكود ومسودة SQL فقط؛ يلزم تطبيق المخطط على مشروع Supabase مستقل واختبارات تكامل/RLS قبل تفعيلها للمستخدمين.

## حالة الإصدار
**لا يوجد إصدار v1.0.0 إنتاجي حتى الآن.** يوجد أساس Flutter وورشة أولية وكتالوج تخصصات، مع بناء Debug ناجح موثق في CI. تكامل قاعدة البيانات والإدارة التجارية وبوابة الذكاء الاصطناعي والتوقيع والإصدار الإنتاجي ما زالت أعمالاً مفتوحة.

لا يُعلن اكتمال أي بند إلا بوجود commit أو migration مطبقة أو نتيجة اختبار أو سجل CI أو إصدار منشور.


## تحديث تحقق 2026-12-06 — run #47586395113
- التشغيل على commit `fb11a91fe6f0bccedb132ff7af3c0fa216883374`.
- نجح إعداد Flutter وJava وتوليد Android وتثبيت الاعتماديات.
- نجح `flutter analyze`.
- نجحت اختبارات Flutter.
- نجح بناء Debug APK ورفع artifact باسم `technician-ai-debug-apk` (72,341,342 bytes)، صالح حتى 2026-12-20 وفق GitHub.
- أُلغي تشغيل خطوة Release test-signing؛ لذلك لم يُبنَ Release APK أو AAB في هذا التشغيل.
- رابط التشغيل: https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47586395113
- هذا دليل بناء Debug فقط، وليس إصداراً إنتاجياً أو دليلاً على اكتمال Backend. لا توجد حتى الآن قاعدة Supabase مستقلة مطبقة أو اختبارات RLS فعلية.

## تحديث تحقق الكود — 2026-12-06
- أضيفت طبقة تحقق إدخال في `WorkshopRepository` قبل إرسال بيانات العملاء والأجهزة وأوامر الصيانة وأصناف المخزون إلى Supabase.
- الحقول الإلزامية تُقصّ المسافات وتُرفض إذا كانت فارغة أو تجاوزت حدود الطول، والحقول الاختيارية الفارغة تتحول إلى `null`.
- طُبّع أيضاً حقل الملاحظات في الأجهزة وحركات المخزون.
- commits: [89c5476](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/89c54768d24bba42a627de00e708efe4a509397f) و[c19d73f](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/c19d73f453ed8cc14fd7179e6b0023b21a224586).
- هذا تحقق إدخال على مستوى العميل فقط؛ لا يغني عن قيود قاعدة البيانات أو RLS. لم أعتبر التعديل ناجحاً في CI بعد، إذ لم يُرجع GitHub تشغيل Actions مرتبطاً بالـ commits عند الفحص.


## تحسين اختبارات التحقق من المدخلات — 2026-12-06
- فُصلت قواعد تطبيع وفحص النصوص من مستودع الورشة إلى `WorkshopInputValidator` مستقل قابل للاختبار.
- أضيفت اختبارات حدودية للقيم المطلوبة والاختيارية: إزالة المسافات، رفض الفراغ، الحد الأقصى للطول، وقبول القيمة عند الحد تماماً.
- الملفات: `apps/mobile/lib/features/workshop/workshop_input_validator.dart` و`apps/mobile/test/workshop_input_validator_test.dart`، مع تحديث `WorkshopRepository` لاستخدام الأداة المشتركة.
- commits: [ef35180](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/ef35180e98546613252617d431851e8e59d941b4)، [2b42564](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/2b4256411aa499278dbaf30c852c6db3fa375b2a)، [e94ebec](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/e94ebec9207934b346989985b2bf1e9a32201205).
- لم تُعلن الاختبارات ناجحة قبل ظهور نتيجة GitHub Actions الخاصة بهذه التغييرات.


## عقود الواجهات الخلفية — 2026-12-06
- أضيفت وثيقة تصميم موحدة لعقود API الإصدار الأول في `docs/API_CONTRACTS_V1_DRAFT.md`، تغطي الهوية والمؤسسات والفروع والموظفين والورشة والمخزون والعمليات التجارية والاشتراكات وبوابة AI.
- توضح الوثيقة حدود الثقة، واستجابة الأخطاء، وعزل المؤسسة/الفرع، وقواعد RLS، والتعامل الآمن مع أسرار المزودين، ومتطلبات idempotency والتدقيق.
- رابط التغيير: [commit 454e48c](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/454e48c32fc8577edb5571c5d44eeef62cf21458).
- رُبطت الوثيقة بخارطة الطريق في [commit 25865d3](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/25865d3a6ee33be61ff0e7843234cadd410d05c9).
- هذا عقد تصميم فقط؛ لا توجد Edge Functions أو REST API منشورة بعد، ولا تعتبر المسارات المذكورة متاحة للتطبيق.
- تشغيل CI رقم [47587520818](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47587520818): نجح Analyze وTest؛ كان بناء Debug APK جارياً عند آخر تحقق ولم يظهر Artifact بعد.


## تحسين التحقق من النصوص متعددة اللغات — 2026-12-06
- تم تعديل `WorkshopInputValidator` لاحتساب عدد محارف Unicode (code points) بدلاً من وحدات UTF-16 عند تطبيق حدود طول النص، لتفادي احتساب بعض الرموز التعبيرية كمحرفين في Flutter بينما تُحتسب كمحرف واحد في قواعد البيانات.
- أضيفت اختبارات حدية للنصوص التي تحتوي رموزاً تعبيرية في الحقول المطلوبة والاختيارية.
- commits: [validator](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/8a6ef618d62d5377dd99543fc45c2f071cde8f48) و[tests](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/e79b3a30dfe9ca692fa15a8204babfe09457273f).
- تشغيل CI [#47587851752](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47587851752) بدأ على تحديث الاختبارات؛ لم تكن نتائجه النهائية متاحة عند كتابة هذا السطر.


## تحسين استمرارية CI — 2026-12-06
- عُدّل `.github/workflows/flutter.yml` إلى `cancel-in-progress: false` حتى لا تلغي الدفعات المتتابعة تشغيل البناء السابق قبل إكمال تحليل Flutter والاختبارات ورفع APK/AAB.
- السبب: عدة تشغيلات متتالية أظهرت `cancelled` بعد نجاح التحليل والاختبارات وقبل اكتمال بناء APK، بسبب سياسة الإلغاء التلقائي.
- commit: [0ec2814](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/0ec281491e565641ff4041fdcb7d60568d4bb41f).
- هذا تحسين لسير CI فقط، ولا يغيّر حالة تكامل Supabase أو يحوّل البناء التجريبي إلى إصدار إنتاجي.


## إصلاح اختبار Unicode — 2026-12-06
- كشف تشغيل CI رقم [47587851752](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47587851752) خطأً حقيقياً: `optionalText` كان يقيس طول UTF-16 عبر `String.length` بينما الاختبار يتوقع عدّ نقاط Unicode مثل الرموز التعبيرية.
- تم تعديل التحقق ليستخدم `String.runes.length` مثل دالة النصوص الإلزامية.
- commit الإصلاح: [3767c8a](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/3767c8a4cdb197431f1824608e9933cddf1004ea).
- لم تُعلن نتيجة الإصلاح ناجحة بعد؛ ينتظر تشغيل CI المرتبط بالـ commit.


## التحقق من البريد الإلكتروني وUnicode — 2026-12-06
- أضيف تحقق أساسي من صيغة البريد الإلكتروني الاختياري للعميل قبل الإرسال، مع السماح بترك الحقل فارغاً، وحد أقصى 254 محرفاً.
- أصبح احتساب طول النصوص المطلوبة والاختيارية يعتمد على Unicode code points.
- أضيفت اختبارات للبريد الصحيح والخاطئ والقيمة الفارغة وحد الطول، إضافة إلى اختبارات الرموز التعبيرية.
- commits: [validator](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/216f87c5b5c8c605c9aec069951972b92bf7479e)، [repository](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/611d366761c205d5f1b50b5f974b9064159c1232)، [tests](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/bf36abd9b0c9879736b8b691415840a8e6efa96a).
- تشغيل CI رقم [47587851752](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47587851752) كشف فشل اختبار Unicode في optionalText لأن النسخة التي شُغلت كانت ما تزال تستخدم قياس UTF-16؛ تم إصلاحه في commit `216f87c`.
- التشغيل الجديد [#47587965932](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47587965932) بدأ على commit الاختبارات الجديدة، لكنه كان في حالة pending ولم تتوفر وظائف أو نتائج نهائية عند تحديث هذه الوثيقة.


## تحسين نموذج المصادقة — 2026-12-06
- أضيف `AuthInputValidator` للتحقق المحلي من صيغة البريد الإلكتروني وحده الأقصى، ورفض كلمة المرور الفارغة مع الحفاظ على النص كما أدخله المستخدم.
- رُبط التحقق بتسجيل الدخول وإنشاء الحساب واستعادة كلمة المرور.
- أصبحت استعادة كلمة المرور تعرض حالة انشغال، وتتعامل مع أخطاء الشبكة العامة دون ترك الواجهة عالقة.
- أضيفت اختبارات وحدات للبريد الصحيح والخاطئ وحد الطول وكلمة المرور الفارغة.
- commits: [validator](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/d15ee295b3abebb114afce79108c0dbdbc075c4e)، [auth UI](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/43afd9b3a088c414e74d5c4585bb41e22e85b0d1)، [tests](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/24bf99609e1cde004cd0723635129b32121624e9).
- تشغيل CI رقم [47588082182](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47588082182) مرتبط بآخر تغييرات المصادقة، وكان في قائمة الانتظار عند تحديث الحالة.


## تحسين طبقة خدمة المصادقة — 2026-12-06
- نقل تطبيق قواعد التحقق من البريد وكلمة المرور إلى `AuthService` نفسه، وليس الاكتفاء باستدعائها من واجهة تسجيل الدخول.
- أصبحت عمليات تسجيل الدخول وإنشاء الحساب واستعادة كلمة المرور تتحقق من البريد عبر `AuthInputValidator` قبل استدعاء Supabase؛ كما يُرفض حقل كلمة المرور الفارغ مع الحفاظ على النص المدخل كما هو.
- هذا يمنع تجاوز التحقق عند استدعاء خدمة المصادقة من واجهات أو تدفقات أخرى مستقبلاً.
- commit: [289c27d](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/289c27dca66f37cd74ccc6d623465fd415134664).
- يلزم انتظار GitHub Actions المرتبط بهذا التغيير؛ لم تُعلن نتيجة CI بعد.


## تحسين التحقق من بيانات المؤسسات والفروع — 2026-12-06
- أضيفت أداة `OrganizationInputValidator` مستقلة للتحقق من أسماء المؤسسات والفروع ورموز الفروع.
- أصبحت حدود طول أسماء المؤسسات والفروع تُحسب بنقاط Unicode، وتُحوّل رموز الفروع الفارغة إلى `null`، مع حد واضح لطول الرمز.
- رُبط التحقق بمستودع المؤسسات والفروع وأضيفت اختبارات للقيم العربية والرموز التعبيرية والحدود والقيم الفارغة.
- الملفات: `apps/mobile/lib/features/organizations/organization_input_validator.dart` و`apps/mobile/test/organization_input_validator_test.dart`.
- commits: [validator](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/d454b9c20f7b5cf3ac5deb38c436fe4e38053a7c) و[repository integration](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/a847990119a76f9df70685d24c2bb1c80fda6c72).
- الاختبارات أضيفت في commit منفصل؛ لا تعتبر ناجحة قبل اكتمال CI.
- ما تزال هذه واجهة ومستودع أوليين مرتبطين بمخطط SQL غير مطبق؛ لا يوجد عزل فعلي للمؤسسات حتى تشغيل migrations واختبار RLS على قاعدة مستقلة.


## تحقق CI إضافي — 2026-12-06
- اكتمل التشغيل [#47587965932](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47587965932) على commit `bf36abd9b0c9879736b8b691415840a8e6efa96a` بنتيجة **success**.
- نجح Flutter analyze والاختبارات، وبناء Debug APK وRelease test APK وAAB التجريبي ورفع الملفات الثلاثة.
- artifacts المتاحة مؤقتاً حتى 2026-12-20:
  - [Debug APK](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47587965932)
  - [Release test APK](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47587965932)
  - [Release test AAB](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47587965932)
- هذا التشغيل أقدم من تغييرات AuthService والتحقق من المؤسسات والفروع اللاحقة؛ لا يُعد دليلاً على اختبار تلك التغييرات.
- بدأ تشغيل [#47588579670](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47588579670) على commit اختبارات OrganizationInputValidator، وما يزال قيد التنفيذ؛ لم تظهر بعد نتيجة Analyze أو Test أو البناء.
- لا يوجد تشغيل CI مرتبط حالياً بالـ commit الأحدث لتحديث حالة التسليم؛ لذلك لا تُعلن اختبارات أحدث التغييرات ناجحة حتى ظهور تشغيل مناسب.


## مراجعة عزل الفروع — 2026-12-06
- أضيف قيد مرجعي في مسودة نموذج المؤسسات يجعل تعيين عضو إلى فرع مرتبطاً بعضوية قائمة في المؤسسة نفسها؛ حذف العضوية يزيل تعيينات الفروع التابعة لها.
- عُدلت سياسة قراءة الفروع في المسودة بحيث لا تكفي مطابقة سجل تعيين الفرع وحدها، بل يلزم أيضاً أن تكون عضوية المستخدم في المؤسسة نشطة.
- التغيير في ملف التصميم فقط: [commit 31dd02d](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/31dd02d8e47152f6be75ee139d39da356f2c6840).
- لم تُطبق المسودة على قاعدة بيانات، ولم تُجر اختبارات RLS فعلية؛ يلزم تحويلها إلى migrations مرتبة واختبارها بمستخدمين ومؤسستين منفصلتين قبل اعتمادها.

## تحديث تشغيل CI رقم 47588579670
- نجح Flutter analyze.
- نجحت اختبارات Flutter.
- كان بناء Debug APK جارياً وقت التحقق؛ لم تكن خطوات Release APK وAAB قد بدأت بعد.
- النتيجة الكلية لا تزال قيد التنفيذ، لذلك لا يوجد إعلان نهائي لنجاح البناء حتى اكتماله.


## نموذج حالة اشتراكات التخصصات في Flutter — 2026-12-06
- أضيف `SpecialtyEntitlement` لقراءة حالة اشتراك تخصص من استجابة خادم موثوق، بما يشمل المؤسسة والمستخدم والتخصص والحالة وتواريخ البداية والنهاية وفترة السماح.
- أضيفت دالة `isDisplayActiveAt` لتقديم مؤشر عرض فقط في الواجهة، وتتعامل مع الحالات `active`, `trialing`, `grace_period` ورفض الاشتراكات المستقبلية والمنتهية والملغاة.
- أضيفت اختبارات للحالات الزمنية وقراءة التواريخ ورفض التاريخ غير الصحيح.
- الملفات: `apps/mobile/lib/features/specialties/specialty_entitlement.dart` و`apps/mobile/test/specialty_entitlement_test.dart`.
- commits: [model](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/0efec9e72e5c4866071a64703edc8c6fa04b3dda) و[tests](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/7631517bd8af4a5597b2be241e51335239719cc7).
- هذا نموذج قراءة فقط ولا ينشئ اشتراكاً ولا يمنح صلاحية مدفوعة؛ يجب أن يظل الخادم وRLS مصدر القرار الأمني. لم يظهر بعد تشغيل CI مرتبط بهذه التغييرات عند آخر فحص.

## اكتمال تشغيل CI رقم 47588579670 — 2026-12-06
- اكتمل التشغيل بنتيجة **success** على commit `1b89e1966826da58a86a9069d95f00a649d7af8c`.
- نجح Flutter analyze والاختبارات وبناء Debug APK وRelease test APK وRelease test AAB ورفع الملفات الثلاثة.
- artifacts المسجلة لدى GitHub حتى 2026-12-20:
  - `technician-ai-debug-apk` — 72,345,911 bytes.
  - `technician-ai-release-test-apk` — 24,333,839 bytes.
  - `technician-ai-release-test-aab` — 42,943,322 bytes.
- SHA-256 كما سجله GitHub:
  - Debug APK: `ac431a37b1ad07f8ce4adc1e7578f1ae7c9889678bbfe0c6d09844a4f1b2084a`.
  - Release test APK: `104a5fca67c26e2e632f15ba965fdd3dda35f29101b783f3619bad77403910f1`.
  - Release test AAB: `a1a9a89a24f4bbfb27096a440f063e2ad5a7d949008bcade522b78960d633538`.
- رابط التشغيل: https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47588579670
- هذه ملفات بناء تجريبية؛ Release APK/AAB يستخدمان test signing ولا يمثلان توقيع النشر النهائي في Google Play.
- نجاح CI يثبت التحليل والاختبارات والبناء لهذه النسخة البرمجية فقط، ولا يثبت اكتمال تكامل Backend أو اختبارات RLS على قاعدة فعلية.


## تدفق اعتماد التخصصات داخل جلسة الورشة — 2026-12-06
- أصبحت شاشة التخصصات تقبل قائمة أولية من المعرفات، وتعيد الاختيارات المعتمدة إلى الشاشة السابقة عبر نتيجة التنقل.
- رُبطت النتيجة بلوحة الورشة؛ تحتفظ اللوحة بالتخصصات المختارة خلال الجلسة الحالية وتعرض عددها في زر التخصصات.
- أضيف اختبار واجهة يفتح الشاشة مع تخصص محدد، ويضيف تخصصاً آخر، ثم يتحقق من المعرفات المعادة وترتيبها.
- commits: [صفحة التخصصات](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/bae8b765901df91fe8acba0cc6c79be25c4ecf36)، [ربط لوحة الورشة](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/85fe6dcd8e96e6de258b823f711a6d6875a2f205)، [اختبار نتيجة التنقل](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/d8d88ae5ad6a6a0af130921f3f25bd66c2c72c87).
- هذا حفظ داخل حالة الواجهة/الجلسة فقط؛ لا يتم حفظ التفضيلات بعد تسجيل الخروج أو على جهاز آخر، ولا يمنح اشتراكاً أو صلاحية مدفوعة. يلزم backend موثوق لحفظ الاختيارات والتحقق من الاستحقاقات.
- تشغيل CI رقم [47589264882](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47589264882) بدأ على commit الاختبار الأخير؛ كانت حالته pending ولم تتوفر نتيجة نهائية أو artifacts عند آخر تحقق.


## تحسين اختيار حالات أوامر الصيانة — 2026-12-06
- أضيفت `choicesFrom` إلى نموذج حالات أوامر الصيانة لإرجاع الحالة الحالية مع الانتقالات المسموحة فقط.
- أصبحت قائمة الحالة في لوحة الورشة تعرض الانتقالات المسموحة بدلاً من جميع الحالات، لتقليل محاولات الانتقال غير الصحيح من الواجهة.
- أضيفت اختبارات لحالات `received` والحالات النهائية والحالة غير المعروفة، وللتأكد من عدم قابلية تعديل قائمة الخيارات.
- commits: [النموذج](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/0638095868ca8df843980c673ec3084d75edb447)، [واجهة الورشة](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/659984ee0676abd3a0f5fc2c495388177fe3a568)، [الاختبارات](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/c60bd66e2da3d73bf60006a41cd35de3db928e8f).
- هذا تحسين واجهة/منطق عميل؛ تبقى قاعدة البيانات مسؤولة عن فرض الانتقال الذري والتحقق الأمني.
- لم يظهر تشغيل CI مرتبط بآخر commit عند التحقق؛ لا تُعد هذه التغييرات مجتازة للاختبارات حتى ظهور نتيجة Actions ناجحة.


## اكتمال تشغيل CI رقم 47588579670 — 2026-12-06
- اكتمل التشغيل على commit `1b89e1966826da58a86a9069d95f00a649d7af8c` بنتيجة `success` بعد نجاح Analyze وTest وبناء ورفع Debug APK وRelease test APK وRelease test AAB.
- الملفات الثلاثة متاحة في صفحة [GitHub Actions run #47588579670](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47588579670)، وتنتهي صلاحية artifacts في 2026-12-20 بحسب GitHub.
- هذا التشغيل لا يشمل التغييرات اللاحقة الخاصة بتدفق اختيار التخصصات أو قائمة انتقالات حالات الصيانة؛ تشغيلاتها الأحدث ما زالت بانتظار التنفيذ/النتيجة.
- بناء Release هنا باستخدام test signing فقط، وليس مفتاح توقيع نشر إنتاجي.


## توحيد التحقق من كميات المخزون — 2026-12-06
- أضيفت دالتان مشتركتان للتحقق من الكميات: `positiveQuantity` لحركات الإدخال/الصرف التي تتطلب كمية أكبر من صفر، و`nonNegativeQuantity` للرصيد الابتدائي وحد إعادة الطلب اللذين يقبلان الصفر ويرفضان السالب.
- رُبط التحقق بمستودع الورشة بدلاً من تكرار الشروط داخله.
- أضيفت اختبارات حدود الصفر والقيم السالبة والقيم الموجبة.
- commits: [validator](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/9b637ab8826a31a74f7e4d97b37978c62661f4b9)، [repository](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/b9da3949461473d5a4d287236035a3e46692b962)، [tests](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/04d61e011e966a2f3d4eecef292620f163e22fae).
- التحقق محلي على طبقة التطبيق فقط؛ يجب أن تفرض قاعدة البيانات القيود نفسها، ولا يوجد تشغيل CI ناجح مرتبط بهذا التحديث حتى الآن.


## مؤشرات حالة المخزون في الواجهة — 2026-12-06
- أضيفت خصائص مشتقة إلى `InventoryPart`: `isLowStock` و`isOutOfStock`، مع اختبارات لحالة نفاد المخزون والمساواة مع حد إعادة الطلب وتجاوز الحد.
- أصبحت شاشة المخزون تميز نصياً بين «نفد المخزون» و«مخزون منخفض»، وتعرض أيقونة تحذير مناسبة بدلاً من إظهار رمز عام فقط.
- commits: [model](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/7e2c0d94f803bb3a325a3c55e851f09def55c665)، [UI](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/7e2c0d94f803bb3a325a3c55e851f09def55c665)، [tests](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/449265eab776a1065b5b03b77532ebdeafe52fbd).
- هذا تنبيه بصري على الرصيد الحالي فقط؛ لا ينشئ أوامر شراء تلقائية ولا يستبدل مراجعة المخزون من الخادم.
- لم يظهر CI ناجح مرتبط بآخر تغييرات التحقق ومؤشرات المخزون حتى الآن.


## تمييز الحالات النهائية لأوامر الصيانة — 2026-12-06
- أضيفت `WorkOrderStatus.isTerminal` لتحديد حالتي «تم التسليم» و«ملغي» كحالتين نهائيتين على مستوى نموذج التطبيق.
- أضيفت اختبارات للحالات النهائية والحالات غير النهائية. هذا يساعد الواجهات القادمة على إخفاء الإجراءات غير المناسبة، لكنه لا يغني عن فرض قواعد الانتقال في قاعدة البيانات.
- commits: [model](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/68c3d0ae6442493a93a4b0af82320b6cf020a62c)، [tests](https://github.com/meteo2026net-oss/TECHNICIAN-AI/commit/565f9ed6aac8bfd86cad9363e0f08927d5c2c104).
