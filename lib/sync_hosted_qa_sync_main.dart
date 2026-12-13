import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'models/personal_marker.dart';
import 'pairing/device_pairing_models.dart';
import 'pairing/supabase_device_pairing_backend.dart';
import 'repositories/sync_aware_local_repository.dart';
import 'services/device_identity_service.dart';
import 'sync/hosted_qa_sync_config.dart';
import 'sync/supabase_sync_backend_adapter.dart';
import 'sync/sync_coordinator.dart';
import 'sync/sync_engine.dart';
import 'sync/sync_state.dart';
import 'sync/sync_status.dart';
import 'sync/uuid_v4.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const HostedQaSyncApp());
}

class HostedQaSyncApp extends StatelessWidget {
  const HostedQaSyncApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'SuelosAR QA Sync',
    theme: ThemeData(
      colorSchemeSeed: const Color(0xff536b36),
      useMaterial3: true,
    ),
    home: const HostedQaSyncScreen(),
  );
}

class HostedQaSyncScreen extends StatefulWidget {
  const HostedQaSyncScreen({super.key});

  @override
  State<HostedQaSyncScreen> createState() => _HostedQaSyncScreenState();
}

class _HostedQaSyncScreenState extends State<HostedQaSyncScreen> {
  static const _markerUuidKey = 'hosted_qa_sync.marker_uuid';

  final _pairingCodeController = TextEditingController();
  final _config = HostedQaSyncConfig.fromEnvironment();
  final _engine = SyncEngine.instance;

  SupabaseClient? _client;
  SupabaseDevicePairingBackend? _pairing;
  SyncCoordinator? _coordinator;
  PairingDeviceRegistration? _registration;
  String? _groupUuid;
  String? _markerUuid;
  String? _invitationCode;
  DateTime? _invitationExpiresAt;
  String? _remoteMarkerStatus;
  int _pending = 0;
  bool _busy = false;
  String _status = 'Sin conexión. Las escrituras requieren tocar Conectar.';

  @override
  void dispose() {
    _pairingCodeController.dispose();
    unawaited(_coordinator?.dispose());
    super.dispose();
  }

  Future<void> _connect() => _run(() async {
    _config.requireSafeProject();
    await DeviceIdentityService.instance.initialize();
    final client = await _initializeSupabase();
    if (client.auth.currentSession == null) {
      await client.auth.signInAnonymously(
        data: {'device_uuid': DeviceIdentityService.instance.deviceUuid},
      );
    }

    final registration = PairingDeviceRegistration(
      deviceUuid: DeviceIdentityService.instance.deviceUuid,
      deviceName:
          'SuelosAR Hosted QA ${DeviceIdentityService.instance.deviceUuid.substring(0, 8)}',
      platform: 'Android Hosted QA',
    );
    final pairing = SupabaseDevicePairingBackend(client);
    final bootstrap = await pairing.registerCurrentDevice(registration);

    await _engine.start();
    final coordinator = SyncCoordinator(
      engine: _engine,
      backend: SupabaseSyncBackendAdapter(
        client: client,
        deviceUuid: registration.deviceUuid,
      ),
      pollInterval: const Duration(minutes: 1),
    );
    await coordinator.start();

    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _client = client;
      _pairing = pairing;
      _coordinator = coordinator;
      _registration = registration;
      _groupUuid = bootstrap.group.groupUuid;
      _pending = 0;
      _markerUuid = preferences.getString(_markerUuidKey);
      _status = 'Auth anónimo, dispositivo registrado y sync iniciado en QA.';
    });
    await _refreshLocalState();
  });

  Future<SupabaseClient> _initializeSupabase() async {
    final current = _client;
    if (current != null) return current;
    try {
      final client = Supabase.instance.client;
      _client = client;
      return client;
    } on Object {
      await Supabase.initialize(
        url: _config.supabase.url,
        publishableKey: _config.supabase.publishableKey,
      );
      final client = Supabase.instance.client;
      _client = client;
      return client;
    }
  }

  Future<void> _createInvitation() => _run(() async {
    final session = await _pairing!.createPairingSession(_registration!);
    if (!mounted) return;
    setState(() {
      _invitationCode = session.pairingCode;
      _invitationExpiresAt = session.expiresAt;
      _status = 'Invitación de QA creada; vence en cinco minutos.';
    });
  });

  Future<void> _claimInvitation() => _run(() async {
    final result = await _pairing!.claimPairingToken(
      registration: _registration!,
      pairingCode: _pairingCodeController.text.trim(),
    );
    await _coordinator!.synchronizeNow();
    if (!mounted) return;
    setState(() {
      _groupUuid = result.group.groupUuid;
      _invitationCode = null;
      _status = 'Este dispositivo quedó vinculado al grupo QA.';
    });
    _pairingCodeController.clear();
    await _refreshLocalState();
  });

  Future<void> _createOrReuseMarker() => _run(() async {
    final preferences = await SharedPreferences.getInstance();
    final allMarkers = _readLocalMarkers(preferences);
    final storedUuid = preferences.getString(_markerUuidKey);
    final existing = allMarkers.where((marker) => marker.uuid == storedUuid);
    final marker = existing.isNotEmpty
        ? existing.first
        : PersonalMarker(
            id: 'SYNC-QA-${_registration!.deviceUuid.substring(0, 8)}',
            uuid: storedUuid ?? UuidV4.generate(),
            name: 'SYNC-QA',
            description:
                'Synthetic Hosted QA marker for ${_registration!.deviceUuid.substring(0, 8)}',
            latitude: -34.6037,
            longitude: -58.3816,
            category: PersonalMarkerCategory.observation,
            createdAt: DateTime.now().toUtc(),
            syncState: SyncState.pendingUpload,
          );

    await preferences.setString(_markerUuidKey, marker.uuid);
    await SyncAwareLocalRepository.instance.saveMarkers([
      ...allMarkers.where((item) => item.uuid != marker.uuid),
      marker,
    ]);
    await _engine.scanPendingChanges();
    await _refreshLocalState();
    await _coordinator!.synchronizeNow();
    await _verifyRemoteMarker(marker.uuid);
    await _refreshLocalState();
  });

  Future<void> _synchronize() => _run(() async {
    await _coordinator!.synchronizeNow();
    final markerUuid = _markerUuid;
    if (markerUuid != null) await _verifyRemoteMarker(markerUuid);
    await _refreshLocalState();
  });

  Future<void> _verifyRemoteMarker(String uuid) async {
    final rows = await _client!
        .from('markers')
        .select('uuid,payload')
        .eq('uuid', uuid);
    final matches = rows.where((row) {
      final payload = row['payload'];
      return row['uuid'] == uuid &&
          payload is Map &&
          payload['name'] == 'SYNC-QA';
    }).length;
    if (!mounted) return;
    setState(() {
      _remoteMarkerStatus = matches == 1
          ? 'Servidor: 1 marker SYNC-QA con este UUID.'
          : 'Servidor: se esperó 1 marker SYNC-QA; encontrados $matches.';
      _status = matches == 1
          ? 'Marker confirmado por el servidor; sin duplicados.'
          : 'La sincronización requiere revisión.';
    });
  }

  Future<void> _refreshLocalState() async {
    final preferences = await SharedPreferences.getInstance();
    final queue = await _engine.queue.readAll();
    if (!mounted) return;
    setState(() {
      _pending = queue.length;
      _markerUuid ??= preferences.getString(_markerUuidKey);
    });
  }

  List<PersonalMarker> _readLocalMarkers(SharedPreferences preferences) {
    final markers = <PersonalMarker>[];
    for (final encoded
        in preferences.getStringList(PersonalMarker.storageKey) ?? const []) {
      try {
        final decoded = jsonDecode(encoded);
        if (decoded is Map<String, dynamic>) {
          markers.add(PersonalMarker.fromJson(decoded));
        }
      } on Object {
        // Ignore malformed local entries without changing the stored list.
      }
    }
    return markers;
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on Object catch (error) {
      if (mounted) setState(() => _status = _safeError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _safeError(Object error) {
    if (error is PostgrestException) {
      final code = error.code;
      return code == null
          ? 'PostgREST rechazó la operación (${error.runtimeType}).'
          : 'PostgREST rechazó la operación (código $code).';
    }
    if (error is AuthException) return 'Auth rechazó la operación.';
    if (error is StateError) return error.message;
    return 'La operación falló (${error.runtimeType}); no se muestran tokens ni headers.';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('SuelosAR Hosted Sync QA')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('Backend separado para pruebas con datos sintéticos.'),
        const SizedBox(height: 8),
        SelectableText('Proyecto QA: ${_config.projectHost}'),
        const SizedBox(height: 8),
        Text('Estado: $_status'),
        if (_registration case final registration?)
          SelectableText('Device UUID: ${registration.deviceUuid}'),
        if (_groupUuid case final group?) SelectableText('Grupo: $group'),
        Text('Operaciones locales pendientes: $_pending'),
        if (_markerUuid case final marker?)
          SelectableText('UUID estable del marker QA: $marker'),
        if (_remoteMarkerStatus case final remote?) Text(remote),
        ValueListenableBuilder<SyncStatus>(
          valueListenable: _engine.status,
          builder: (context, status, _) =>
              Text('Estado del motor: ${status.name}'),
        ),
        if (_invitationCode case final code?) ...[
          const SizedBox(height: 8),
          SelectableText('Código de vinculación QA: $code'),
          Text('Vence: ${_invitationExpiresAt?.toLocal()}'),
        ],
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _busy || _coordinator != null ? null : _connect,
          icon: const Icon(Icons.cloud_sync_outlined),
          label: const Text('Conectar al proyecto QA'),
        ),
        OutlinedButton(
          onPressed: _busy || _pairing == null ? null : _createInvitation,
          child: const Text('Crear invitación QA'),
        ),
        TextField(
          controller: _pairingCodeController,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration: const InputDecoration(labelText: 'Código de otro QA'),
        ),
        OutlinedButton(
          onPressed: _busy || _pairing == null ? null : _claimInvitation,
          child: const Text('Vincular este dispositivo'),
        ),
        FilledButton.tonal(
          onPressed: _busy || _coordinator == null
              ? null
              : _createOrReuseMarker,
          child: const Text('Crear / verificar marker SYNC-QA'),
        ),
        OutlinedButton(
          onPressed: _busy || _coordinator == null ? null : _synchronize,
          child: const Text('Sincronizar y verificar de nuevo'),
        ),
        if (_busy) const LinearProgressIndicator(),
        const SizedBox(height: 12),
        const Text(
          'Conectar crea o reutiliza una sesión anónima QA y registra este '
          'dispositivo. El marker usa un UUID local persistente y nunca crea '
          'un segundo registro al reintentar. No usar con datos personales.',
        ),
      ],
    ),
  );
}
