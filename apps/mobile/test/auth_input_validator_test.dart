import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/features/auth/auth_input_validator.dart';

void main() {
  group('AuthInputValidator.email', () {
    test('trims a valid email address', () {
      expect(
        AuthInputValidator.email('  technician@example.com  '),
        'technician@example.com',
      );
    });

    test('rejects malformed email addresses', () {
      expect(() => AuthInputValidator.email('invalid'), throwsArgumentError);
      expect(
        () => AuthInputValidator.email('technician@example'),
        throwsArgumentError,
      );
    });

    test('rejects addresses longer than 254 characters', () {
      final localPart = List.filled(250, 'a').join();
      expect(
        () => AuthInputValidator.email('$localPart@example.com'),
        throwsArgumentError,
      );
    });
  });

  group('AuthInputValidator.password', () {
    test('requires a non-empty password', () {
      expect(() => AuthInputValidator.password(''), throwsArgumentError);
    });

    test('preserves the entered password exactly', () {
      expect(AuthInputValidator.password('  pass word  '), '  pass word  ');
    });

    test('rejects passwords above the input safety limit', () {
      expect(
        () => AuthInputValidator.password(List.filled(1025, 'x').join()),
        throwsArgumentError,
      );
    });

    test('accepts a password at the input safety limit', () {
      final password = List.filled(1024, 'x').join();
      expect(AuthInputValidator.password(password), password);
    });
  });
}
