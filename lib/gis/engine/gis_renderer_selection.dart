import 'package:flutter/foundation.dart';

// This is the same probe MapLibre's desktop target calls before it can create
// either its shared-GPU texture or its CPU readback texture. The dependency
// currently exposes no public availability API, so keep this compatibility
// boundary isolated here and covered by injected tests.
// ignore: implementation_imports
import 'package:maplibre_native/src/desktop/desktop_plugin.dart'
    as maplibre_desktop;

enum GisRendererKind { flutterMap, mapLibreNative }

@immutable
class GisRendererSelection {
  const GisRendererSelection({
    required this.kind,
    required this.reason,
    this.error,
    this.stackTrace,
  });

  final GisRendererKind kind;
  final String reason;
  final Object? error;
  final StackTrace? stackTrace;
}

abstract final class GisRendererSelector {
  /// Selects MapLibre only when requested and, on Windows, after the exact
  /// Vulkan-context prerequisite used by MapLibre succeeds.
  ///
  /// [probeVulkanContext] is injectable so platform decisions can be tested
  /// without loading the native Windows plugin in a Flutter test process.
  static GisRendererSelection select({
    required bool requested,
    required bool isWindows,
    required bool isAndroid,
    void Function()? probeVulkanContext,
  }) {
    if (!requested) {
      return const GisRendererSelection(
        kind: GisRendererKind.flutterMap,
        reason: 'MapLibre no está habilitado en esta compilación.',
      );
    }

    // Android keeps its established MapLibre path. The desktop Vulkan probe
    // is intentionally never called there.
    if (isAndroid || !isWindows) {
      return const GisRendererSelection(
        kind: GisRendererKind.mapLibreNative,
        reason: 'MapLibre Native está habilitado para esta plataforma.',
      );
    }

    try {
      (probeVulkanContext ?? maplibre_desktop.DesktopPlugin.vulkanContext)();
      return const GisRendererSelection(
        kind: GisRendererKind.mapLibreNative,
        reason: 'El contexto Vulkan de escritorio está disponible.',
      );
    } catch (error, stackTrace) {
      return GisRendererSelection(
        kind: GisRendererKind.flutterMap,
        reason: 'MapLibre no pudo inicializar un contexto Vulkan.',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }
}
