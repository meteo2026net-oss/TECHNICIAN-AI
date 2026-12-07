/// Converts provider authentication errors into safe, localized guidance.
///
/// Provider messages are intentionally not displayed verbatim because they may
/// contain implementation details that are not useful to end users.
String authErrorMessage(String providerMessage) {
  final message = providerMessage.trim().toLowerCase();

  if (message.contains('invalid login credentials') ||
      message.contains('invalid credentials')) {
    return 'البريد الإلكتروني أو كلمة المرور غير صحيحة.';
  }
  if (message.contains('email not confirmed') ||
      message.contains('email_not_confirmed')) {
    return 'يرجى تأكيد بريدك الإلكتروني قبل تسجيل الدخول.';
  }
  if (message.contains('user already registered') ||
      message.contains('already been registered') ||
      message.contains('user_already_exists')) {
    return 'هذا البريد مسجل بالفعل. جرّب تسجيل الدخول أو استعادة كلمة المرور.';
  }
  if (message.contains('password should be at least') ||
      message.contains('password is too short')) {
    return 'كلمة المرور أقصر من الحد المطلوب. اختر كلمة مرور أطول.';
  }
  if (message.contains('email rate limit') ||
      message.contains('rate limit exceeded') ||
      message.contains('too many requests')) {
    return 'تم تجاوز عدد المحاولات المسموح مؤقتاً. انتظر قليلاً ثم أعد المحاولة.';
  }
  if (message.contains('user not found') ||
      message.contains('email address not authorized')) {
    return 'تعذر العثور على الحساب أو أن البريد غير مسموح به.';
  }
  return 'تعذر إتمام طلب المصادقة. تحقق من الاتصال والإعدادات ثم حاول مجدداً.';
}
