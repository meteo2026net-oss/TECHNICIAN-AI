# حالة تحقق التسليم — 7 ديسمبر 2026

هذا السجل يلخص نتائج GitHub Actions المرصودة. لا يغيّر حالة نشر Backend أو توقيع الإنتاج.

## أحدث تشغيلات مكتملة

| التشغيل | Commit | النتيجة | Debug APK | Release test APK | Release test AAB |
|---|---|---|---:|---:|---:|
| [#821](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47816009116) | `edbc1a1` | نجاح كامل | 72,537,698 B | 24,859,781 B | 43,460,224 B |
| [#822](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47816059570) | `17f682c` | نجاح كامل | 72,537,695 B | 24,859,776 B | 43,460,230 B |
| [#823](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47816197645) | `6ffddad` | نجاح كامل | 72,537,799 B | 24,859,844 B | 43,460,554 B |

نجحت في هذه التشغيلات وظائف Flutter Analyze وFlutter Tests وPostgreSQL 16 وSQL draft guard وبناء ورفع حزم Android الثلاث. تنتهي صلاحية Artifacts في 21 ديسمبر 2026 وفق GitHub.

## تشغيلات أحدث لا تزال قيد التحقق

- [#824](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47816565189) على commit `123f8a8`: PostgreSQL 16 نجح، وFlutter Analyze والاختبارات نجحت، وبُني Debug APK؛ كانت مراحل Release APK وAAB لا تزال قيد التنفيذ عند آخر فحص.
- [#825](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47816650246) على commit `73aab43`: PostgreSQL 16 نجح، وFlutter Analyze والاختبارات نجحت، وبُني Debug APK؛ كانت مراحل رفع Debug وبناء Release APK وAAB لا تزال قيد التنفيذ عند آخر فحص.
- لا تُحسب التشغيلات #824 و#825 نجاحاً نهائياً قبل انتهاء الوظيفة المحمولة ورفع كل الحزم.

## حالة Backend وإصدار الإنتاج

- ملفات `supabase/schema/` مسودات تصميم واختبار؛ لم تُحوّل بعد إلى migrations منشورة.
- لا يوجد مشروع Supabase مخصص ومؤكد لهذا التطبيق منشور على staging أو production.
- اختبارات PostgreSQL 16 الحالية تعمل على قاعدة مؤقتة في CI؛ لا تثبت اتصال التطبيق بخادم مستضاف أو اجتياز E2E/RLS على staging.
- حزم Release الحالية موقعة بمفتاح اختبار CI، وليست موقعة بمفتاح إنتاج يملكه صاحب التطبيق.
- لذلك لا يجوز وصف هذه الحزم بأنها إصدار إنتاج جاهز أو الادعاء بأن Backend حي ومتصل. تبقى بوابات النشر: مشروع مخصص، migrations مراجعة، اختبار عزل وصلاحيات على staging بحسابات منفصلة، اختبار التزامن والنسخ الاحتياطي والاستعادة، ثم توقيع Android إنتاجي.

## تغييرات Flutter التي تغطيها التشغيلات الأخيرة

- حماية تحديث نطاق المؤسسة/الفرع من استجابات الطلبات القديمة.
- إخفاء مؤشرات الفرع السابق أثناء تحميل بيانات الفرع الجديد.
- منع الاحتفاظ بفرع لا ينتمي إلى المؤسسة المحددة.
- تجاهل استجابات تفضيلات التخصصات القديمة بعد تبديل المؤسسة أو الطلب.
- معالجة تحذيرات استخدام BuildContext بعد await، مع اختبارات الانحدار المرتبطة بها.

المصدر المرجعي التفصيلي: [docs/DELIVERY_STATUS.md](./DELIVERY_STATUS.md).

## تحديث بعد إغلاق CI #824 و#825

اكتمل التشغيلان [#824](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47816565189) و[#825](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47816650246) بنجاح كامل، بما في ذلك SQL guard وPostgreSQL 16 وFlutter Analyze وFlutter Tests وDebug APK وRelease Test APK وRelease Test AAB.

- #824: Debug APK ‏72,538,617 B؛ Release Test APK ‏24,859,832 B؛ Release Test AAB ‏43,460,667 B.
- #825: Debug APK ‏72,538,844 B؛ Release Test APK ‏24,860,141 B؛ Release Test AAB ‏43,460,930 B.

## تحسين تمرير إعداد Backend إلى حزم Android

- commit `97b5b50`: أضيف تمرير `TECHNICIAN_AI_SUPABASE_URL` و`TECHNICIAN_AI_SUPABASE_PUBLISHABLE_KEY` من GitHub Actions Secrets إلى أوامر بناء Flutter عبر `--dart-define`.
- يرفض CI حالة ضبط أحد المتغيرين دون الآخر، ويتحقق من صيغة رابط Supabase ومن بادئة المفتاح العام دون طباعة قيمته.
- إذا لم تُضبط القيمتان، تبقى حزم CI حزم اختبار غير مهيأة وتعرض شاشة إعداد الاتصال؛ لا يدّعي CI وجود Backend.
- وثّق `apps/mobile/README.md` أسماء الأسرار المطلوبة وطريقة إعدادها بعد توفير مشروع Supabase مخصص.
- CI #826 على commit `97b5b50` و#827 على تحديث التوثيق بدأا للتحقق من تغييرات مسار البناء؛ لا تُسجل نتيجة نهائية قبل اكتمالهما.

هذا التحسين يجهّز خط البناء لحقن إعدادات مشروع مخصص عند توفره، لكنه لا ينشئ مشروع Supabase ولا ينشر SQL ولا يحوّل حزم الاختبار إلى توقيع إنتاجي.


## تحقق إعداد Backend الاختياري وبناء Android — CI #826 و#827 — 2026-12-07

- أُضيف إلى workflow فحص إعداد Supabase الاختياري: يقبل غياب القيمتين مع توضيح أن الحزمة ستعرض شاشة الإعداد، ويرفض وجود قيمة واحدة فقط، ويتحقق من صيغة رابط المشروع ومفتاح Publishable دون طباعة المفتاح.
- تمرر أوامر بناء Debug APK وRelease test APK وRelease test AAB القيمتين عبر dart-define. هذا لا ينشر قاعدة البيانات ولا يثبت اتصالاً حياً.
- CI [#826](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47817605268) و[#827](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47817612646) اكتمل كلاهما بنجاح: PostgreSQL drafts وSQL guard وFlutter Analyze وFlutter Tests وبناء Android للأنواع الثلاثة.
- artifacts في #826: Debug APK = 72,538,848 bytes؛ Release test APK = 24,860,141 bytes؛ Release test AAB = 43,460,961 bytes. وفي #827: Debug APK = 72,538,848 bytes؛ Release test APK = 24,860,132 bytes؛ Release test AAB = 43,460,938 bytes. صلاحية الملفات حتى 2026-12-21.
- توقيع APK/AAB ما زال اختبارياً. لا يوجد مشروع Supabase مخصص منشور أو migrations مستضافة؛ يلزم إعداد أسرار المستودع `TECHNICIAN_AI_SUPABASE_URL` و`TECHNICIAN_AI_SUPABASE_PUBLISHABLE_KEY` بعد توفير مشروع مخصص ونشر migrations المراجعة.

## متابعة أحدث إصلاحات Flutter — CI #844 إلى #850

- اكتملت [#844](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47823837345) بنجاح كامل بعد إصلاح اختبار اتجاه RTL؛ ونجحت وظائف PostgreSQL 16 وSQL guard وFlutter Analyze وFlutter Tests وبناء Debug APK وRelease test APK وAAB.
- اكتملت [#845](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47823935390) و[#846](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47823942959) بنجاح كامل. #845: Debug APK ‏72,541,581 B، Release test APK ‏24,860,156 B، Release test AAB ‏43,462,601 B. #846: Debug APK ‏72,541,581 B، Release test APK ‏24,860,167 B، Release test AAB ‏43,462,584 B.
- أصلح commit `8f4beb3` خطأ `const` في شاشة معالجة فشل تهيئة Supabase. في [#849](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47824580968) اجتاز PostgreSQL 16 وSQL guard وFlutter Analyze وFlutter Tests؛ كان بناء Debug APK جارياً عند آخر تحديث، لذلك لا نسجل التشغيل نجاحاً كاملاً أو ننسب إليه حزم Android بعد.
- أضيفت إعادة محاولة مستقلة عند فشل تحميل الفروع وأعضاء المؤسسة وسجل التدقيق والدعوات واشتراكات التخصصات في commit `96b9815`. يجري التحقق في [#850](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47825066705)؛ كانت وظائف PostgreSQL وFlutter لا تزال قيد التنفيذ عند آخر تحديث.
- #847 و#848 فشلا في Flutter Analyze بسبب تعبير `const` الشرطي في شاشة بدء التطبيق؛ عولج السبب في `8f4beb3` ويغطيه #849. لا تُحتسب تلك التشغيلات نجاحاً.
- جميع حزم Release المذكورة حزم اختبار بتوقيع CI وليست موقعة بمفتاح إنتاج المالك. مسودات Supabase لم تُنشر على مشروع مخصص، لذلك لا تزال اختبارات التكامل المستضاف وتوقيع الإنتاج بوابات مفتوحة.

## تحديث متابعة التسليم — إصلاحات 7 ديسمبر (CI #849 إلى #852)

- اكتمل [#849](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47824580968) على commit `8f4beb3` بنجاح كامل: PostgreSQL 16 وSQL guard وFlutter Analyze وFlutter Tests وDebug APK وRelease test APK وRelease test AAB.
  - Debug APK: 72,542,330 bytes.
  - Release test APK: 24,859,997 bytes.
  - Release test AAB: 43,463,454 bytes.
  - تنتهي صلاحية artifacts في 21 ديسمبر 2026؛ حمّلها من تبويب Artifacts في صفحة التشغيل قبل ذلك التاريخ.
- فشل [#850](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47825066705) و[#851](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47825358670) في Flutter Analyze بسبب أربع تأكيدات null غير لازمة في صفحة إدارة المؤسسة؛ كانت اختبارات PostgreSQL ناجحة في التشغيلين.
- عولجت التأكيدات غير اللازمة في commit `98c7c96`، ويجري التحقق منه في [#852](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47825409106). عند آخر فحص نجح PostgreSQL 16 وSQL guard وFlutter Analyze وFlutter Tests، وكان بناء Android Debug APK جارياً؛ لم تكن حزم هذا التشغيل قد رُفعت بعد.
- commit `5293e30` أضاف حالات إعادة محاولة آمنة في سجلات التجارة، وcommit `98c7c96` أزال التحذيرات التي ظهرت بعد ذلك. لا تُنسب نتيجة #852 إلى هذه التغييرات حتى يكتمل التشغيل.
- تظل حالة Backend كما هي: مسودات SQL غير منشورة، ولا يوجد مشروع Supabase مخصص موصول بالتطبيق. كما أن حزم #849 بتوقيع اختبار CI وليست إصداراً إنتاجياً موقعاً بمفتاح المالك.

### متابعة #852 بعد اكتمال البناء الأولي

- اكتمل بناء Debug APK ورفعه في [#852](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47825409106) بحجم 72,543,777 bytes.
- نجح PostgreSQL 16 وSQL guard وFlutter Analyze وFlutter Tests.
- عند آخر فحص كان بناء Release test APK جارياً؛ لم تُرفع بعد حزم Release test APK وAAB، لذلك يظل التشغيل قيد التنفيذ ولا يُسجل نجاحاً كاملاً.
- لا يغيّر ذلك بوابات نشر Backend أو توقيع الإنتاج المذكورة أعلاه.

