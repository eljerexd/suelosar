import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'gis_runtime_diagnostics.dart';

abstract interface class WindowsVulkanFallbackNoticePreferences {
  Future<bool> isAcknowledged();

  Future<bool> acknowledge();
}

class SharedPreferencesWindowsVulkanFallbackNoticePreferences
    implements WindowsVulkanFallbackNoticePreferences {
  const SharedPreferencesWindowsVulkanFallbackNoticePreferences();

  static const String preferenceKey =
      'windows_vulkan_fallback_notice_acknowledged';

  @override
  Future<bool> isAcknowledged() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(preferenceKey) ?? false;
  }

  @override
  Future<bool> acknowledge() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.setBool(preferenceKey, true);
  }
}

/// Displays the one-time Windows Vulkan fallback notice after offline GIS is
/// usable. Renderer selection and the transition to FlutterMap happen before
/// this notice is considered.
abstract final class WindowsVulkanFallbackNotice {
  static bool _attemptedInProcess = false;

  static Future<void> showIfEligible({
    required BuildContext context,
    required bool isWindows,
    required bool vulkanUnavailable,
    required bool fallbackReady,
    WindowsVulkanFallbackNoticePreferences preferences =
        const SharedPreferencesWindowsVulkanFallbackNoticePreferences(),
  }) async {
    if (!isWindows ||
        !vulkanUnavailable ||
        !fallbackReady ||
        _attemptedInProcess) {
      return;
    }
    _attemptedInProcess = true;

    var acknowledged = false;
    try {
      acknowledged = await preferences.isAcknowledged();
    } on Object catch (error, stackTrace) {
      await GisRuntimeDiagnostics.record(
        stage: 'vulkan-notice-preference-read-failed',
        renderer: 'flutter-map',
        error: error,
        stackTrace: stackTrace,
      );
    }
    if (acknowledged || !context.mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      requestFocus: true,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: AlertDialog(
          scrollable: true,
          constraints: const BoxConstraints(maxWidth: 560),
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          backgroundColor: Theme.of(dialogContext).colorScheme.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 12,
          shadowColor: Theme.of(dialogContext).colorScheme.shadow
              .withValues(alpha: 0.14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          titlePadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
          contentPadding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
          actionsPadding: const EdgeInsets.fromLTRB(24, 14, 24, 16),
          actionsAlignment: MainAxisAlignment.end,
          title: _buildNoticeHeading(dialogContext),
          content: _buildNoticeContent(dialogContext),
          actions: [
            FilledButton(
              autofocus: true,
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(dialogContext).colorScheme.primary,
                foregroundColor: Theme.of(dialogContext).colorScheme.onPrimary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 13,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () async {
                try {
                  final persisted = await preferences.acknowledge();
                  if (!persisted) {
                    throw StateError(
                      'SharedPreferences no confirmó la escritura del aviso.',
                    );
                  }
                  if (dialogContext.mounted) {
                    Navigator.of(dialogContext).pop();
                  }
                } on Object catch (error, stackTrace) {
                  await GisRuntimeDiagnostics.record(
                    stage: 'vulkan-notice-preference-write-failed',
                    renderer: 'flutter-map',
                    error: error,
                    stackTrace: stackTrace,
                  );
                }
              },
              child: const Text('Entendido'),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _buildNoticeHeading(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        ExcludeSemantics(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: SizedBox.square(
              dimension: 48,
              child: Icon(Icons.map_outlined, color: colors.primary, size: 23),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Compatibilidad gráfica',
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                'SuelosAR adaptó automáticamente el motor de mapas.',
                style: textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static Widget _buildNoticeContent(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tu equipo no pudo inicializar Vulkan. Para que puedas seguir '
            'utilizando SuelosAR, cambiamos automáticamente al motor gráfico '
            'alternativo.',
            style: textTheme.bodyLarge?.copyWith(height: 1.45),
          ),
          const SizedBox(height: 16),
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: colors.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline,
                    color: colors.onSurfaceVariant,
                    size: 19,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Los mapas podrían tardar más en cargar o tener menor '
                      'fluidez.',
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @visibleForTesting
  static void resetForTests() => _attemptedInProcess = false;
}
