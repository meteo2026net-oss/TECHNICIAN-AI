class AppConfig {
  const AppConfig({
    required this.supabaseUrl,
    required this.supabasePublishableKey,
  });

  final String supabaseUrl;
  final String supabasePublishableKey;

  bool get isConfigured {
    final uri = Uri.tryParse(supabaseUrl);
    final validProjectUrl = uri != null &&
        supabaseUrl == supabaseUrl.trim() &&
        uri.scheme == 'https' &&
        RegExp(r'^[a-z0-9-]+\\.supabase\\.co$').hasMatch(uri.host) &&
        uri.userInfo.isEmpty &&
        (uri.hasPort == false || uri.port == 443) &&
        (uri.path.isEmpty || uri.path == '/') &&
        uri.query.isEmpty &&
        uri.fragment.isEmpty;
    return validProjectUrl &&
        supabasePublishableKey.startsWith('sb_publishable_');
  }

  factory AppConfig.fromEnvironment() {
    return const AppConfig(
      supabaseUrl: String.fromEnvironment('SUPABASE_URL'),
      supabasePublishableKey:
          String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
    );
  }
}
