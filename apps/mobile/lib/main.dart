import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/app_config.dart';
import 'features/auth/auth_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = AppConfig.fromEnvironment();
  var supabaseConfigured = false;
  var initializationFailed = false;
  if (config.isConfigured) {
    try {
      await Supabase.initialize(
        url: config.supabaseUrl,
        publishableKey: config.supabasePublishableKey,
      );
      supabaseConfigured = true;
    } catch (_) {
      // Invalid runtime configuration must not crash app startup.
      initializationFailed = true;
    }
  }
  runApp(TechnicianAiApp(
    supabaseConfigured: supabaseConfigured,
    initializationFailed: initializationFailed,
  ));
}

class TechnicianAiApp extends StatelessWidget {
  const TechnicianAiApp({
    super.key,
    this.supabaseConfigured = false,
    this.initializationFailed = false,
  });

  final bool supabaseConfigured;
  final bool initializationFailed;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TECHNICIAN AI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF176B87),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: supabaseConfigured
            ? const AuthGate()
            : SetupRequiredPage(initializationFailed: initializationFailed),
      ),
    );
  }
}

class SetupRequiredPage extends StatelessWidget {
  const SetupRequiredPage({super.key, this.initializationFailed = false});

  final bool initializationFailed;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('TECHNICIAN AI')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_outlined, size: 52),
              const SizedBox(height: 16),
              Text(
                initializationFailed
                    ? 'تعذر تهيئة الاتصال بالخلفية'
                    : 'يلزم إعداد الاتصال بالخلفية',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                initializationFailed
                    ? 'فشل تهيئة إعدادات Supabase. تحقق من رابط المشروع ومفتاح Publishable ثم أعد بناء التطبيق. لا تضع مفاتيح Secret أو Service Role داخل التطبيق.'
                    : 'أضف عنوان Supabase ومفتاح Publishable عبر '
                        'خيارات البناء. لا تضع مفاتيح Secret أو Service Role '
                        'داخل التطبيق.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
