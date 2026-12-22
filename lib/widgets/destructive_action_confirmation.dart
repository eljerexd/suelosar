import 'package:flutter/material.dart';

import '../services/settings_service.dart';

Future<bool> confirmDestructiveAction(
  BuildContext context, {
  required String title,
  required String message,
  // Para borrados que no se pueden deshacer sin volver a descargar.
  bool alwaysConfirm = false,
}) async {
  if (!alwaysConfirm && !SettingsService.instance.confirmBeforeDeleting) {
    return true;
  }

  return await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Eliminar'),
            ),
          ],
        ),
      ) ??
      false;
}
