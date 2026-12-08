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
        RegExp(r'^[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.supabase\.co &&
        uri.userInfo.isEmpty &&
        (!uri.hasPort || uri.port == 443) &&
        (uri.path.isEmpty || uri.path == '/') &&
        uri.query.isEmpty &&
        uri.fragment.isEmpty;
    const publishablePrefix = 'sb_publishable_';
    final validPublishableKey =
        supabasePublishableKey == supabasePublishableKey.trim() &&
        supabasePublishableKey.startsWith(publishablePrefix) &&
        supabasePublishableKey.length > publishablePrefix.length &&
        !supabasePublishableKey.contains(RegExp(r'\s'));
    return validProjectUrl && validPublishableKey;
  }

  factory AppConfig.fromEnvironment() {
    return const AppConfig(
      supabaseUrl: String.fromEnvironment('SUPABASE_URL'),
      supabasePublishableKey:
          String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
    );
  }
}
).hasMatch(uri.host) &&
        uri.userInfo.isEmpty &&
        (!uri.hasPort || uri.port == 443) &&
        (uri.path.isEmpty || uri.path == '/') &&
        uri.query.isEmpty &&
        uri.fragment.isEmpty;
    const publishablePrefix = 'sb_publishable_';
    final validPublishableKey =
        supabasePublishableKey == supabasePublishableKey.trim() &&
        supabasePublishableKey.startsWith(publishablePrefix) &&
        supabasePublishableKey.length > publishablePrefix.length &&
        !supabasePublishableKey.contains(RegExp(r'\s'));
    return validProjectUrl && validPublishableKey;
  }

  factory AppConfig.fromEnvironment() {
    return const AppConfig(
      supabaseUrl: String.fromEnvironment('SUPABASE_URL'),
      supabasePublishableKey:
          String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
    );
  }
}
