import 'package:flutter_test/flutter_test.dart';
import 'package:technician_ai/core/app_config.dart';

void main() {
  test('rejects missing Supabase configuration', () {
    const config = AppConfig(
      supabaseUrl: '',
      supabasePublishableKey: '',
    );
    expect(config.isConfigured, isFalse);
  });

  test('accepts a project URL and publishable key', () {
    const config = AppConfig(
      supabaseUrl: 'https://example.supabase.co',
      supabasePublishableKey: 'sb_publishable_test_key',
    );
    expect(config.isConfigured, isTrue);
  });

  test('rejects a secret key in the public client configuration', () {
    const config = AppConfig(
      supabaseUrl: 'https://example.supabase.co',
      supabasePublishableKey: 'sb_secret_do_not_use_in_client',
    );
    expect(config.isConfigured, isFalse);
  });
}
