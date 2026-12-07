import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:technician_ai/features/auth/password_recovery_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://password-recovery-test.supabase.co',
      publishableKey: 'sb_publishable_password_recovery_test_key',
    );
  });

  testWidgets('rejects a password shorter than eight characters',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: PasswordRecoveryPage()),
    );

    await tester.enterText(find.byType(TextField).first, 'short');
    await tester.enterText(find.byType(TextField).last, 'short');
    await tester.tap(find.text('حفظ كلمة المرور'));
    await tester.pump();

    expect(find.text('يجب أن تتكون كلمة المرور من 8 أحرف على الأقل.'),
        findsOneWidget);
  });

  testWidgets('rejects mismatched password confirmation', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: PasswordRecoveryPage()),
    );

    await tester.enterText(find.byType(TextField).first, 'long-password');
    await tester.enterText(find.byType(TextField).last, 'different-password');
    await tester.tap(find.text('حفظ كلمة المرور'));
    await tester.pump();

    expect(find.text('تأكيد كلمة المرور غير مطابق.'), findsOneWidget);
  });
}
