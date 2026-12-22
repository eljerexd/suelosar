import 'dart:async';

import 'package:flutter/material.dart';

import '../constants/app_icons.dart';

enum AppNotificationType { success, information, warning, error }

abstract final class AppNotification {
  static OverlayEntry? _activeEntry;
  static Completer<void>? _activeCompleter;

  static Future<void> show(
    BuildContext context, {
    required String message,
    AppNotificationType type = AppNotificationType.information,
    double bottomOffset = 24,
  }) {
    dismiss();
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return Future<void>.value();

    final mediaQuery = MediaQuery.of(context);
    final completer = Completer<void>();
    _activeCompleter = completer;
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (overlayContext) => _NotificationOverlay(
        message: message,
        type: type,
        bottom: bottomOffset + mediaQuery.padding.bottom,
        duration: _durationFor(type),
        onComplete: () => _finishEntry(entry, remove: true),
        onDispose: () => _finishEntry(entry, remove: false),
      ),
    );
    _activeEntry = entry;
    overlay.insert(entry);
    return completer.future;
  }

  static void dismiss() {
    final entry = _activeEntry;
    if (entry == null) return;
    _finishEntry(entry, remove: true);
  }

  static void _finishEntry(OverlayEntry entry, {required bool remove}) {
    if (!identical(_activeEntry, entry)) return;
    _activeEntry = null;
    final completer = _activeCompleter;
    _activeCompleter = null;
    if (completer != null && !completer.isCompleted) completer.complete();
    if (remove && entry.mounted) entry.remove();
  }

  static Duration _durationFor(AppNotificationType type) => switch (type) {
    AppNotificationType.success => const Duration(seconds: 2),
    AppNotificationType.information => const Duration(seconds: 2),
    AppNotificationType.warning => const Duration(milliseconds: 2500),
    AppNotificationType.error => const Duration(seconds: 3),
  };
}

class _NotificationOverlay extends StatefulWidget {
  const _NotificationOverlay({
    required this.message,
    required this.type,
    required this.bottom,
    required this.duration,
    required this.onComplete,
    required this.onDispose,
  });

  final String message;
  final AppNotificationType type;
  final double bottom;
  final Duration duration;
  final VoidCallback onComplete;
  final VoidCallback onDispose;

  @override
  State<_NotificationOverlay> createState() => _NotificationOverlayState();
}

class _NotificationOverlayState extends State<_NotificationOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _entrance;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) widget.onComplete();
      });
    _entrance = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.09, curve: Curves.easeOutCubic),
    );
    _controller.forward();
  }

  @override
  void dispose() {
    widget.onDispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = _colors(widget.type);
    final notification = AnimatedBuilder(
      animation: _entrance,
      builder: (context, child) => Opacity(
        opacity: _entrance.value,
        child: Transform.translate(
          offset: Offset(0, 8 * (1 - _entrance.value)),
          child: child,
        ),
      ),
      child: Material(
        color: colors.background,
        elevation: 5,
        shadowColor: Theme.of(context).colorScheme.shadow
            .withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 420),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(colors.icon, size: 19, color: Colors.white),
              const SizedBox(width: 9),
              Flexible(
                child: Text(
                  widget.message,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    // Centrado abajo en todas las plataformas, igual que los paneles del mapa.
    return Positioned(
      left: 20,
      right: 20,
      bottom: widget.bottom,
      child: Align(alignment: Alignment.bottomCenter, child: notification),
    );
  }

  // Fondos oscuros con texto blanco para que se distingan sobre el mapa claro.
  _NotificationColors _colors(AppNotificationType type) => switch (type) {
    AppNotificationType.success => const _NotificationColors(
      background: Color(0xFF5E7045),
      icon: AppIcons.success,
    ),
    AppNotificationType.information => const _NotificationColors(
      background: Color(0xFF3F463A),
      icon: AppIcons.information,
    ),
    AppNotificationType.warning => const _NotificationColors(
      background: Color(0xFF8A6116),
      icon: AppIcons.warning,
    ),
    AppNotificationType.error => const _NotificationColors(
      background: Color(0xFF9A3F36),
      icon: AppIcons.error,
    ),
  };
}

class _NotificationColors {
  const _NotificationColors({required this.background, required this.icon});

  final Color background;
  final IconData icon;
}
