import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:suelosar/sync/supabase_sync_config.dart';
import 'package:suelosar/sync_hosted_qa_main.dart';

void main() {
  test(
    'health probe sends a read-only request with the configured key',
    () async {
      var requestedUri = Uri();
      var keyHeader = '';
      final client = MockClient((request) async {
        requestedUri = request.url;
        keyHeader = request.headers['apikey'] ?? '';
        expect(request.method, 'GET');
        return http.Response('ok', 200);
      });
      final probe = HostedSupabaseHealthProbe(
        config: const SupabaseSyncConfig(
          url: 'https://qa-project.supabase.co',
          publishableKey: 'test-public-key',
        ),
        client: client,
      );

      final result = await probe.check();

      expect(
        requestedUri.toString(),
        'https://qa-project.supabase.co/auth/v1/health',
      );
      expect(keyHeader, 'test-public-key');
      expect(result.reachable, isTrue);
      expect(result.message, contains('no valida pairing'));
      client.close();
    },
  );

  test(
    'health probe rejects non-HTTPS config without making a request',
    () async {
      var requestCount = 0;
      final client = MockClient((_) async {
        requestCount++;
        return http.Response('unexpected', 200);
      });
      final probe = HostedSupabaseHealthProbe(
        config: const SupabaseSyncConfig(
          url: 'http://127.0.0.1:55501',
          publishableKey: 'local-key',
        ),
        client: client,
      );

      final result = await probe.check();

      expect(result.reachable, isFalse);
      expect(requestCount, 0);
      client.close();
    },
  );

  test(
    'health probe reports rejection without exposing response content',
    () async {
      final client = MockClient(
        (_) async => http.Response('sensitive body', 401),
      );
      final probe = HostedSupabaseHealthProbe(
        config: const SupabaseSyncConfig(
          url: 'https://qa-project.supabase.co',
          publishableKey: 'test-public-key',
        ),
        client: client,
      );

      final result = await probe.check();

      expect(result.reachable, isFalse);
      expect(result.statusCode, 401);
      expect(result.message, isNot(contains('sensitive body')));
      client.close();
    },
  );
}
