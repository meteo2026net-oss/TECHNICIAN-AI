import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:technician_ai/features/auth/auth_page.dart';

void main() {
  setUpAll(() async {
    await Supabase.initialize(
      url: 'https://unit-test.supabase.co',
      publishableKey: 'sb_publishable_unit_test_key',
    );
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