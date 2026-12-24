import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../pairing/device_pairing_models.dart';
import '../pairing/supabase_device_pairing_backend.dart';
import '../services/device_identity_service.dart';
import 'sync_coordinator.dart';
import 'sync_engine.dart';
import 'initial_history_sync.dart';
import 'sync_logger.dart';
import 'sync_diagnostic_recorder.dart';
import 'sync_identity_continuity_guard.dart';
import 'sync_identity_reset.dart';
import 'device_registration_gate.dart';
import 'authenticated_rpc_http_client.dart';
import 'auth_state_subscription.dart';
import 'authenticated_session_gate.dart';
import 'sync_startup_failure.dart';
import 'supabase_sync_backend_adapter.dart';
import 'supabase_sync_config.dart';
import 'uuid_v4.dart';

class SyncBootstrap {
  SyncBootstrap._();

  static SyncCoordinator? _coordinator;
  static SupabaseClient? _client;
  static Future<void>? _starting;
  static StreamSubscription<dynamic>? _authSubscription;
  static final DeviceRegistrationGate _registrationGate =
      DeviceRegistrationGate();
  static PairingBootstrapResult? _registrationResult;
  static String? _registeredAuthUserId;
  static String? _registeredDeviceUuid;
  static bool _configured = false;
  static bool _startupAttempted = false;
  static String? _startupError;
  static SyncStartupFailureKind? _startupFailureKind;
  static bool _previousSessionMissing = false;

  /// The saved session is gone and only pairing again can recover sync.
  static bool get needsRelink =>
      _previousSessionMissing &&
      _startupFailureKind == SyncStartupFailureKind.identityContinuity;

  static bool get isConfigured => _configured;
  static bool get isConnected =>
      _coordinator?.isStarted == true && canSynchronize;
  static bool get isCoordinatorPrepared => _coordinator != null;
  static bool get canSynchronize {
    final client = _client;
    if (client == null || client.auth.currentSession == null) return false;
    String currentDeviceUuid;
    try {
      currentDeviceUuid = _currentDeviceUuid;
    } catch (_) {
      return false;
    }
    return _registrationGate.authorization.allows(
      authUserId: client.auth.currentUser?.id,
      deviceUuid: currentDeviceUuid,
    );
  }

  static String? get startupError => _startupError;
  static SyncStartupFailureKind? get startupFailureKind => _startupFailureKind;
  static String get backendAdapterName =>
      isConfigured ? 'SupabaseSyncBackendAdapter' : 'No configurado';
  static Duration? get pollingInterval => _coordinator?.pollInterval;
  static InitialHistorySyncProgress get initialHistoryProgress =>
      _coordinator?.initialHistorySync.progress.value ??
      const InitialHistorySyncProgress();

  static Future<void> start() {
    if (isConnected) return Future<void>.value();
    final starting = _starting;
    if (starting != null) return starting;
    if (_startupAttempted) return Future<void>.value();
    _startupAttempted = true;
    return _starting ??= _start().whenComplete(() => _starting = null);
  }

  static Future<bool> startAndCheck() async {
    await start();
    return isConnected;
  }

  /// Explicit user-initiated retry. Startup calls never retry a failed RPC.
  static Future<bool> retryStartup() async {
    if (isConnected) return true;
    if (_starting != null) {
      await _starting;
      return isConnected;
    }
    if (_startupFailureKind == SyncStartupFailureKind.configuration ||
        _startupFailureKind == SyncStartupFailureKind.identityContinuity) {
      return false;
    }
    _startupAttempted = false;
    _startupError = null;
    _startupFailureKind = null;
    await start();
    return isConnected;
  }

  /// Explicit user action: drops the lost identity and starts a new one.
  static Future<bool> relinkWithNewIdentity() async {
    if (_starting != null) await _starting;
    if (!needsRelink) return false;
    await _coordinator?.dispose();
    _coordinator = null;
    _registrationGate.invalidate();
    _registrationResult = null;
    _registeredAuthUserId = null;
    _registeredDeviceUuid = null;
    await SyncIdentityReset.run();
    _previousSessionMissing = false;
    _startupError = null;
    _startupFailureKind = null;
    _startupAttempted = false;
    await start();
    return isConnected;
  }

  static Future<PairingBootstrapResult> ensureDeviceRegistered(
    PairingDeviceRegistration registration,
  ) async {
    await start();
    final result = _registrationResult;
    if (!isConnected ||
        result == null ||
        registration.deviceUuid != _registeredDeviceUuid) {
      throw DevicePairingException(
        _startupError ??
            'El dispositivo todavía no está autorizado para sincronizar.',
      );
    }
    return result;
  }

  static Future<void> _start() async {
    var stage = 'read_compile_time_configuration';
    _startupError = null;
    _startupFailureKind = null;
    SyncDiagnosticRecorder.beginRun(
      authStateReader: _diagnosticAuthState,
      deviceUuidReader: _diagnosticDeviceUuid,
    );
    try {
      final config = SupabaseSyncConfig.fromEnvironment();
      _configured = config.isConfigured;
      await SyncDiagnosticRecorder.record(
        origin: 'SyncBootstrap',
        stage: stage,
        outcome: config.safeConfigurationStatus,
      );
      SyncLogger.instance.log('Supabase synchronization configuration', {
        'configurationStatus': config.safeConfigurationStatus,
        'keyKind': config.keyKind,
        'isConfigured': config.isConfigured,
      });
      if (!config.isConfigured) {
        _startupFailureKind = SyncStartupFailureKind.configuration;
        _startupError = 'La configuración de Supabase está incompleta o tiene un formato inválido.';
        await SyncDiagnosticRecorder.record(
          origin: 'SyncBootstrap',
          stage: stage,
          outcome: 'failed',
          error: _startupError,
        );
        return;
      }

      var client = _client;
      if (client == null) {
        stage = 'read_initialized_supabase_client';
        try {
          client = Supabase.instance.client;
          await SyncDiagnosticRecorder.record(
            origin: 'SyncBootstrap',
            stage: stage,
            outcome: 'reused_initialized_client',
          );
        } catch (error) {
          await SyncDiagnosticRecorder.record(
            origin: 'SyncBootstrap',
            stage: stage,
            outcome: 'client_unavailable_initialize_required',
            error: error,
          );
          stage = 'supabase_initialize';
          await SyncDiagnosticRecorder.record(
            origin: 'SyncBootstrap',
            stage: stage,
            outcome: 'started',
          );
          await Supabase.initialize(
            url: config.url,
            publishableKey: config.publishableKey,
            httpClient: AuthenticatedRpcHttpClient(config.publishableKey),
          );
          client = Supabase.instance.client;
          await SyncDiagnosticRecorder.record(
            origin: 'SyncBootstrap',
            stage: stage,
            outcome: 'succeeded',
          );
        }
        _client = client;
      }
      final activeClient = client;
      _client = activeClient;
      _authSubscription ??= listenToAuthState(
        activeClient.auth.onAuthStateChange,
        (_) {
          if (!_registrationGate.authorization.isAuthorized || canSynchronize) {
            return;
          }
          final currentUserId = activeClient.auth.currentUser?.id;
          _registrationGate.authorization.revoke();
          _startupFailureKind =
              currentUserId != null && currentUserId != _registeredAuthUserId
              ? SyncStartupFailureKind.identityContinuity
              : SyncStartupFailureKind.authentication;
          _startupError =
              _startupFailureKind == SyncStartupFailureKind.identityContinuity
              ? 'La sesión cambió y ya no coincide con el dispositivo registrado.'
              : 'La sesión de Supabase ya no está disponible.';
          unawaited(
            SyncDiagnosticRecorder.record(
              origin: 'SyncBootstrap',
              stage: 'revalidate_auth_session',
              outcome: 'failed',
              errorCategory: _startupFailureKind!.name,
            ),
          );
          unawaited(_coordinator?.pause());
        },
      );

      stage = 'read_local_auth_and_continuity_state';
      final preferences = await SharedPreferences.getInstance();
      final currentAuthUserId = activeClient.auth.currentUser?.id;
      final hasSession = activeClient.auth.currentSession != null;
      final storedGroupUuid =
          preferences.getString(SyncIdentityContinuityGuard.groupStorageKey) ??
          '';
      final continuityIssue = SyncIdentityContinuityGuard.evaluate(
        boundAuthUserId: preferences.getString(
          SyncIdentityContinuityGuard.boundAuthUserIdStorageKey,
        ),
        currentAuthUserId: currentAuthUserId,
        hasSuccessfulSync:
            preferences
                .getString(SyncCoordinator.lastSuccessfulSyncStorageKey)
                ?.trim()
                .isNotEmpty ==
            true,
        hasStoredGroup: storedGroupUuid.trim().isNotEmpty,
      );
      await SyncDiagnosticRecorder.record(
        origin: 'SyncBootstrap',
        stage: stage,
        outcome: continuityIssue?.name ?? 'succeeded',
      );
      if (continuityIssue != null) {
        _previousSessionMissing =
            continuityIssue ==
            SyncIdentityContinuityIssue.previousSessionMissing;
        _startupFailureKind = SyncStartupFailureKind.identityContinuity;
        _startupError = switch (continuityIssue) {
          SyncIdentityContinuityIssue.previousSessionMissing =>
            'La sesión de sincronización anterior no está disponible. '
                'Se conservaron la identidad y los datos locales; no se creó '
                'otra cuenta anónima. Restaurá la sesión original antes de reintentar.',
          SyncIdentityContinuityIssue.authenticatedUserChanged =>
            'La sesión de sincronización no coincide con la identidad '
                'registrada para este dispositivo. Se conservaron los datos locales.',
        };
        SyncLogger.instance.log('Supabase identity continuity blocked', {
          'issue': continuityIssue.name,
          'deviceUuidFingerprint':
              SyncIdentityContinuityGuard.deviceUuidFingerprint(
                _currentDeviceUuid,
              ),
        });
        return;
      }

      if (!hasSession) {
        stage = 'anonymous_authentication';
        await SyncDiagnosticRecorder.record(
          origin: 'SyncBootstrap',
          stage: stage,
          outcome: 'started',
        );
        await activeClient.auth.signInAnonymously(
          data: {'device_uuid': _currentDeviceUuid},
        );
        await SyncDiagnosticRecorder.record(
          origin: 'SyncBootstrap',
          stage: stage,
          outcome: 'succeeded',
        );
      }

      stage = 'restore_and_validate_auth_session';
      final authenticatedSession = await _ensureAuthenticatedSession(
        activeClient,
      );

      final platform = _platformName();
      final registration = PairingDeviceRegistration(
        deviceUuid: _currentDeviceUuid,
        deviceName: 'SuelosAR $platform',
        platform: platform,
      );
      final authUserId = authenticatedSession.userId;

      stage = 'prepare_sync_coordinator';
      _coordinator ??= SyncCoordinator(
        engine: SyncEngine.instance,
        backend: SupabaseSyncBackendAdapter(
          client: client,
          deviceUuid: registration.deviceUuid,
        ),
        isAuthorized: () => canSynchronize,
      );
      await SyncDiagnosticRecorder.record(
        origin: 'SyncBootstrap',
        stage: stage,
        outcome: 'prepared_paused',
      );

      stage = 'register_sync_device';
      await SyncDiagnosticRecorder.record(
        origin: 'SyncBootstrap',
        stage: stage,
        outcome: 'started',
      );
      final result = await _registrationGate.registerAndAuthorize(
        authUserId: authUserId,
        currentAuthUserId: () => activeClient.auth.currentUser?.id,
        hasCurrentSession: () =>
            _hasFreshAuthenticatedSession(activeClient, authUserId),
        registration: registration,
        currentDeviceUuid: () => _currentDeviceUuid,
        register: () async {
          await _ensureAuthenticatedSession(
            activeClient,
            expectedUserId: authUserId,
          );
          return SupabaseDevicePairingBackend(
            activeClient,
            correlationId: SyncDiagnosticRecorder.correlationId,
          ).registerCurrentDevice(registration);
        },
      );
      if (!canSynchronize) {
        throw const _SyncStartupException(
          SyncStartupFailureKind.identityContinuity,
          'La sesión o identidad dejó de estar autorizada al validar el registro.',
        );
      }
      await SyncDiagnosticRecorder.record(
        origin: 'SyncBootstrap',
        stage: stage,
        outcome: 'succeeded',
      );

      _registrationResult = result;
      _registeredAuthUserId = authUserId;
      _registeredDeviceUuid = registration.deviceUuid;
      await preferences.setString(
        SyncIdentityContinuityGuard.boundAuthUserIdStorageKey,
        authUserId,
      );

      stage = 'sync_engine_start';
      await SyncDiagnosticRecorder.record(
        origin: 'SyncBootstrap',
        stage: stage,
        outcome: 'started_after_validated_registration',
      );
      await SyncEngine.instance.start();
      if (!canSynchronize) {
        throw const _SyncStartupException(
          SyncStartupFailureKind.identityContinuity,
          'La sesión cambió antes de habilitar la sincronización.',
        );
      }
      await SyncDiagnosticRecorder.record(
        origin: 'SyncBootstrap',
        stage: stage,
        outcome: 'succeeded',
      );
      stage = 'start_sync_coordinator';
      await SyncDiagnosticRecorder.record(
        origin: 'SyncBootstrap',
        stage: stage,
        outcome: 'started',
      );
      final started = await _coordinator!.start();
      if (!started || !canSynchronize) {
        throw const _SyncStartupException(
          SyncStartupFailureKind.coordinator,
          'El coordinador no pudo activarse con la identidad autorizada.',
        );
      }
      await SyncDiagnosticRecorder.record(
        origin: 'SyncBootstrap',
        stage: stage,
        outcome: 'succeeded',
      );
      SyncLogger.instance.log('Supabase synchronization initialized', {
        'pollingSeconds': _coordinator!.pollInterval.inSeconds,
      });
    } catch (error) {
      _registrationGate.authorization.revoke();
      await _coordinator?.pause();
      _startupFailureKind = _failureKind(stage, error);
      // A rejected refresh token removes the session during this same run.
      // Report it now instead of waiting for the next launch.
      final lostSession =
          _startupFailureKind == SyncStartupFailureKind.authentication &&
          _client != null &&
          _client!.auth.currentSession == null &&
          await _hasPreviousIdentity();
      if (lostSession) {
        _previousSessionMissing = true;
        _startupFailureKind = SyncStartupFailureKind.identityContinuity;
      }
      final pairingDiagnostic = error is DevicePairingException
          ? error.diagnostic
          : null;
      _startupError = SyncDiagnosticRecorder.sanitize(
        pairingDiagnostic?['message']?.toString() ?? error.toString(),
      );
      await SyncDiagnosticRecorder.record(
        origin: 'SyncBootstrap',
        stage: stage,
        outcome: 'failed',
        error: _startupError,
        code: pairingDiagnostic?['code']?.toString(),
        errorCategory: _errorCategory(stage, error),
        details: pairingDiagnostic?['details'],
        hint: pairingDiagnostic?['hint'],
      );
      SyncLogger.instance.log('Supabase synchronization startup failed', {
        'stage': stage,
        'errorType': error.runtimeType.toString(),
        'error': _startupError,
      });
    }
  }

  static Future<bool> _hasPreviousIdentity() async {
    final preferences = await SharedPreferences.getInstance();
    return SyncIdentityContinuityGuard.evaluate(
          boundAuthUserId: preferences.getString(
            SyncIdentityContinuityGuard.boundAuthUserIdStorageKey,
          ),
          currentAuthUserId: null,
          hasSuccessfulSync:
              preferences
                  .getString(SyncCoordinator.lastSuccessfulSyncStorageKey)
                  ?.trim()
                  .isNotEmpty ==
              true,
          hasStoredGroup:
              preferences
                  .getString(SyncIdentityContinuityGuard.groupStorageKey)
                  ?.trim()
                  .isNotEmpty ==
              true,
        ) !=
        null;
  }

  static Future<void> dispose() async {
    await _authSubscription?.cancel();
    _authSubscription = null;
    await _coordinator?.dispose();
    _coordinator = null;
    _registrationGate.invalidate();
    _registrationResult = null;
    _registeredAuthUserId = null;
    _registeredDeviceUuid = null;
    _startupAttempted = false;
    _startupError = null;
    _startupFailureKind = null;
    _previousSessionMissing = false;
  }

  static Future<bool> synchronizeNow() async {
    if (!_startupAttempted) {
      await start();
    }
    if (!canSynchronize || _coordinator?.isStarted != true) return false;
    return _coordinator!.synchronizeNow();
  }

  static Future<bool> reuploadLocalData() async {
    final coordinator = _coordinator;
    if (!canSynchronize || coordinator == null || !coordinator.isStarted) {
      return false;
    }
    await coordinator.reuploadLocalData();
    return true;
  }

  static Future<AuthenticatedSessionSnapshot> _ensureAuthenticatedSession(
    SupabaseClient client, {
    String? expectedUserId,
  }) async {
    try {
      return await AuthenticatedSessionGate().ensureReady(
        readSession: () => _readSessionSnapshot(client),
        readCurrentUserId: () => client.auth.currentUser?.id,
        refreshSession: () async {
          await client.auth.refreshSession();
        },
        expectedUserId: expectedUserId,
      );
    } on AuthenticatedSessionException catch (error) {
      throw _SyncStartupException(
        SyncStartupFailureKind.authentication,
        error.message,
      );
    }
  }

  static bool _hasFreshAuthenticatedSession(
    SupabaseClient client,
    String expectedUserId,
  ) {
    final snapshot = _readSessionSnapshot(client);
    return snapshot != null &&
        snapshot.userId == expectedUserId &&
        client.auth.currentUser?.id == expectedUserId &&
        snapshot.isUsableAt(DateTime.now());
  }

  static AuthenticatedSessionSnapshot? _readSessionSnapshot(
    SupabaseClient client,
  ) {
    final session = client.auth.currentSession;
    final userId = client.auth.currentUser?.id;
    if (session == null || userId == null) return null;
    return AuthenticatedSessionSnapshot.fromJwt(
      userId: userId,
      accessToken: session.accessToken,
    );
  }

  static SyncStartupFailureKind _failureKind(String stage, Object error) {
    if (error is _SyncStartupException) return error.kind;
    if (stage == 'read_compile_time_configuration' ||
        stage == 'supabase_initialize' ||
        stage == 'read_initialized_supabase_client') {
      return SyncStartupFailureKind.configuration;
    }
    if (stage == 'anonymous_authentication') {
      return SyncStartupFailureKind.authentication;
    }
    if (stage == 'read_local_auth_and_continuity_state') {
      return SyncStartupFailureKind.identityContinuity;
    }
    if (stage == 'register_sync_device') {
      if (error is DevicePairingException) {
        final code = error.diagnostic?['code']?.toString().toUpperCase();
        if (code == 'P0001' ||
            error.message.toLowerCase().contains('identidad') ||
            error.message.toLowerCase().contains('sesión cambió')) {
          return SyncStartupFailureKind.identityContinuity;
        }
        if (code == 'CLIENT_ERROR') return SyncStartupFailureKind.network;
        if (code == '403') return SyncStartupFailureKind.permission;
        if (const {'401', 'PGRST301'}.contains(code)) {
          return SyncStartupFailureKind.authentication;
        }
      }
      return SyncStartupFailureKind.deviceRegistration;
    }
    return SyncStartupFailureKind.coordinator;
  }

  static String _errorCategory(String stage, Object error) {
    if (error is _SyncStartupException) return error.kind.name;
    if (error is DevicePairingException) {
      final code = error.diagnostic?['code']?.toString().toUpperCase();
      if (code == 'P0001') return 'identity_conflict';
      if (error.message.toLowerCase().contains('identidad') ||
          error.message.toLowerCase().contains('sesión cambió')) {
        return 'identity_continuity';
      }
      if (code == '403') return 'permission';
      if (const {'401', 'PGRST301'}.contains(code)) return 'authentication';
      if (code == 'CLIENT_ERROR') return 'network_or_timeout';
      if (code == 'INVALID_RPC_RESPONSE') return 'malformed_response';
      if (code != null) return 'postgrest';
    }
    return stage == 'register_sync_device'
        ? 'unexpected_registration'
        : 'unexpected';
  }

  static String get _currentDeviceUuid =>
      DeviceIdentityService.instance.deviceUuid;

  static String _diagnosticAuthState() {
    try {
      final client = _client ?? Supabase.instance.client;
      return client.auth.currentSession == null
          ? 'session_absent'
          : 'session_present';
    } catch (_) {
      return 'client_unavailable';
    }
  }

  static String? _diagnosticDeviceUuid() {
    final uuid = _currentDeviceUuid;
    return UuidV4.isValid(uuid) ? uuid : null;
  }

  static String _platformName() => switch (defaultTargetPlatform) {
    TargetPlatform.android => 'Android',
    TargetPlatform.iOS => 'iOS',
    TargetPlatform.windows => 'Windows',
    TargetPlatform.macOS => 'macOS',
    TargetPlatform.linux => 'Linux',
    TargetPlatform.fuchsia => 'Fuchsia',
  };
}

class _SyncStartupException implements Exception {
  const _SyncStartupException(this.kind, this.message);

  final SyncStartupFailureKind kind;
  final String message;

  @override
  String toString() => message;
}
