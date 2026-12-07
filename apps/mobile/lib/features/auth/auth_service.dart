import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_input_validator.dart';

class AuthService {
  AuthService(this._client);

  final SupabaseClient _client;

  User? get currentUser => _client.auth.currentUser;

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    await _client.auth.signInWithPassword(
      email: AuthInputValidator.email(email),
      password: AuthInputValidator.password(password),
    );
  }

  Future<void> signUp({
    required String email,
    required String password,
  }) async {
    await _client.auth.signUp(
      email: AuthInputValidator.email(email),
      password: AuthInputValidator.password(password),
    );
  }

  Future<void> resetPassword(String email) async {
    await _client.auth.resetPasswordForEmail(
      AuthInputValidator.email(email),
    );
  }

  Future<void> updatePassword(String password) async {
    await _client.auth.updateUser(
      UserAttributes(password: AuthInputValidator.password(password)),
    );
  }

  Future<void> signOut() => _client.auth.signOut();
}
