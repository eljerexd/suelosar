import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../constants/asset_paths.dart';
import 'gis_soil_series.dart';

/// Estado documental de una unidad cartográfica de San Luis.
enum SanLuisUnitStatus {
  confirmed('confirmed', 'Composición documentada.'),
  partial(
    'partial',
    'Composición parcial: la publicación no informa el porcentaje de cada '
        'componente.',
  ),
  discrepant(
    'discrepant',
    'Dato pendiente: la publicación da valores distintos. No se muestra un '
        'porcentaje.',
  ),
  noSeries('no_series', 'Unidad sin series de suelo individuales.'),
  waterMisc(
    'water_misc',
    'Agua o área miscelánea: no es una composición de series de suelo.',
  );

  const SanLuisUnitStatus(this.code, this.message);

  final String code;
  final String message;
}

class SanLuisUnitComponent {
  const SanLuisUnitComponent({
    required this.name,
    required this.phase,
    required this.percentage,
    this.seriesId,
  });

  factory SanLuisUnitComponent.fromJson(Map<String, dynamic> json) =>
      SanLuisUnitComponent(
        name: (json['nameInCatalog'] ?? json['name']) as String,
        phase: (json['phase'] ?? '') as String,
        percentage: json['percentage'] as num?,
        seriesId: json['seriesId'] as String?,
      );

  final String name;
  final String phase;

  /// `null` cuando la publicación no lo informa o hay discrepancia.
  final num? percentage;

  /// ID interno (`SL-01`…`SL-70`); `null` si el componente no es una serie.
  final String? seriesId;
}

class SanLuisUnitVersion {
  const SanLuisUnitVersion({
    required this.label,
    required this.pdfPage,
    required this.components,
  });

  final String label;
  final int pdfPage;
  final List<SanLuisUnitComponent> components;
}

class SanLuisUnit {
  const SanLuisUnit({
    required this.sheet,
    required this.code,
    required this.status,
    required this.components,
    this.versions = const [],
    this.unitType = '',
    this.landscape = '',
    this.description,
  });

  final String sheet;
  final String code;
  final SanLuisUnitStatus status;
  final List<SanLuisUnitComponent> components;
  final List<SanLuisUnitVersion> versions;

  /// Consociación, Asociación, Complejo… Vacío si la publicación no lo indica.
  final String unitType;

  /// Descripción del paisaje de la unidad según el libro; vacía si todavía no
  /// fue cargada.
  final String landscape;
  final String? description;

  /// Las series de la unidad, una por ID. Si una serie figura en varias fases,
  /// sus porcentajes documentados se suman; si falta alguno, queda vacío.
  List<GisSoilSeries> get series {
    final byId = <String, List<SanLuisUnitComponent>>{};
    for (final component in components) {
      final id = component.seriesId;
      if (id != null) (byId[id] ??= []).add(component);
    }
    var position = 0;
    return List<GisSoilSeries>.unmodifiable([
      for (final entry in byId.entries)
        GisSoilSeries(
          name: entry.value.first.name,
          percentage: formatPercentage(_total(entry.value)),
          phase: entry.value.length == 1 ? entry.value.first.phase : '',
          position: ++position,
          seriesId: entry.key,
        ),
    ]);
  }

  static num? _total(List<SanLuisUnitComponent> components) {
    num total = 0;
    for (final component in components) {
      final percentage = component.percentage;
      if (percentage == null) return null;
      total += percentage;
    }
    return total;
  }

  static String formatPercentage(num? value) {
    if (value == null) return '';
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toString();
  }
}

/// Composición de las unidades de San Luis, externa al PMTiles. La identidad
/// es `HOJA` + `SIMBC`, distinguiendo mayúsculas (`AN1` y `An1` son distintas).
class SanLuisUnitCompositionRepository {
  SanLuisUnitCompositionRepository({AssetBundle? assetBundle})
    : _assetBundle = assetBundle ?? rootBundle;

  /// Instancia usada por el mapa, que necesita consultas sincrónicas.
  static final SanLuisUnitCompositionRepository shared =
      SanLuisUnitCompositionRepository();

  final AssetBundle _assetBundle;
  Map<String, SanLuisUnit>? _units;
  Future<void>? _loading;

  /// Carga el archivo una sola vez. Un fallo no interrumpe el mapa.
  Future<void> preload() => _loading ??= _load();

  /// `null` si todavía no se cargó o si el polígono no es de San Luis.
  SanLuisUnit? unitFor(Map<String, Object?> properties) {
    final sheet = properties['HOJA']?.toString();
    final code = properties['SIMBC']?.toString();
    if (sheet == null || code == null) return null;
    return _units?[jsonEncode([sheet, code])];
  }

  Future<void> _load() async {
    try {
      final decoded = jsonDecode(
        await _assetBundle.loadString(AssetPaths.sanLuisUnitComposition),
      ) as Map<String, dynamic>;
      if (decoded['version'] != 1 || decoded['province'] != 'san_luis') {
        throw const FormatException('Invalid San Luis unit composition.');
      }
      final units = <String, SanLuisUnit>{};
      for (final entry in (decoded['units'] as Map<String, dynamic>).entries) {
        units[entry.key] = _parse(entry.key, entry.value);
      }
      _units = Map<String, SanLuisUnit>.unmodifiable(units);
    } catch (error) {
      debugPrint('San Luis unit composition unavailable: $error');
      _loading = null;
    }
  }

  static SanLuisUnit _parse(String key, Object? value) {
    final identity = (jsonDecode(key) as List).cast<String>();
    final json = value as Map<String, dynamic>;
    List<SanLuisUnitComponent> components(Object? list) => [
      for (final item in (list as List? ?? const []))
        SanLuisUnitComponent.fromJson(item as Map<String, dynamic>),
    ];
    return SanLuisUnit(
      sheet: identity[0],
      code: identity[1],
      status: SanLuisUnitStatus.values.firstWhere(
        (status) => status.code == json['status'],
      ),
      components: components(json['components']),
      versions: [
        for (final version in (json['versions'] as List? ?? const []))
          SanLuisUnitVersion(
            label: (version as Map)['label'] as String,
            pdfPage: version['pdfPage'] as int,
            components: components(version['components']),
          ),
      ],
      unitType: (json['unitType'] ?? '') as String,
      landscape: (json['landscape'] ?? '') as String,
      description: json['description'] as String?,
    );
  }
}
