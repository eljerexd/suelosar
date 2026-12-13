import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'device_pairing_backend.dart';
import 'device_pairing_models.dart';
import '../sync/sync_logger.dart';
import '../sync/sync_diagnostic_recorder.dart';
import '../sync/sync_identity_continuity_guard.dart';

class SupabaseDevicePairingBackend implements DevicePairingBackend {
  const SupabaseDevicePairingBackend(this._client, {this.correlationId});

  static const String diagnosticStorageKey = 'sync.pairing.last_rpc_diagnostic';

  final SupabaseClient _client;
  final String? correlationId;

  @override
  bool get isConfigured => _client.auth.currentUser != null;

  @override
  Future<PairingBootstrapResult> registerCurrentDevice(
    PairingDeviceRegistration registration,
  ) async {
    final response = await _rpc('register_sync_device', {
      'p_device_uuid': registration.deviceUuid,
      'p_device_name': registration.deviceName,
      'p_platform': registration.platform,
    });
    await SyncDiagnosticRecorder.record(
      origin: 'SupabaseDevicePairingBackend',
      stage: 'register_sync_device_rpc',
      outcome: 'response_received',
    );
    final result = await _bootstrapFrom(
      response,
      registration.deviceUuid,
      rpc: 'register_sync_device',
    );
    await SyncDiagnosticRecorder.record(
      origin: 'SupabaseDevicePairingBackend',
      stage: 'validate_register_sync_device_response',
      outcome: 'succeeded',
    );
    return result;
  }

  @override
  Future<PairingSession> createPairingSession(
    PairingDeviceRegistration registration,
  ) async {
    final response = await _rpc('create_pairing_session', {
      'p_device_uuid': registration.deviceUuid,
    });
    final token = response['token']?.toString() ?? '';
    final code = response['pairing_code']?.toString() ?? '';
    final expiresAt = _date(response['expires_at']);
    if (token.isEmpty || code.length != 6 || expiresAt == null) {
      throw const DevicePairingException(
        'El servicio devolvió una sesión de vinculación inválida.',
      );
    }
    return PairingSession(
      token: token,
      pairingCode: code,
      expiresAt: expiresAt,
    );
  }

  @override
  Future<PairingClaimResult> claimPairingToken({
    required PairingDeviceRegistration registration,
    String? token,
    String? pairingCode,
  }) async {
    final response = await _rpc('claim_pairing_session', {
      'p_device_uuid': registration.deviceUuid,
      'p_device_name': registration.deviceName,
      'p_platform': registration.platform,
      'p_token': token,
      'p_pairing_code': pairingCode,
    });
    final bootstrap = await _bootstrapFrom(
      response,
      registration.deviceUuid,
      rpc: 'claim_pairing_session',
    );
    return PairingClaimResult(
      group: bootstrap.group,
      devices: bootstrap.devices,
    );
  }

  @override
  Future<List<PairedDevice>> listDevices(String currentDeviceUuid) async {
    final response = await _client.rpc(
      'list_paired_devices',
      params: {'p_device_uuid': currentDeviceUuid},
    );
    final rows = response is List ? response : const [];
    return rows
        .whereType<Map>()
        .map(
          (row) =>
              _deviceFrom(Map<String, Object?>.from(row), currentDeviceUuid),
        )
        .toList(growable: false);
  }

  @override
  Future<PairedDevice> renameDevice({
    required String deviceUuid,
    required String deviceName,
    required String currentDeviceUuid,
  }) async {
    final response = await _rpc('rename_paired_device', {
      'p_current_device_uuid': currentDeviceUuid,
      'p_target_device_uuid': deviceUuid,
      'p_device_name': deviceName,
    });
    return _deviceFrom(response, currentDeviceUuid);
  }

  @override
  Future<void> removeDevice({
    required String deviceUuid,
    required String currentDeviceUuid,
  }) async {
    await _client.rpc(
      'remove_paired_device',
      params: {
        'p_current_device_uuid': currentDeviceUuid,
        'p_target_device_uuid': deviceUuid,
      },
    );
  }

  Future<Map<String, Object?>> _rpc(
    String function,
    Map<String, Object?> params,
  ) async {
    try {
      final response = await _client.rpc(function, params: params);
      if (response is Map) return Map<String, Object?>.from(response);
      throw const DevicePairingException(
        'El servicio devolvió una respuesta inválida.',
      );
    } on PostgrestException catch (error) {
      final diagnostic = _diagnostic(
        rpc: function,
        code: error.code,
        message: error.message,
        details: error.details,
        hint: error.hint,
        deviceUuid: _deviceUuidFromParams(params),
      );
      await _recordDiagnostic(diagnostic);
      throw DevicePairingException(
        _friendlyMessage(error.message),
        diagnostic: diagnostic,
      );
    } catch (error) {
      final diagnostic = _diagnostic(
        rpc: function,
        code: 'CLIENT_ERROR',
        message: '${error.runtimeType}: $error',
        deviceUuid: _deviceUuidFromParams(params),
      );
      await _recordDiagnostic(diagnostic);
      throw DevicePairingException(
        'No se pudo completar la vinculación.',
        diagnostic: diagnostic,
      );
    }
  }

  Future<PairingBootstrapResult> _bootstrapFrom(
    Map<String, Object?> response,
    String currentDeviceUuid, {
    required String rpc,
  }) async {
    final pairingError = response['error']?.toString();
    if (pairingError != null && pairingError.isNotEmpty) {
      final diagnostic = _diagnostic(
        rpc: rpc,
        code: response['code']?.toString() ?? 'RPC_RESPONSE_ERROR',
        message: response['message'] ?? pairingError,
        details: response['details'],
        hint: response['hint'],
        deviceUuid: currentDeviceUuid,
      );
      await _recordDiagnostic(diagnostic);
      throw DevicePairingException(
        _friendlyMessage(pairingError),
        diagnostic: diagnostic,
      );
    }
    final groupMap = response['group'];
    final devicesValue = response['devices'];
    if (groupMap is! Map || devicesValue is! List) {
      final diagnostic = _diagnostic(
        rpc: rpc,
        code: 'INVALID_RPC_RESPONSE',
        message:
            'Expected group object and devices list; received '
            'group=${groupMap.runtimeType}, devices=${devicesValue.runtimeType}.',
        deviceUuid: currentDeviceUuid,
      );
      await _recordDiagnostic(diagnostic);
      throw DevicePairingException(
        'No se pudo obtener el grupo de sincronización.',
        diagnostic: diagnostic,
      );
    }
    final group = Map<String, Object?>.from(groupMap);
    final createdAt = _date(group['created_at']);
    final groupUuid = group['group_uuid']?.toString() ?? '';
    final ownerUuid = group['owner_device_uuid']?.toString() ?? '';
    if (createdAt == null || groupUuid.isEmpty || ownerUuid.isEmpty) {
      final diagnostic = _diagnostic(
        rpc: rpc,
        code: 'INVALID_RPC_RESPONSE',
        message:
            'Group response is missing a valid created_at, group_uuid, '
            'or owner_device_uuid.',
        deviceUuid: currentDeviceUuid,
      );
      await _recordDiagnostic(diagnostic);
      throw DevicePairingException(
        'El grupo de sincronización recibido no es válido.',
        diagnostic: diagnostic,
      );
    }
    return PairingBootstrapResult(
      group: SyncGroup(
        groupUuid: groupUuid,
        ownerDeviceUuid: ownerUuid,
        createdAt: createdAt,
      ),
      devices: devicesValue
          .whereType<Map>()
          .map(
            (row) =>
                _deviceFrom(Map<String, Object?>.from(row), currentDeviceUuid),
          )
          .toList(growable: false),
    );
  }

  PairedDevice _deviceFrom(Map<String, Object?> row, String currentDeviceUuid) {
    final uuid = row['device_uuid']?.toString() ?? '';
    final pairedAt = _date(row['paired_at']);
    if (uuid.isEmpty || pairedAt == null) {
      throw const DevicePairingException('Se recibió un dispositivo inválido.');
    }
    return PairedDevice(
      deviceUuid: uuid,
      deviceName: row['device_name']?.toString() ?? '',
      platform: row['platform']?.toString() ?? '',
      pairedAt: pairedAt,
      lastSynchronizationAt: _date(row['last_sync_at']),
      isCurrentDevice: uuid == currentDeviceUuid,
    );
  }

  DateTime? _date(Object? value) =>
      DateTime.tryParse(value?.toString() ?? '')?.toLocal();

  Map<String, Object?> _diagnostic({
    required String rpc,
    required String? code,
    required Object? message,
    Object? details,
    Object? hint,
    String? deviceUuid,
  }) => <String, Object?>{
    'recorded_at': DateTime.now().toUtc().toIso8601String(),
    if (correlationId != null) 'correlation_id': correlationId,
    'rpc': rpc,
    'auth_state': _client.auth.currentSession == null
        ? 'session_absent'
        : 'session_present',
    'error_category': _errorCategory(code),
    'code': _safeText(code),
    'message': _safeText(message),
    'details': _safeText(details),
    'hint': _safeText(hint),
    if (deviceUuid != null)
      'device_uuid_fingerprint':
          SyncIdentityContinuityGuard.deviceUuidFingerprint(deviceUuid),
  };

  String? _deviceUuidFromParams(Map<String, Object?> params) {
    for (final key in const [
      'p_device_uuid',
      'p_current_device_uuid',
      'p_target_device_uuid',
    ]) {
      final value = params[key]?.toString().trim();
      if (value != null && value.isNotEmpty) return value;
    }
    return null;
  }

  Future<void> _recordDiagnostic(Map<String, Object?> diagnostic) async {
    SyncLogger.instance.log('Supabase pairing RPC failed', diagnostic);
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(diagnosticStorageKey, jsonEncode(diagnostic));
    } catch (_) {
      // Preserve the user-facing error if local diagnostic storage is unavailable.
    }
  }

  String? _safeText(Object? value) {
    if (value == null) return null;
    return SyncDiagnosticRecorder.sanitize(value.toString());
  }

  String _errorCategory(String? code) => switch (code?.toUpperCase()) {
    'P0001' => 'identity_conflict',
    '401' || 'PGRST301' => 'authentication',
    '403' => 'permission',
    'CLIENT_ERROR' => 'network_or_timeout',
    'INVALID_RPC_RESPONSE' => 'malformed_response',
    null => 'unexpected',
    _ => 'postgrest',
  };

  String _friendlyMessage(String message) {
    final normalized = message.toLowerCase();
    if (normalized.contains('device identity already registered') ||
        normalized.contains(
          'authentication already registered to another device',
        )) {
      return 'La identidad de este dispositivo no coincide con la registrada. '
          'Se conservaron los datos locales; no reinstales ni borres la app.';
    }
    if (normalized.contains('expired')) return 'El código ya venció.';
    if (normalized.contains('invalid pairing') ||
        normalized.contains('invalid_pairing')) {
      return 'El código o QR no es válido.';
    }
    if (normalized.contains('too many') || normalized.contains('too_many')) {
      return 'Demasiados intentos. Esperá unos minutos.';
    }
    if (normalized.contains('already paired') ||
        normalized.contains('already_paired')) {
      return 'Este dispositivo ya está vinculado.';
    }
    if (normalized.contains('already_in_shared_group')) {
      return 'Este dispositivo ya pertenece a otro grupo sincronizado.';
    }
    return 'No se pudo completar la vinculación.';
  }
}
