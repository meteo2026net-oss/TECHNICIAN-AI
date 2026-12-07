import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:technician_ai/features/auth/auth_gate.dart';
import 'package:technician_ai/features/auth/auth_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://auth-gate-test.supabase.co',
      publishableKey: 'sb_publishable_auth_gate_test_key',
    );
  });

  testWidgets('shows sign in immediately when no session exists',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AuthGate()));
    await tester.pump();

    expect(find.byType(AuthPage), findsOneWidget);
    expect(find.text('تسجيل الدخول'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
