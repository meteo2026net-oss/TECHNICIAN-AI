import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_service.dart';
import 'auth_input_validator.dart';
import 'auth_error_message.dart';

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  late final AuthService _auth;
  bool _register = false;
  bool _busy = false;
  bool _obscurePassword = true;
  String? _message;

  @override
  void initState() {
    super.initState();
    _auth = AuthService(Supabase.instance.client);
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    late final String email;
    late final String password;
    try {
      email = AuthInputValidator.email(_email.text);
      password = AuthInputValidator.password(_password.text);
    } on ArgumentError catch (error) {
      if (mounted) setState(() => _message = error.message?.toString() ?? 'تحقق من بيانات الدخول.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      if (_register) {
        await _auth.signUp(email: email, password: password);
        TextInput.finishAutofillContext();
        if (mounted) {
          setState(() => _message =
              'تم إرسال طلب التسجيل. تحقق من بريدك إذا كان تأكيد البريد مفعلاً.');
        }
      } else {
        await _auth.signIn(email: email, password: password);
        TextInput.finishAutofillContext();
        if (mounted) {
          setState(() => _message = 'تم تسجيل الدخول بنجاح.');
        }
      }
    } on AuthException catch (error) {
      if (mounted) setState(() => _message = authErrorMessage(error.message));
    } catch (_) {
      if (mounted) setState(() => _message = 'تعذر إتمام الطلب. حاول لاحقاً.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPassword() async {
    late final String email;
    try {
      email = AuthInputValidator.email(_email.text);
    } on ArgumentError catch (error) {
      if (mounted) setState(() => _message = error.message?.toString() ?? 'تحقق من البريد الإلكتروني.');
      return;
    }
    if (mounted) setState(() { _busy = true; _message = null; });
    try {
      await _auth.resetPassword(email);
      if (mounted) {
        setState(() => _message = 'إذا كان البريد مسجلاً فستصلك رسالة استعادة.');
      }
    } on AuthException catch (error) {
      if (mounted) setState(() => _message = authErrorMessage(error.message));
    } catch (_) {
      if (mounted) setState(() => _message = 'تعذر إرسال طلب الاستعادة. حاول لاحقاً.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('TECHNICIAN AI')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: AutofillGroup(
            child: ListView(
              padding: const EdgeInsets.all(24),
              shrinkWrap: true,
              children: [
                const Icon(Icons.handyman_outlined, size: 56),
                const SizedBox(height: 16),
                Text(
                  _register ? 'إنشاء حساب فني' : 'تسجيل الدخول',
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'البريد الإلكتروني',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _password,
                  obscureText: _obscurePassword,
                  autofillHints: [_register ? AutofillHints.newPassword : AutofillHints.password],
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) {
                    if (!_busy) _submit();
                  },
                  decoration: InputDecoration(
                    labelText: 'كلمة المرور',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      tooltip: _obscurePassword ? 'إظهار كلمة المرور' : 'إخفاء كلمة المرور',
                      onPressed: () => setState(
                        () => _obscurePassword = !_obscurePassword,
                      ),
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: Text(_busy
                      ? 'يرجى الانتظار...'
                      : _register
                          ? 'إنشاء الحساب'
                          : 'دخول'),
                ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() => _register = !_register),
                  child: Text(_register
                      ? 'لديك حساب؟ تسجيل الدخول'
                      : 'إنشاء حساب جديد'),
                ),
                TextButton(
                  onPressed: _busy ? null : _resetPassword,
                  child: const Text('نسيت كلمة المرور؟'),
                ),
                if (_message != null) ...[
                  const SizedBox(height: 12),
                  Text(_message!, textAlign: TextAlign.center),
                ],
            ],
            ),
          ),
        ),
      ),
    );
  }
}
