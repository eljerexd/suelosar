import 'package:flutter/material.dart';

/// Asks before replacing this device's sync identity.
Future<bool> confirmSyncRelink(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('¿Vincular de nuevo?'),
      content: const Text(
        'Se perdió la vinculación de este dispositivo. Tus marcadores y '
        'mediciones se conservan acá, pero hay que volver a vincularlo con '
        'tus otros dispositivos.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Continuar'),
        ),
      ],
    ),
  );
  return confirmed == true;
}
