import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:suelosar/pairing/device_pairing_models.dart';
import 'package:suelosar/sync/device_registration_gate.dart';

void main() {
  test('concurrent callers share one validated registration RPC', () async {
    final gate = DeviceRegistrationGate();
    final response = Completer<PairingBootstrapResult>();
    var calls = 0;

    Future<PairingBootstrapResult> register() {
      calls++;
      return response.future;
    }

    final first = gate.registerAndAuthorize(
      authUserId: _authUserId,
      currentAuthUserId: () => _authUserId,
      hasCurrentSession: () => true,
      registration: _registration,
      currentDeviceUuid: () => _registration.deviceUuid,
      register: register,
    );
    final second = gate.registerAndAuthorize(
      authUserId: _authUserId,
      currentAuthUserId: () => _authUserId,
      hasCurrentSession: () => true,
      registration: _registration,
      currentDeviceUuid: () => _registration.deviceUuid,
      register: register,
    );

    expect(calls, 1);
    response.complete(_validResponse);
    await Future.wait([first, second]);
    expect(calls, 1);
    expect(
      gate.authorization.allows(
        authUserId: _authUserId,
        deviceUuid: _registration.deviceUuid,
      ),
      isTrue,
    );
  });

  test(
    'failed registration is retried only by a later explicit call',
    () async {
      final gate = DeviceRegistrationGate();
      var calls = 0;
      Future<PairingBootstrapResult> register() async {
        calls++;
        if (calls == 1) {
          throw const DevicePairingException(
            'P0001: device identity already registered',
          );
        }
        return _validResponse;
      }

      await expectLater(
        gate.registerAndAuthorize(
          authUserId: _authUserId,
          currentAuthUserId: () => _authUserId,
          hasCurrentSession: () => true,
          registration: _registration,
          currentDeviceUuid: () => _registration.deviceUuid,
          register: register,
        ),
        throwsA(isA<DevicePairingException>()),
      );
      expect(gate.authorization.isAuthorized, isFalse);
      expect(calls, 1);

      await gate.registerAndAuthorize(
        authUserId: _authUserId,
        currentAuthUserId: () => _authUserId,
        hasCurrentSession: () => true,
        registration: _registration,
        currentDeviceUuid: () => _registration.deviceUuid,
        register: register,
      );
      expect(calls, 2);
      expect(gate.authorization.isAuthorized, isTrue);
    },
  );

  test('malformed response does not authorize synchronization', () async {
    final gate = DeviceRegistrationGate();
    final malformed = PairingBootstrapResult(
      group: SyncGroup(
        groupUuid: 'not-a-uuid',
        ownerDeviceUuid: _registration.deviceUuid,
        createdAt: DateTime.utc(2026),
      ),
      devices: [_currentDevice],
    );

    await expectLater(
      gate.registerAndAuthorize(
        authUserId: _authUserId,
        currentAuthUserId: () => _authUserId,
        hasCurrentSession: () => true,
        registration: _registration,
        currentDeviceUuid: () => _registration.deviceUuid,
        register: () async => malformed,
      ),
      throwsA(isA<DevicePairingException>()),
    );
    expect(gate.authorization.isAuthorized, isFalse);
  });

  test('session loss during RPC prevents authorization', () async {
    final gate = DeviceRegistrationGate();
    final response = Completer<PairingBootstrapResult>();
    var currentUserId = _authUserId;
    final registration = gate.registerAndAuthorize(
      authUserId: _authUserId,
      currentAuthUserId: () => currentUserId,
      hasCurrentSession: () => currentUserId.isNotEmpty,
      registration: _registration,
      currentDeviceUuid: () => _registration.deviceUuid,
      register: () => response.future,
    );

    currentUserId = '';
    response.complete(_validResponse);
    await expectLater(registration, throwsA(isA<DevicePairingException>()));
    expect(gate.authorization.isAuthorized, isFalse);
  });

  test('changed identity before RPC never calls registration', () async {
    final gate = DeviceRegistrationGate();
    var calls = 0;

    await expectLater(
      gate.registerAndAuthorize(
        authUserId: _authUserId,
        currentAuthUserId: () => 'different-auth-user',
        hasCurrentSession: () => true,
        registration: _registration,
        currentDeviceUuid: () => _registration.deviceUuid,
        register: () async {
          calls++;
          return _validResponse;
        },
      ),
      throwsA(isA<DevicePairingException>()),
    );
    expect(calls, 0);
    expect(gate.authorization.isAuthorized, isFalse);
  });

  test(
    'cached authorization is bound to the exact auth user and device',
    () async {
      final gate = DeviceRegistrationGate();
      await gate.registerAndAuthorize(
        authUserId: _authUserId,
        currentAuthUserId: () => _authUserId,
        hasCurrentSession: () => true,
        registration: _registration,
        currentDeviceUuid: () => _registration.deviceUuid,
        register: () async => _validResponse,
      );

      expect(
        gate.authorization.allows(
          authUserId: 'different-auth-user',
          deviceUuid: _registration.deviceUuid,
        ),
        isFalse,
      );
      expect(
        gate.authorization.allows(
          authUserId: _authUserId,
          deviceUuid: '22222222-2222-4222-8222-222222222222',
        ),
        isFalse,
      );
      gate.authorization.revoke();
      expect(gate.authorization.isAuthorized, isFalse);
    },
  );
}

const _authUserId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const _registration = PairingDeviceRegistration(
  deviceUuid: '11111111-1111-4111-8111-111111111111',
  deviceName: 'QA Android',
  platform: 'Android',
);
final _currentDevice = PairedDevice(
  deviceUuid: _registration.deviceUuid,
  deviceName: _registration.deviceName,
  platform: _registration.platform,
  pairedAt: DateTime.utc(2026),
  isCurrentDevice: true,
);
final _validResponse = PairingBootstrapResult(
  group: SyncGroup(
    groupUuid: '99999999-9999-4999-8999-999999999999',
    ownerDeviceUuid: _registration.deviceUuid,
    createdAt: DateTime.utc(2026),
  ),
  devices: [_currentDevice],
);
