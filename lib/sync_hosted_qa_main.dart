import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'sync/supabase_sync_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const HostedSupabaseQaApp());
}

class HostedSupabaseQaApp extends StatelessWidget {
  const HostedSupabaseQaApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'SuelosAR QA hospedada',
    theme: ThemeData(
      colorSchemeSeed: const Color(0xff536b36),
      useMaterial3: true,
    ),
    home: const HostedSupabaseQaScreen(),
  );
}

class HostedSupabaseQaScreen extends StatefulWidget {
  const HostedSupabaseQaScreen({super.key});

  @override
  State<HostedSupabaseQaScreen> createState() => _HostedSupabaseQaScreenState();
}

class _HostedSupabaseQaScreenState extends State<HostedSupabaseQaScreen> {
  final _client = http.Client();
  late final HostedSupabaseHealthProbe _probe = HostedSupabaseHealthProbe(
    config: SupabaseSyncConfig.fromEnvironment(),
    client: _client,
  );

  HostedSupabaseHealthResult? _result;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  @override
  void dispose() {
    _client.close();
    super.dispose();
  }

  Future<void> _check() async {
    setState(() {
      _checking = true;
      _result = null;
    });
    final result = await _probe.check();
    if (!mounted) return;
    setState(() {
      _result = result;
      _checking = false;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('SuelosAR QA hospedada')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Icon(Icons.cloud_outlined, size: 44),
        const SizedBox(height: 16),
        Text(
          'Comprobación de conexión (solo lectura)',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        SelectableText('Proyecto: ${_probe.projectHost}'),
        const SizedBox(height: 16),
        if (_checking)
          const LinearProgressIndicator()
        else if (_result case final result?)
          SelectableText(result.message),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: _checking ? null : _check,
          icon: const Icon(Icons.refresh),
          label: const Text('Volver a comprobar'),
        ),
        const SizedBox(height: 24),
        const Text(
          'Este APK no inicia sesión, registra dispositivos, crea markers ni '
          'ejecuta sincronización. Las escrituras quedan deshabilitadas hasta '
          'confirmar un proyecto Supabase de QA aislado.',
        ),
      ],
    ),
  );
}

class HostedSupabaseHealthProbe {
  HostedSupabaseHealthProbe({required this.config, required this.client});

  final SupabaseSyncConfig config;
  final http.Client client;

  String get projectHost {
    final uri = Uri.tryParse(config.url);
    return uri?.host.isNotEmpty == true ? uri!.host : 'sin configurar';
  }

  Future<HostedSupabaseHealthResult> check() async {
    final base = Uri.tryParse(config.url);
    if (!config.isConfigured ||
        base == null ||
        base.scheme != 'https' ||
        base.host.isEmpty ||
        base.userInfo.isNotEmpty) {
      return const HostedSupabaseHealthResult(
        reachable: false,
        message: 'Configuración HTTPS incompleta o inválida.',
      );
    }

    try {
      final response = await client
          .get(
            base.resolve('/auth/v1/health'),
            headers: {'apikey': config.publishableKey},
          )
          .timeout(const Duration(seconds: 15));
      final accepted = response.statusCode >= 200 && response.statusCode < 300;
      return HostedSupabaseHealthResult(
        reachable: accepted,
        statusCode: response.statusCode,
        message: accepted
            ? 'Servicio Auth accesible (HTTP ${response.statusCode}). '
                  'Esto no valida pairing ni sincronización.'
            : 'El servicio respondió HTTP ${response.statusCode}; '
                  'no se validó la conexión de la aplicación.',
      );
    } on Object catch (error) {
      return HostedSupabaseHealthResult(
        reachable: false,
        message: 'No se pudo completar la consulta (${error.runtimeType}).',
      );
    }
  }
}

class HostedSupabaseHealthResult {
  const HostedSupabaseHealthResult({
    required this.reachable,
    required this.message,
    this.statusCode,
  });

  final bool reachable;
  final String message;
  final int? statusCode;
}
