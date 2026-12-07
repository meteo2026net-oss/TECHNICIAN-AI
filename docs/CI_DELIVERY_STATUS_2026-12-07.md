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
