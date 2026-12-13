import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:suelosar/pairing/device_pairing_models.dart';
import 'package:suelosar/pairing/supabase_device_pairing_backend.dart';
import 'package:suelosar/sync/sync_identity_continuity_guard.dart';

void main() {
  test('PostgREST diagnostic preserves the original server fields', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final client = _client({
      'code': 'P0001',
      'message': 'device identity already registered',
      'details': 'The device UUID belongs to a different auth user.',
      'hint': 'Use the original anonymous session.',
    });
    final backend = SupabaseDevicePairingBackend(client);

    await expectLater(
      backend.registerCurrentDevice(_registration),
      throwsA(
        isA<DevicePairingException>()
            .having(
              (error) => error.message,
              'friendly message',
              'La identidad de este dispositivo no coincide con la registrada. '
                  'Se conservaron los datos locales; no reinstales ni borres la app.',
            )
            .having((error) => error.diagnostic?['code'], 'code', 'P0001')
            .having(
              (error) => error.diagnostic?['message'],
              'message',
              'device identity already registered',
            )
            .having(
              (error) => error.diagnostic?['details'],
              'details',
              'The device UUID belongs to a different auth user.',
            )
            .having(
              (error) => error.diagnostic?['hint'],
              'hint',
              'Use the original anonymous session.',
            ),
      ),
    );

    final preferences = await SharedPreferences.getInstance();
    final stored = jsonDecode(
      preferences.getString(
            SupabaseDevicePairingBackend.diagnosticStorageKey,
          ) ??
          '{}',
    ) as Map<String, dynamic>;
    expect(stored['rpc'], 'register_sync_device');
    expect(stored['code'], 'P0001');
    expect(stored['message'], 'device identity already registered');
    expect(
      stored['details'],
      'The device UUID belongs to a different auth user.',
    );
    expect(stored['hint'], 'Use the original anonymous session.');
    expect(
      stored['device_uuid_fingerprint'],
      SyncIdentityContinuityGuard.deviceUuidFingerprint(
        _registration.deviceUuid,
      ),
    );
    expect(jsonEncode(stored), isNot(contains(_registration.deviceUuid)));
  });

  test('identity conflicts explain the safe next step to the user', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final client = _client({
      'code': 'P0001',
      'message': 'device identity already registered',
      'details': 'The device UUID belongs to a different auth user.',
    });
    final backend = SupabaseDevicePairingBackend(client);

    await expectLater(
      backend.registerCurrentDevice(_registration),
      throwsA(
        isA<DevicePairingException>().having(
          (error) => error.message,
          'actionable identity-conflict message',
          'La identidad de este dispositivo no coincide con la registrada. '
              'Se conservaron los datos locales; no reinstales ni borres la app.',
        ),
      ),
    );
  });

  test('diagnostic redacts bearer tokens and secret keys', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final client = _client({
      'code': 'P0001',
      'message': 'registration rejected',
      'details': 'Bearer eyJhbGciOiJIUzI1NiJ9.payload.signature',
      'hint': 'refresh_token=secret-value; key=sb_secret_test-value',
    });
    final backend = SupabaseDevicePairingBackend(client);

    await expectLater(
      backend.registerCurrentDevice(_registration),
      throwsA(isA<DevicePairingException>()),
    );

    final preferences = await SharedPreferences.getInstance();
    final serialized = preferences.getString(
      SupabaseDevicePairingBackend.diagnosticStorageKey,
    )!;
    expect(serialized, contains('[REDACTED_JWT]'));
    expect(serialized, contains('[REDACTED_SUPABASE_KEY]'));
    expect(serialized, contains('refresh_token=[REDACTED]'));
    expect(serialized, isNot(contains('secret-value')));
  });

  test('structured RPC error response keeps server diagnostics', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final client = _client({
      'code': 'P0001',
      'error': 'registration rejected',
      'message': 'device belongs to another identity',
      'details': 'A different auth user owns this UUID.',
      'hint': 'Restore the original session.',
    }, statusCode: 200);
    final backend = SupabaseDevicePairingBackend(client);

    await expectLater(
      backend.registerCurrentDevice(_registration),
      throwsA(
        isA<DevicePairingException>()
            .having((error) => error.diagnostic?['code'], 'code', 'P0001')
            .having(
              (error) => error.diagnostic?['message'],
              'message',
              'device belongs to another identity',
            )
            .having(
              (error) => error.diagnostic?['details'],
              'details',
              'A different auth user owns this UUID.',
            )
            .having(
              (error) => error.diagnostic?['hint'],
              'hint',
              'Restore the original session.',
            ),
      ),
    );
  });

  test('unexpected RPC transport errors retain a safe diagnostic', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final client = SupabaseClient(
      'https://sync-diagnostics.test',
      'sb_publishable_test-key',
      httpClient: MockClient(
        (_) async => throw StateError('socket unavailable'),
      ),
    );
    final backend = SupabaseDevicePairingBackend(client);

    await expectLater(
      backend.registerCurrentDevice(_registration),
      throwsA(
        isA<DevicePairingException>().having(
          (error) => error.diagnostic?['code'],
          'diagnostic code',
          'CLIENT_ERROR',
        ),
      ),
    );

    final preferences = await SharedPreferences.getInstance();
    final stored = jsonDecode(
      preferences.getString(
            SupabaseDevicePairingBackend.diagnosticStorageKey,
          ) ??
          '{}',
    ) as Map<String, dynamic>;
    expect(stored['message'], contains('socket unavailable'));
    expect(stored['rpc'], 'register_sync_device');
  });

  test('HTTP authentication and permission failures are not retried', () async {
    for (final statusCode in [401, 403]) {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      var requests = 0;
      final client = SupabaseClient(
        'https://sync-diagnostics.test',
        'sb_publishable_test-key',
        httpClient: MockClient((request) async {
          requests++;
          return http.Response(
            '{"message":"request rejected"}',
            statusCode,
            headers: const {'content-type': 'application/json'},
            request: request,
          );
        }),
      );

      await expectLater(
        SupabaseDevicePairingBackend(client)
            .registerCurrentDevice(_registration),
        throwsA(isA<DevicePairingException>()),
      );
      expect(requests, 1);
    }
  });

  test('malformed success response cannot be treated as registered', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final backend = SupabaseDevicePairingBackend(
      _client({
        'group': <String, Object?>{},
        'devices': <Object?>[],
      }, statusCode: 200),
    );

    await expectLater(
      backend.registerCurrentDevice(_registration),
      throwsA(
        isA<DevicePairingException>().having(
          (error) => error.diagnostic?['code'],
          'diagnostic code',
          'INVALID_RPC_RESPONSE',
        ),
      ),
    );
  });
}

SupabaseClient _client(
  Map<String, Object?> responseBody, {
  int statusCode = 400,
}) => SupabaseClient(
  'https://sync-diagnostics.test',
  'sb_publishable_test-key',
  httpClient: MockClient((request) async {
    expect(request.url.path, '/rest/v1/rpc/register_sync_device');
    return http.Response(
      jsonEncode(responseBody),
      statusCode,
      headers: const {'content-type': 'application/json'},
      request: request,
    );
  }),
);

const _registration = PairingDeviceRegistration(
  deviceUuid: '11111111-1111-4111-8111-111111111111',
  deviceName: 'E2E emulator',
  platform: 'Android',
);
