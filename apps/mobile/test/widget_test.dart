import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/main.dart';

void main() {
  testWidgets('shows app title and all 17 specialties', (tester) async {
    await tester.pumpWidget(const TechnicianAiApp());

    expect(find.text('TECHNICIAN AI'), findsOneWidget);
    expect(find.text('صيانة الهواتف المحمولة'), findsOneWidget);
    expect(find.text('ملحقات الكمبيوتر'), findsOneWidget);
    expect(TechnicianHomePage.specialties, hasLength(17));
  });
}
