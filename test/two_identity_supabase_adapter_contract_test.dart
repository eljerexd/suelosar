import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:suelosar/pairing/device_pairing_models.dart';
import 'package:suelosar/pairing/supabase_device_pairing_backend.dart';
import 'package:suelosar/services/device_pairing_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'two Supabase clients register and pair through the production adapter',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final server = _PairingHttpFixture();
      final clientA = _client(
        authUserId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
        server: server,
      );
      final clientB = _client(
        authUserId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
        server: server,
      );
      await _authenticate(clientA, clientA.authUserId);
      await _authenticate(clientB, clientB.authUserId);
      expect(clientA.client.auth.currentUser?.id, clientA.authUserId);
      expect(clientB.client.auth.currentUser?.id, clientB.authUserId);

      final serviceA = DevicePairingService(
        backend: SupabaseDevicePairingBackend(clientA.client),
        registrationLoader: () async => _registrationA,
      );
      final serviceB = DevicePairingService(
        backend: SupabaseDevicePairingBackend(clientB.client),
        registrationLoader: () async => _registrationB,
      );

      try {
        await serviceA.start();
        final groupA = serviceA.devices.single;
        expect(groupA.deviceUuid, _registrationA.deviceUuid);
        final invitation = await serviceA.createPairingSession();

        await serviceB.start();
        final unpairedGroupB = serviceB.devices.single;
        expect(unpairedGroupB.deviceUuid, _registrationB.deviceUuid);
        expect(
          server.groupFor(_registrationA.deviceUuid),
          isNot(server.groupFor(_registrationB.deviceUuid)),
        );

        await serviceB.pairWithToken(invitation.token);
        expect(
          serviceB.group?.groupUuid,
          server.groupFor(_registrationA.deviceUuid),
        );
        await serviceA.refreshDevices();

        expect(serviceA.peerCount, 1);
        expect(serviceB.peerCount, 1);
        expect(
          server.devicesInGroup(server.groupFor(_registrationA.deviceUuid)),
          {_registrationA.deviceUuid, _registrationB.deviceUuid},
        );
        expect(server.claimedTokens, 1);
        expect(
          server.requests.map((request) => request.rpc),
          containsAll([
            'register_sync_device',
            'create_pairing_session',
            'claim_pairing_session',
            'list_paired_devices',
          ]),
        );
        expect(
          server.requests
              .where((request) => request.rpc == 'register_sync_device')
              .map((request) => request.authUserId)
              .toSet(),
          {clientA.authUserId, clientB.authUserId},
        );
        expect(
          server.requests
              .where((request) => request.rpc == 'register_sync_device')
              .map((request) => request.params['p_device_uuid'])
              .toSet(),
          {_registrationA.deviceUuid, _registrationB.deviceUuid},
        );

        final clientC = _client(
          authUserId: 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
          server: server,
        );
        await _authenticate(clientC, clientC.authUserId);
        try {
          await expectLater(
            SupabaseDevicePairingBackend(clientC.client).registerCurrentDevice(
              PairingDeviceRegistration(
                deviceUuid: _registrationA.deviceUuid,
                deviceName: 'Identity collision',
                platform: 'test',
              ),
            ),
            throwsA(
              isA<DevicePairingException>()
                  .having(
                    (error) => error.diagnostic?['code'],
                    'Postgres error code',
                    'P0001',
                  )
                  .having(
                    (error) => error.diagnostic?['message'],
                    'original server message',
                    'device identity already registered',
                  ),
            ),
          );
        } finally {
          await clientC.client.dispose();
        }
        expect(
          server.devicesInGroup(server.groupFor(_registrationA.deviceUuid)),
          {_registrationA.deviceUuid, _registrationB.deviceUuid},
        );
      } finally {
        serviceA.dispose();
        serviceB.dispose();
        await clientA.client.dispose();
        await clientB.client.dispose();
      }
    },
  );

  test(
    'pairing adapter maps invalid, expired and replayed token responses',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final server = _PairingHttpFixture();
      final clientA = _client(
        authUserId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
        server: server,
      );
      final clientB = _client(
        authUserId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
        server: server,
      );
      await _authenticate(clientA, clientA.authUserId);
      await _authenticate(clientB, clientB.authUserId);
      final serviceA = DevicePairingService(
        backend: SupabaseDevicePairingBackend(clientA.client),
        registrationLoader: () async => _registrationA,
      );
      final serviceB = DevicePairingService(
        backend: SupabaseDevicePairingBackend(clientB.client),
        registrationLoader: () async => _registrationB,
      );

      try {
        await serviceA.start();
        await serviceB.start();
        await expectLater(
          serviceB.pairWithToken('not-a-valid-token'),
          throwsA(
            isA<DevicePairingException>().having(
              (error) => error.message,
              'invalid token message',
              'El código o QR no es válido.',
            ),
          ),
        );

        final expired = await serviceA.createPairingSession();
        server.expireToken(expired.token);
        await expectLater(
          serviceB.pairWithToken(expired.token),
          throwsA(
            isA<DevicePairingException>().having(
              (error) => error.message,
              'expired token message',
              'El código ya venció.',
            ),
          ),
        );

        final usable = await serviceA.createPairingSession();
        await serviceB.pairWithToken(usable.token);
        expect(
          serviceB.group?.groupUuid,
          server.groupFor(_registrationA.deviceUuid),
        );
        await expectLater(
          serviceB.pairWithToken(usable.token),
          throwsA(
            isA<DevicePairingException>().having(
              (error) => error.message,
              'replayed token message',
              'El código o QR no es válido.',
            ),
          ),
        );
        expect(server.claimedTokens, 1);
      } finally {
        serviceA.dispose();
        serviceB.dispose();
        await clientA.client.dispose();
        await clientB.client.dispose();
      }
    },
  );
}

const _registrationA = PairingDeviceRegistration(
  deviceUuid: '11111111-1111-4111-8111-111111111111',
  deviceName: 'Synthetic A',
  platform: 'test',
);
const _registrationB = PairingDeviceRegistration(
  deviceUuid: '22222222-2222-4222-8222-222222222222',
  deviceName: 'Synthetic B',
  platform: 'test',
);

_TestSupabaseClient _client({
  required String authUserId,
  required _PairingHttpFixture server,
}) {
  final accessToken = _jwt(authUserId);
  final client = SupabaseClient(
    'https://two-identity.mock.invalid',
    'sb_publishable_simulation-key',
    authOptions: const AuthClientOptions(autoRefreshToken: false),
    httpClient: MockClient((request) async {
      if (request.url.path == '/auth/v1/user') {
        return http.Response(
          jsonEncode(<String, Object?>{
            'id': authUserId,
            'aud': 'authenticated',
            'role': 'authenticated',
            'email': '$authUserId@example.invalid',
            'created_at': '2026-11-26T00:00:00.000Z',
            'app_metadata': <String, Object?>{'provider': 'synthetic'},
            'user_metadata': <String, Object?>{},
          }),
          200,
          headers: const {'content-type': 'application/json'},
          request: request,
        );
      }
      if (request.url.path.startsWith('/rest/v1/rpc/')) {
        return server.handle(
          request,
          authUserId: authUserId,
          accessToken: accessToken,
        );
      }
      return http.Response('unexpected mock request', 404, request: request);
    }),
  );
  return _TestSupabaseClient(
    authUserId: authUserId,
    accessToken: accessToken,
    client: client,
  );
}

Future<void> _authenticate(_TestSupabaseClient value, String authUserId) async {
  await value.client.auth.setSession(
    'synthetic-refresh-$authUserId',
    accessToken: value.accessToken,
  );
}

String _jwt(String userId) {
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  final header = base64Url
      .encode(utf8.encode('{"alg":"none","typ":"JWT"}'))
      .replaceAll('=', '');
  final payload = base64Url
      .encode(
        utf8.encode(
          jsonEncode(<String, Object?>{
            'sub': userId,
            'role': 'authenticated',
            'iat': now,
            'exp': now + 3600,
          }),
        ),
      )
      .replaceAll('=', '');
  return '$header.$payload.c2lnbmF0dXJl';
}

class _TestSupabaseClient {
  const _TestSupabaseClient({
    required this.authUserId,
    required this.accessToken,
    required this.client,
  });

  final String authUserId;
  final String accessToken;
  final SupabaseClient client;
}

class _PairingHttpFixture {
  final Map<String, _Device> _devices = <String, _Device>{};
  final Map<String, String> _tokens = <String, String>{};
  final Set<String> _expiredTokens = <String>{};
  final List<_RpcRequest> requests = <_RpcRequest>[];
  int _groupNumber = 0;
  int _tokenNumber = 0;
  int claimedTokens = 0;

  http.Response handle(
    http.Request request, {
    required String authUserId,
    required String accessToken,
  }) {
    if (request.headers['authorization'] != 'Bearer $accessToken') {
      return http.Response(
        'unauthorized fixture request',
        401,
        request: request,
      );
    }
    final rpc = request.url.pathSegments.last;
    final params = Map<String, Object?>.from(jsonDecode(request.body) as Map);
    requests.add(_RpcRequest(rpc, authUserId, params));
    final Object response;
    try {
      response = switch (rpc) {
        'register_sync_device' => _register(
          authUserId,
          params['p_device_uuid'].toString(),
          params['p_device_name'].toString(),
          params['p_platform'].toString(),
        ),
        'create_pairing_session' => _createSession(
          authUserId,
          params['p_device_uuid'].toString(),
        ),
        'claim_pairing_session' => _claim(
          authUserId,
          params['p_device_uuid'].toString(),
          params['p_device_name'].toString(),
          params['p_platform'].toString(),
          params['p_token']?.toString(),
        ),
        'list_paired_devices' => _list(params['p_device_uuid'].toString()),
        _ => throw StateError('Unexpected pairing RPC: $rpc'),
      };
    } on _FixturePostgrestError catch (error) {
      return http.Response(
        jsonEncode(<String, Object?>{
          'code': error.code,
          'message': error.message,
          'details': error.details,
          'hint': error.hint,
        }),
        400,
        headers: const {'content-type': 'application/json'},
        request: request,
      );
    }
    return http.Response(
      jsonEncode(response),
      200,
      headers: const {'content-type': 'application/json'},
      request: request,
    );
  }

  Map<String, Object?> _register(
    String authUserId,
    String uuid,
    String name,
    String platform,
  ) {
    final existing = _devices[uuid];
    if (existing != null && existing.authUserId != authUserId) {
      throw const _FixturePostgrestError(
        code: 'P0001',
        message: 'device identity already registered',
        details: 'The device UUID belongs to another authenticated identity.',
        hint: 'Restore the original anonymous session for this device.',
      );
    }
    if (existing == null) {
      final group = _newGroup(uuid);
      _devices[uuid] = _Device(
        authUserId: authUserId,
        uuid: uuid,
        name: name,
        platform: platform,
        groupUuid: group,
      );
    }
    return _bootstrap(_devices[uuid]!.groupUuid, uuid);
  }

  Map<String, Object?> _createSession(String authUserId, String uuid) {
    final device = _requireOwner(authUserId, uuid);
    final token = 'fixture-token-${++_tokenNumber}';
    _tokens[token] = device.groupUuid;
    return <String, Object?>{
      'token': token,
      'pairing_code': '${100000 + _tokenNumber}',
      'expires_at': DateTime.utc(2030).toIso8601String(),
    };
  }

  Map<String, Object?> _claim(
    String authUserId,
    String uuid,
    String name,
    String platform,
    String? token,
  ) {
    final group = _tokens.remove(token);
    if (group == null) return <String, Object?>{'error': 'invalid_pairing'};
    if (_expiredTokens.remove(token)) {
      return <String, Object?>{'error': 'pairing_expired'};
    }
    final device = _devices[uuid];
    if (device == null || device.authUserId != authUserId) {
      throw StateError('fixture rejected an unregistered identity');
    }
    device
      ..name = name
      ..platform = platform
      ..groupUuid = group;
    claimedTokens++;
    return _bootstrap(group, uuid);
  }

  Map<String, Object?> _bootstrap(String group, String currentUuid) =>
      <String, Object?>{
        'group': <String, Object?>{
          'group_uuid': group,
          'owner_device_uuid': _devices.values
              .firstWhere((device) => device.groupUuid == group)
              .uuid,
          'created_at': '2026-11-26T00:00:00.000Z',
        },
        'devices': _devices.values
            .where((device) => device.groupUuid == group)
            .map((device) => _deviceJson(device))
            .toList(growable: false),
      };

  List<Map<String, Object?>> _list(String currentUuid) {
    final current = _devices[currentUuid];
    if (current == null) throw StateError('fixture device is not registered');
    return _devices.values
        .where((device) => device.groupUuid == current.groupUuid)
        .map(_deviceJson)
        .toList(growable: false);
  }

  Map<String, Object?> _deviceJson(_Device device) => <String, Object?>{
    'device_uuid': device.uuid,
    'device_name': device.name,
    'platform': device.platform,
    'paired_at': '2026-11-26T00:00:00.000Z',
    'last_sync_at': null,
  };

  _Device _requireOwner(String authUserId, String uuid) {
    final device = _devices[uuid];
    if (device == null || device.authUserId != authUserId) {
      throw StateError('fixture identity does not own device');
    }
    return device;
  }

  String _newGroup(String ownerUuid) =>
      '00000000-0000-4000-8000-${(++_groupNumber).toString().padLeft(12, '0')}';

  String groupFor(String deviceUuid) => _devices[deviceUuid]!.groupUuid;

  void expireToken(String token) => _expiredTokens.add(token);

  Set<String> devicesInGroup(String groupUuid) => _devices.values
      .where((device) => device.groupUuid == groupUuid)
      .map((device) => device.uuid)
      .toSet();
}

class _Device {
  _Device({
    required this.authUserId,
    required this.uuid,
    required this.name,
    required this.platform,
    required this.groupUuid,
  });

  final String authUserId;
  final String uuid;
  String name;
  String platform;
  String groupUuid;
}

class _RpcRequest {
  const _RpcRequest(this.rpc, this.authUserId, this.params);

  final String rpc;
  final String authUserId;
  final Map<String, Object?> params;
}

class _FixturePostgrestError implements Exception {
  const _FixturePostgrestError({
    required this.code,
    required this.message,
    required this.details,
    required this.hint,
  });

  final String code;
  final String message;
  final String details;
  final String hint;
}
