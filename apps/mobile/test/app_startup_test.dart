import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/main.dart';

void main() {
  testWidgets('shows safe setup guidance when backend configuration is absent',
      (tester) async {
    await tester.pumpWidget(const TechnicianAiApp());

    expect(find.text('TECHNICIAN AI'), findsOneWidget);
    expect(find.text('يلزم إعداد الاتصال بالخلفية'), findsOneWidget);
    expect(
      find.textContaining('لا تضع مفاتيح Secret أو Service Role'),
      findsOneWidget,
    );
    expect(find.text('دخول'), findsNothing);
  });

  testWidgets('renders the setup screen in right-to-left direction',
      (tester) async {
    await tester.pumpWidget(const TechnicianAiApp());

    final setupHeading = find.text('يلزم إعداد الاتصال بالخلفية');
    expect(
      Directionality.of(tester.element(setupHeading)),
      TextDirection.rtl,
    );
  });
  testWidgets('shows safe recovery guidance when Supabase initialization fails',
      (tester) async {
    await tester.pumpWidget(
      const TechnicianAiApp(initializationFailed: true),
    );

    expect(find.text('تعذر تهيئة الاتصال بالخلفية'), findsOneWidget);
    expect(
      find.textContaining('تحقق من رابط المشروع ومفتاح Publishable'),
      findsOneWidget,
    );
    expect(find.text('دخول'), findsNothing);
  });

}
