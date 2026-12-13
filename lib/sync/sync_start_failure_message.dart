import 'sync_diagnostic_recorder.dart';
import 'sync_startup_failure.dart';

String syncStartFailureMessage({
  required bool configurationPresent,
  String? diagnostic,
  SyncStartupFailureKind? failureKind,
}) {
  final summary = switch (failureKind) {
    SyncStartupFailureKind.configuration =>
      'La configuración de Supabase está incompleta o es inválida',
    SyncStartupFailureKind.authentication =>
      'No se pudo validar la sesión de Supabase',
    SyncStartupFailureKind.permission =>
      'Supabase rechazó el permiso para registrar este dispositivo',
    SyncStartupFailureKind.identityContinuity => 'La sesión no coincide con la identidad local; no se cambió el dispositivo',
    SyncStartupFailureKind.deviceRegistration =>
      'Supabase no pudo validar el registro de este dispositivo',
    SyncStartupFailureKind.network =>
      'No se pudo conectar con Supabase para registrar el dispositivo',
    SyncStartupFailureKind.coordinator =>
      'El dispositivo está registrado, pero el coordinador no pudo iniciarse',
    null =>
      configurationPresent
          ? 'No se pudo iniciar el servicio de sincronización'
          : 'La configuración de Supabase está incompleta',
  };
  final detail = diagnostic?.trim();
  if (detail == null || detail.isEmpty) {
    return summary.endsWith('.') ? summary : '$summary.';
  }
  return '$summary: ${SyncDiagnosticRecorder.sanitize(detail)}';
}
