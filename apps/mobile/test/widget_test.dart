import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/main.dart';

void main() {
  testWidgets('shows setup gate when Supabase configuration is absent',
      (tester) async {
    await tester.pumpWidget(const TechnicianAiApp());

    expect(find.text('TECHNICIAN AI'), findsOneWidget);
    expect(find.text('يلزم إعداد الاتصال بالخلفية'), findsOneWidget);
  });
}
