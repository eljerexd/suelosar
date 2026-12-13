import 'supabase_sync_config.dart';

class HostedQaSyncConfig {
  const HostedQaSyncConfig({required this.supabase, required this.projectRef});

  static const String _projectRef = String.fromEnvironment(
    'SUPABASE_QA_PROJECT_REF',
  );
  static const String _productionProjectRef = 'ldmnlgeqcriebrwhrgdl';

  final SupabaseSyncConfig supabase;
  final String projectRef;

  String? get validationError {
    if (!supabase.isConfigured || projectRef.isEmpty) {
      return 'Falta la configuración local del proyecto Supabase QA.';
    }
    if (!RegExp(r'^[a-z0-9]{20}$').hasMatch(projectRef)) {
      return 'La referencia del proyecto QA no tiene un formato válido.';
    }
    if (projectRef == _productionProjectRef) {
      return 'La aplicación QA bloqueó el proyecto productivo.';
    }
    if (!supabase.publishableKey.startsWith('sb_publishable_')) {
      return 'La QA requiere una clave publishable; nunca una clave secreta.';
    }

    final uri = Uri.tryParse(supabase.url);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host != '$projectRef.supabase.co' ||
        uri.userInfo.isNotEmpty ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        uri.hasQuery ||
        uri.hasFragment) {
      return 'La URL no coincide exactamente con el proyecto QA declarado.';
    }
    return null;
  }

  void requireSafeProject() {
    final error = validationError;
    if (error != null) throw StateError(error);
  }

  String get projectHost =>
      Uri.tryParse(supabase.url)?.host ?? 'no configurado';

  factory HostedQaSyncConfig.fromEnvironment() => HostedQaSyncConfig(
    supabase: SupabaseSyncConfig.fromEnvironment(),
    projectRef: _projectRef.trim(),
  );
}
