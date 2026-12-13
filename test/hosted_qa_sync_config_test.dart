import 'package:flutter_test/flutter_test.dart';
import 'package:suelosar/sync/hosted_qa_sync_config.dart';
import 'package:suelosar/sync/supabase_sync_config.dart';

void main() {
  HostedQaSyncConfig config({
    String ref = 'qaexampleproject1234',
    String url = 'https://qaexampleproject1234.supabase.co',
    String key = 'sb_publishable_test_only',
  }) => HostedQaSyncConfig(
    supabase: SupabaseSyncConfig(url: url, publishableKey: key),
    projectRef: ref,
  );

  test('accepts a dedicated HTTPS Supabase project and publishable key', () {
    expect(config().validationError, isNull);
  });

  test('blocks the production project even when the URL matches it', () {
    const productionRef = 'ldmnlgeqcriebrwhrgdl';
    final result = config(
      ref: productionRef,
      url: 'https://$productionRef.supabase.co',
    );

    expect(result.validationError, contains('productivo'));
  });

  test('rejects URL and project-ref mismatches', () {
    final result = config(url: 'https://differentproject123456.supabase.co');

    expect(result.validationError, contains('no coincide'));
  });

  test('rejects non-HTTPS and non-Supabase endpoints', () {
    final result = config(url: 'http://127.0.0.1:55501');

    expect(result.validationError, contains('no coincide'));
  });

  test('rejects secret or legacy keys instead of allowing them in the APK', () {
    final result = config(key: 'sb_secret_never_for_mobile');

    expect(result.validationError, contains('publishable'));
  });

  test('fails closed when environment values are missing', () {
    final result = config(ref: '', url: '', key: '');

    expect(result.validationError, contains('Falta'));
  });
}
