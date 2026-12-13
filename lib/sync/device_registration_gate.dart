import '../pairing/device_pairing_models.dart';
import 'uuid_v4.dart';

/// Shares one validated device registration between application startup and
/// the pairing UI. Failed calls are not cached, so callers must explicitly
/// retry after a failure.
class DeviceRegistrationGate {
  Future<PairingBootstrapResult>? _inFlight;
  String? _inFlightKey;
  String? _registeredKey;
  PairingBootstrapResult? _registeredResult;

  final SyncAuthorizationGate authorization = SyncAuthorizationGate();

  Future<PairingBootstrapResult> registerAndAuthorize({
    required String authUserId,
    required String? Function() currentAuthUserId,
    required bool Function() hasCurrentSession,
    required PairingDeviceRegistration registration,
    required String Function() currentDeviceUuid,
    required Future<PairingBootstrapResult> Function() register,
  }) async {
    final expectedUserId = authUserId.trim();
    if (expectedUserId.isEmpty ||
        !hasCurrentSession() ||
        currentAuthUserId() != expectedUserId ||
        currentDeviceUuid() != registration.deviceUuid) {
      authorization.revoke();
      throw const DevicePairingException(
        'La sesión o identidad del dispositivo cambió antes del registro.',
      );
    }

    final result = await ensureRegistered(
      authUserId: expectedUserId,
      registration: registration,
      register: register,
    );
    if (!hasCurrentSession() ||
        currentAuthUserId() != expectedUserId ||
        currentDeviceUuid() != registration.deviceUuid) {
      authorization.revoke();
      throw const DevicePairingException(
        'La sesión o identidad del dispositivo cambió durante el registro.',
      );
    }
    authorization.authorize(
      authUserId: expectedUserId,
      deviceUuid: registration.deviceUuid,
    );
    return result;
  }

  Future<PairingBootstrapResult> ensureRegistered({
    required String authUserId,
    required PairingDeviceRegistration registration,
    required Future<PairingBootstrapResult> Function() register,
  }) async {
    final key = '${authUserId.trim()}|${registration.deviceUuid}';
    final registeredResult = _registeredResult;
    if (_registeredKey == key && registeredResult != null) {
      return registeredResult;
    }

    final inFlight = _inFlight;
    if (inFlight != null) {
      if (_inFlightKey != key) {
        throw const DevicePairingException(
          'La identidad cambió mientras se registraba el dispositivo.',
        );
      }
      return inFlight;
    }

    final operation = Future<PairingBootstrapResult>.sync(register)
        .then((result) {
          _validate(result, registration.deviceUuid);
          _registeredKey = key;
          _registeredResult = result;
          return result;
        });
    _inFlight = operation;
    _inFlightKey = key;
    try {
      return await operation;
    } finally {
      if (identical(_inFlight, operation)) {
        _inFlight = null;
        _inFlightKey = null;
      }
    }
  }

  void invalidate() {
    if (_inFlight != null) return;
    _registeredKey = null;
    _registeredResult = null;
    authorization.revoke();
  }

  static void _validate(PairingBootstrapResult result, String deviceUuid) {
    if (!UuidV4.isValid(result.group.groupUuid) ||
        !UuidV4.isValid(result.group.ownerDeviceUuid)) {
      throw const DevicePairingException(
        'El servicio devolvió un grupo de sincronización inválido.',
      );
    }
    final currentDevices = result.devices
        .where((device) => device.deviceUuid == deviceUuid)
        .toList(growable: false);
    final deviceUuids = result.devices.map((device) => device.deviceUuid);
    if (currentDevices.length != 1 ||
        !currentDevices.single.isCurrentDevice ||
        deviceUuids.toSet().length != result.devices.length) {
      throw const DevicePairingException(
        'El registro no confirmó de forma única el dispositivo actual.',
      );
    }
  }
}

/// A short-lived authorization snapshot. The sync path must compare it with
/// the current Supabase user and local device UUID before touching the queue.
class SyncAuthorizationGate {
  String? _authUserId;
  String? _deviceUuid;

  bool get isAuthorized => _authUserId != null && _deviceUuid != null;

  void authorize({required String authUserId, required String deviceUuid}) {
    final userId = authUserId.trim();
    if (userId.isEmpty || !UuidV4.isValid(deviceUuid)) {
      revoke();
      return;
    }
    _authUserId = userId;
    _deviceUuid = deviceUuid;
  }

  bool allows({required String? authUserId, required String deviceUuid}) =>
      isAuthorized &&
      authUserId != null &&
      authUserId == _authUserId &&
      deviceUuid == _deviceUuid;

  void revoke() {
    _authUserId = null;
    _deviceUuid = null;
  }
}
