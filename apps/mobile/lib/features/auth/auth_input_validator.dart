class AuthInputValidator {
  const AuthInputValidator._();

  static String email(String value) {
    final normalized = value.trim();
    final valid = RegExp(r'^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$')
        .hasMatch(normalized);
    if (!valid || normalized.length > 254) {
      throw ArgumentError.value(
        value,
        'email',
        'أدخل عنوان بريد إلكتروني صالحاً.',
      );
    }
    return normalized;
  }

  static String password(String value) {
    if (value.isEmpty) {
      throw ArgumentError.value(
        value,
        'password',
        'كلمة المرور مطلوبة.',
      );
    }
    if (value.length > 1024) {
      throw ArgumentError.value(
        value,
        'password',
        'كلمة المرور طويلة جداً.',
      );
    }
    return value;
  }
}
