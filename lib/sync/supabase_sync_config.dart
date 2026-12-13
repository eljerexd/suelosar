class SupabaseSyncConfig {
  const SupabaseSyncConfig({required this.url, required this.publishableKey});

  static const String _url = String.fromEnvironment('SUPABASE_URL');
  static const String _publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );
  static const String _legacyAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );

  final String url;
  final String publishableKey;

  bool get isConfigured => url.isNotEmpty && publishableKey.isNotEmpty;

  bool get hasStructurallyValidUrl {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
      return false;
    }
    if (uri.path.isNotEmpty && uri.path != '/') {
      return false;
    }
    if (uri.hasQuery || uri.hasFragment) {
      return false;
    }
    return uri.scheme == 'https' ||
        (uri.scheme == 'http' &&
            const {'localhost', '127.0.0.1', '10.0.2.2'}.contains(uri.host));
  }

  String get keyKind {
    if (publishableKey.startsWith('sb_publishable_')) return 'publishable';
    if (_looksLikeLegacyJwt(publishableKey)) return 'legacy_anon';
    return publishableKey.isEmpty ? 'missing' : 'unknown';
  }

  bool get hasStructurallyValidKey =>
      keyKind == 'publishable' || keyKind == 'legacy_anon';

  String get safeConfigurationStatus {
    if (url.isEmpty) return 'url_missing';
    if (!hasStructurallyValidUrl) return 'url_invalid_structure';
    if (publishableKey.isEmpty) return 'key_missing';
    if (!hasStructurallyValidKey) return 'key_invalid_structure';
    return 'present_and_structurally_valid';
  }

  static bool _looksLikeLegacyJwt(String value) {
    final parts = value.split('.');
    return parts.length == 3 &&
        parts.every(
          (part) =>
              part.isNotEmpty && RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(part),
        );
  }

  factory SupabaseSyncConfig.fromEnvironment() {
    return SupabaseSyncConfig(
      url: _url.trim(),
      publishableKey:
          (_publishableKey.isNotEmpty ? _publishableKey : _legacyAnonKey)
              .trim(),
    );
  }
}
