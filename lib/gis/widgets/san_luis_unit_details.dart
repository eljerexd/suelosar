import 'package:flutter/material.dart';

import '../san_luis_unit_composition_repository.dart';

/// Aviso de estado y componentes que no son series (inclusiones, cursos
/// antiguos, etc.) de una unidad de San Luis. Las series van en su lista.
class SanLuisUnitDetails extends StatelessWidget {
  const SanLuisUnitDetails({required this.unit, super.key});

  final SanLuisUnit unit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final others = [
      for (final component in unit.components)
        if (component.seriesId == null) component,
    ];
    final discrepant = unit.status == SanLuisUnitStatus.discrepant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (unit.status != SanLuisUnitStatus.confirmed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              unit.status.message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        if (unit.description != null) Text(unit.description!),
        if (!discrepant)
          for (final component in others) Text(_line(component)),
        if (discrepant)
          for (var index = 0; index < unit.versions.length; index++) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Versión ${index + 1}',
                style: theme.textTheme.titleSmall,
              ),
            ),
            for (final component in unit.versions[index].components)
              Text(_line(component)),
          ],
      ],
    );
  }

  static String _line(SanLuisUnitComponent component) {
    final phase = component.phase.isEmpty ? '' : ', ${component.phase}';
    final percentage = SanLuisUnit.formatPercentage(component.percentage);
    final amount = percentage.isEmpty ? '' : ': $percentage %';
    return '• ${component.name}$phase$amount';
  }
}
