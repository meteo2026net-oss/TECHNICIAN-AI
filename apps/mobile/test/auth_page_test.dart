import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:technician_ai/features/auth/auth_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://unit-test.supabase.co',
      publishableKey: 'sb_publishable_unit_test_key',
    );
  });

  testWidgets('rejects an invalid email before attempting sign in',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AuthPage()));

    expect(find.byType(AutofillGroup), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'not-an-email');
    await tester.enterText(find.byType(TextField).last, 'valid-password');
    await tester.tap(find.widgetWithText(FilledButton, 'دخول'));
    await tester.pump();

    expect(find.text('أدخل عنوان بريد إلكتروني صالحاً.'), findsOneWidget);
  });

  testWidgets('password recovery validates email before contacting backend',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AuthPage()));

    await tester.enterText(find.byType(TextField).first, 'invalid');
    await tester.tap(find.text('نسيت كلمة المرور؟'));
    await tester.pump();

    expect(find.text('أدخل عنوان بريد إلكتروني صالحاً.'), findsOneWidget);
  });

  testWidgets('registration switches password autofill to new password',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AuthPage()));

    await tester.tap(find.text('إنشاء حساب جديد'));
    await tester.pump();

    final passwordField = tester.widget<TextField>(find.byType(TextField).last);
    expect(passwordField.autofillHints, contains(AutofillHints.newPassword));
  });

  testWidgets('password visibility control toggles obscuring', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: AuthPage()),
    );

    final passwordField = find.byType(TextField).last;
    expect(tester.widget<TextField>(passwordField).obscureText, isTrue);

    await tester.tap(find.byTooltip('إظهار كلمة المرور'));
    await tester.pump();

    expect(tester.widget<TextField>(passwordField).obscureText, isFalse);
    expect(find.byTooltip('إخفاء كلمة المرور'), findsOneWidget);
  });
}