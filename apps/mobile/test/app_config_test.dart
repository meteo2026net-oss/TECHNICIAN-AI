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

  test('rejects malformed Supabase project host labels', () {
    for (final url in [
      'https://-.supabase.co',
      'https://-project.supabase.co',
      'https://project-.supabase.co',
      'https://project..supabase.co',
      'https://project_name.supabase.co',
    ]) {
      final config = AppConfig(
        supabaseUrl: url,
        supabasePublishableKey: 'sb_publishable_test_key',
      );
      expect(config.isConfigured, isFalse, reason: url);
    }
  });

  test('rejects deceptive host suffixes and non-HTTPS URLs', () {
    for (final url in [
      'https://example.supabase.co.attacker.invalid',
      'http://example.supabase.co',
      'https://example.invalid',
    ]) {
      final config = AppConfig(
        supabaseUrl: url,
        supabasePublishableKey: 'sb_publishable_test_key',
      );
      expect(config.isConfigured, isFalse, reason: url);
    }
  });

  test('accepts the standard HTTPS port and rejects nonstandard ports', () {
    const standardPort = AppConfig(
      supabaseUrl: 'https://example.supabase.co:443',
      supabasePublishableKey: 'sb_publishable_test_key',
    );
    expect(standardPort.isConfigured, isTrue);

    const nonstandardPort = AppConfig(
      supabaseUrl: 'https://example.supabase.co:8443',
      supabasePublishableKey: 'sb_publishable_test_key',
    );
    expect(nonstandardPort.isConfigured, isFalse);
  });

  test('rejects URLs with credentials, paths, queries, or fragments', () {
    for (final url in [
      'https://user@example.supabase.co',
      'https://example.supabase.co/other',
      'https://example.supabase.co?debug=true',
      'https://example.supabase.co#fragment',
    ]) {
      final config = AppConfig(
        supabaseUrl: url,
        supabasePublishableKey: 'sb_publishable_test_key',
      );
      expect(config.isConfigured, isFalse, reason: url);
    }
  });

  test('rejects a secret key in the public client configuration', () {
    const config = AppConfig(
      supabaseUrl: 'https://example.supabase.co',
      supabasePublishableKey: 'sb_secret_do_not_use_in_client',
    );
    expect(config.isConfigured, isFalse);
  });
  test('rejects an empty publishable key suffix and surrounding whitespace', () {
    for (final key in [
      'sb_publishable_',
      ' sb_publishable_test_key ',
      'sb_publishable_test key',
    ]) {
      final config = AppConfig(
        supabaseUrl: 'https://example.supabase.co',
        supabasePublishableKey: key,
      );
      expect(config.isConfigured, isFalse, reason: key);
    }
  });

}
