import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/features/auth/auth_error_message.dart';

void main() {
  test('maps invalid credentials to safe Arabic guidance', () {
    expect(
      authErrorMessage('Invalid login credentials'),
      'البريد الإلكتروني أو كلمة المرور غير صحيحة.',
    );
  });

  test('maps unconfirmed email and duplicate registration', () {
    expect(
      authErrorMessage('Email not confirmed'),
      'يرجى تأكيد بريدك الإلكتروني قبل تسجيل الدخول.',
    );
    expect(
      authErrorMessage('User already registered'),
      'هذا البريد مسجل بالفعل. جرّب تسجيل الدخول أو استعادة كلمة المرور.',
    );
  });

  test('maps rate limits without exposing provider details', () {
    expect(
      authErrorMessage('Email rate limit exceeded'),
      'تم تجاوز عدد المحاولات المسموح مؤقتاً. انتظر قليلاً ثم أعد المحاولة.',
    );
  });

  test('uses a generic safe message for unknown provider errors', () {
    expect(
      authErrorMessage('Internal database host: db-private-01'),
      'تعذر إتمام طلب المصادقة. تحقق من الاتصال والإعدادات ثم حاول مجدداً.',
    );
  });
}
