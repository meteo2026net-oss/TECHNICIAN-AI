import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/main.dart';

void main() {
  testWidgets('shows app title and all 17 specialties', (tester) async {
    await tester.pumpWidget(const TechnicianAiApp());

    expect(find.text('TECHNICIAN AI'), findsOneWidget);
    expect(find.text('صيانة الهواتف المحمولة'), findsOneWidget);
    expect(TechnicianHomePage.specialties, hasLength(17));

    await tester.scrollUntilVisible(
      find.text('ملحقات الكمبيوتر'),
      300,
      scrollable: find.byType(Scrollable),
    );
    expect(find.text('ملحقات الكمبيوتر'), findsOneWidget);
  });
}
