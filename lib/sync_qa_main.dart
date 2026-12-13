import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'models/personal_marker.dart';
import 'pairing/device_pairing_models.dart';
import 'pairing/supabase_device_pairing_backend.dart';
import 'services/device_identity_service.dart';
import 'sync/supabase_sync_config.dart';
import 'sync/sync_bootstrap.dart';
import 'sync/sync_engine.dart';
import 'sync/sync_operation.dart';
import 'sync/sync_state.dart';
import 'sync/uuid_v4.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SyncQaApp());
}

class SyncQaApp extends StatelessWidget {
  const SyncQaApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'SuelosAR Sync QA',
    theme: ThemeData(
      colorSchemeSeed: const Color(0xff536b36),
      useMaterial3: true,
    ),
    home: const SyncQaScreen(),
  );
}

class SyncQaScreen extends StatefulWidget {
  const SyncQaScreen({super.key});

  @override
  State<SyncQaScreen> createState() => _SyncQaScreenState();
}

class _SyncQaScreenState extends State<SyncQaScreen> {
  static const _expectedUrl = 'http://127.0.0.1:55501';
  final _pairingCodeController = TextEditingController();
  late final Future<void> _ready;
  SupabaseDevicePairingBackend? _pairing;
  PairingDeviceRegistration? _registration;
  String _status = 'Inicializando contra el backend local QA…';
  String? _groupUuid;
  String? _createdCode;
  List<String> _localMarkerNames = const [];
  int _pending = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _ready = _initialize();
  }

  @override
  void dispose() {
    _pairingCodeController.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    try {
      final config = SupabaseSyncConfig.fromEnvironment();
      if (config.url != _expectedUrl ||
          config.publishableKey != 'local-syncqa-public-key-v1') {
        throw StateError(
          'Refusing to start: this QA build is not pointed at its local-only backend.',
        );
      }
      await DeviceIdentityService.instance.initialize();
      await Supabase.initialize(
        url: config.url,
        publishableKey: config.publishableKey,
      );
      await SyncBootstrap.start();

      final platform = 'Android Sync QA';
      final registration = PairingDeviceRegistration(
        deviceUuid: DeviceIdentityService.instance.deviceUuid,
        deviceName:
            'SuelosAR QA ${DeviceIdentityService.instance.deviceUuid.substring(0, 8)}',
        platform: platform,
      );
      final pairing = SupabaseDevicePairingBackend(Supabase.instance.client);
      final bootstrap = await pairing.registerCurrentDevice(registration);
      final queue = await SyncEngine.instance.queue.readAll();
      if (!mounted) return;
      setState(() {
        _registration = registration;
        _pairing = pairing;
        _groupUuid = bootstrap.group.groupUuid;
        _pending = queue.length;
        _status =
            'Backend local y SyncBootstrap listos; dispositivo registrado.';
      });
      await _refreshLocalMarkers();
    } catch (error) {
      if (!mounted) return;
      setState(() => _status = 'ERROR: $error');
    }
  }

  Future<void> _createInvitation() async => _runAction(() async {
    final pairing = _pairing!;
    final invitation = await pairing.createPairingSession(_registration!);
    setState(() {
      _createdCode = invitation.pairingCode;
      _status =
          'Invitación creada; vence ${invitation.expiresAt.toIso8601String()}';
    });
  });

  Future<void> _claimInvitation() async => _runAction(() async {
    final result = await _pairing!.claimPairingToken(
      registration: _registration!,
      pairingCode: _pairingCodeController.text.trim(),
    );
    setState(() {
      _groupUuid = result.group.groupUuid;
      _status = 'Dispositivo vinculado mediante claim_pairing_session.';
      _createdCode = null;
    });
  });

  Future<void> _createMarker() async => _runAction(() async {
    final uuid = UuidV4.generate();
    final now = DateTime.now().toUtc();
    final deviceSuffix = _registration!.deviceUuid.substring(0, 8);
    await SyncEngine.instance.recordLocalChange(
      entityType: SyncEntityType.marker,
      operationType: SyncOperationType.create,
      uuid: uuid,
      payload: <String, Object?>{
        'uuid': uuid,
        'id': 'sync-qa-$deviceSuffix',
        'name': 'QA marker $deviceSuffix',
        'description': 'Synthetic local-only sync validation data',
        'category': 'observation',
        'latitude': -34.6,
        'longitude': -58.4,
        'createdAt': now.toIso8601String(),
        'updatedAt': now.toIso8601String(),
        'deletedAt': null,
        'syncState': SyncState.pendingUpload.name,
      },
    );
    final queued = await SyncEngine.instance.queue.readAll();
    setState(() {
      _pending = queued.length;
      _status = 'Operación sintética en cola: $uuid';
    });
    await SyncBootstrap.synchronizeNow();
    await _refreshCounts();
  });

  Future<void> _synchronize() async => _runAction(() async {
    await SyncBootstrap.synchronizeNow();
    await _refreshCounts();
    setState(
      () => _status = 'Sincronización solicitada por el coordinador real.',
    );
  });

  Future<void> _refreshCounts() async {
    final queue = await SyncEngine.instance.queue.readAll();
    await _refreshLocalMarkers();
    if (mounted) setState(() => _pending = queue.length);
  }

  Future<void> _refreshLocalMarkers() async {
    final preferences = await SharedPreferences.getInstance();
    final names = <String>[];
    for (final encoded
        in preferences.getStringList(PersonalMarker.storageKey) ?? const []) {
      try {
        final marker = PersonalMarker.fromJson(
          Map<String, Object?>.from(
            (jsonDecode(encoded) as Map).cast<String, Object?>(),
          ),
        );
        if (marker.name.startsWith('QA marker ')) names.add(marker.name);
      } catch (_) {
        // Ignore unrelated or legacy local marker values in this test profile.
      }
    }
    if (mounted) setState(() => _localMarkerNames = names);
  }

  Future<void> _runAction(Future<void> Function() action) async {
    if (_busy || _pairing == null) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _status = 'ERROR: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('SuelosAR Sync QA local')),
    body: FutureBuilder<void>(
      future: _ready,
      builder: (context, snapshot) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          SelectableText('Estado: $_status'),
          const SizedBox(height: 8),
          SelectableText('API: $_expectedUrl'),
          SelectableText(
            'Device UUID: ${_registration?.deviceUuid ?? 'inicializando'}',
          ),
          SelectableText('Group UUID: ${_groupUuid ?? 'sin grupo'}'),
          SelectableText('Cola local pendiente: $_pending'),
          SelectableText(
            'Markers QA descargados: ${_localMarkerNames.join(', ')}',
          ),
          if (_createdCode != null) ...[
            const SizedBox(height: 8),
            SelectableText('Código de invitación (temporal): $_createdCode'),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy || _pairing == null ? null : _createInvitation,
            child: const Text('Crear invitación'),
          ),
          TextField(
            controller: _pairingCodeController,
            keyboardType: TextInputType.number,
            maxLength: 6,
            decoration: const InputDecoration(
              labelText: 'Código para vincular este dispositivo',
            ),
          ),
          FilledButton.tonal(
            onPressed: _busy || _pairing == null ? null : _claimInvitation,
            child: const Text('Vincular con código'),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _busy || _pairing == null ? null : _createMarker,
            child: const Text('Crear marker sintético y sincronizar'),
          ),
          OutlinedButton(
            onPressed: _busy || _pairing == null ? null : _synchronize,
            child: const Text('Sincronizar ahora'),
          ),
          OutlinedButton(
            onPressed: _busy
                ? null
                : () async {
                    await _refreshCounts();
                    if (mounted) {
                      setState(() => _status = 'Estado local actualizado.');
                    }
                  },
            child: const Text('Actualizar estado local'),
          ),
          if (_busy) const Center(child: CircularProgressIndicator()),
        ],
      ),
    ),
  );
}
