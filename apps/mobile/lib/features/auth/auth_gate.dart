import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../workshop/workshop_home_page.dart';
import 'auth_page.dart';
import 'password_recovery_page.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final client = Supabase.instance.client;
    return StreamBuilder<AuthState>(
      stream: client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        if (snapshot.data?.event == AuthChangeEvent.passwordRecovery) {
          return const PasswordRecoveryPage();
        }
        if (client.auth.currentSession != null) {
          return const WorkshopHomePage();
        }
        // Supabase's auth stream may not emit an initial event for a signed-out
        // user. Render the sign-in page immediately instead of waiting forever.
        return const AuthPage();
      },
    );
  }
}
