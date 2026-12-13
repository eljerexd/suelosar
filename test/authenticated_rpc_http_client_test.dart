import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:suelosar/sync/authenticated_rpc_http_client.dart';

void main() {
  const publishableKey = 'sb_publishable_test_only';
  final now = DateTime.utc(2026, 11, 30);

  test(
    'blocks project key fallback before the RPC reaches the transport',
    () async {
      var sends = 0;
      final client = AuthenticatedRpcHttpClient(
        publishableKey,
        clock: () => now,
        inner: MockClient((_) async {
          sends++;
          return http.Response('{}', 200);
        }),
      );

      await expectLater(
        client.send(_rpcRequest('Bearer $publishableKey')),
        throwsA(isA<http.ClientException>()),
      );
      expect(sends, 0);
    },
  );

  test('blocks anon-role and expired JWTs before sending an RPC', () async {
    var sends = 0;
    final client = AuthenticatedRpcHttpClient(
      publishableKey,
      clock: () => now,
      inner: MockClient((_) async {
        sends++;
        return http.Response('{}', 200);
      }),
    );

    await expectLater(
      client.send(
        _rpcRequest(
          'Bearer ${_jwt('anon', now.add(const Duration(hours: 1)))}',
        ),
      ),
      throwsA(isA<http.ClientException>()),
    );
    await expectLater(
      client.send(
        _rpcRequest(
          'Bearer ${_jwt('authenticated', now.subtract(const Duration(seconds: 1)))}',
        ),
      ),
      throwsA(isA<http.ClientException>()),
    );
    expect(sends, 0);
  });

  test('forwards a current authenticated JWT to PostgREST', () async {
    var sends = 0;
    final client = AuthenticatedRpcHttpClient(
      publishableKey,
      clock: () => now,
      inner: MockClient((request) async {
        sends++;
        expect(request.headers['Authorization'], startsWith('Bearer '));
        return http.Response('{}', 200);
      }),
    );

    final response = await client.send(
      _rpcRequest(
        'Bearer ${_jwt('authenticated', now.add(const Duration(hours: 1)))}',
      ),
    );
    await response.stream.bytesToString();
    expect(sends, 1);
  });

  test(
    'does not block Supabase Auth endpoints that use the project key',
    () async {
      var sends = 0;
      final client = AuthenticatedRpcHttpClient(
        publishableKey,
        inner: MockClient((_) async {
          sends++;
          return http.Response('{}', 200);
        }),
      );

      final response = await client.send(
        http.Request(
          'POST',
          Uri.parse('https://project.supabase.co/auth/v1/signup'),
        )..headers['Authorization'] = 'Bearer $publishableKey',
      );
      await response.stream.bytesToString();
      expect(sends, 1);
    },
  );
}

http.Request _rpcRequest(String authorization) => http.Request(
  'POST',
  Uri.parse('https://project.supabase.co/rest/v1/rpc/register_sync_device'),
)..headers['Authorization'] = authorization;

String _jwt(String role, DateTime expiresAt) {
  final payload = base64Url
      .encode(
        utf8.encode(
          jsonEncode({
            'sub': 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
            'role': role,
            'exp': expiresAt.millisecondsSinceEpoch ~/ 1000,
          }),
        ),
      )
      .replaceAll('=', '');
  return 'header.$payload.signature';
}
