import 'package:latlong2/latlong.dart';

import '../constants/asset_paths.dart';
import '../repositories/san_luis_series_repository.dart';
import 'gis_layer.dart';
import 'native_map_source.dart';
import 'province_config.dart';
import 'san_luis_unit_composition_repository.dart';
import 'series_resolver.dart';

/// Configuración aislada de San Luis.
///
/// San Luis está registrada en `MapCoverage.all` (`map_coverage.dart`). Este
/// archivo no importa `map_coverage.dart`, para evitar un ciclo de importación.
/// Los cambios que siguen pendientes para integrar San Luis por completo están
/// listados en el informe 10, sección 15.
///
/// Decisiones de esta etapa:
/// - La composición de series no está en el PMTiles: se lee de un archivo
///   aparte, por `HOJA` + `SIMBC` (ver [SanLuisUnitCompositionRepository]).
/// - Atribución: INTA, Gobierno de la Provincia de San Luis. La respuesta
///   informal de contacto no constituye autorización institucional definitiva
///   sobre todos los documentos e imágenes.
/// - Descarga bajo demanda: en Android el PMTiles va en el módulo
///   `sanLuisPmtiles` (ver `SanLuisPmtilesDelivery`).
/// - Validación de selección: [nativeSource] activa `validatesHitGeometry`
///   solo para San Luis.
class SanLuisProvince {
  SanLuisProvince._();

  /// Identificador de cobertura. Coincide con `GisNativeMapSource.coverageId`.
  static const String id = 'san_luis';

  /// Límites del archivo, leídos del encabezado PMTiles v2 (no estimados).
  /// Se exponen como escalares para no importar `map_coverage.dart` y evitar
  /// un ciclo de importación. `MapCoverage.sanLuis` los usa.
  static const double minLatitude = -36.031332;
  static const double maxLatitude = -31.833816;
  static const double minLongitude = -67.5;
  static const double maxLongitude = -64.863281;

  /// Centro del encabezado PMTiles (zoom 14).
  static const LatLng center = LatLng(-33.109948, -66.016846);

  static const GisArchiveInfo archiveInfo = GisArchiveInfo(
    minZoom: 4,
    maxZoom: 14,
    centerLatitude: -33.109948,
    centerLongitude: -66.016846,
  );

  /// Configuración provincial en el mismo modelo que Buenos Aires, Santa Fe y
  /// Córdoba. Sin registrar.
  static final ProvinceConfig config = ProvinceConfig(
    id: id,
    pmtilesAsset: AssetPaths.sanLuisGisPmTiles,
    pmtilesVersionAsset: AssetPaths.sanLuisGisPmTilesVersion,
    referenceMapAsset: AssetPaths.sanLuisAgronomicReferenceMap,
    pmtilesLayerName: AssetPaths.gisLayerName,
    initialCenter: center,
    defaultArchiveInfo: archiveInfo,
    seriesResolver: SanLuisSeriesResolver(SanLuisSeriesRepository()),
    seriesNameResolver: const IdentitySeriesNameResolver(),
    preloadSeriesNames: SanLuisUnitCompositionRepository.shared.preload,
    downloadMetadata: ProvinceDownloadMetadata(
      description: 'Cartografía de suelos y polígonos',
      coverage: 'Cobertura: Provincia de San Luis',
      sourceLines: const [
        'Fuente: INTA, Gobierno de la Provincia de San Luis',
        'Composición de series: Cartas de Suelos (INTA)',
      ],
    ),
    pmtilesDownloadSizeBytes: 13189246,
    downloadBannerAnchor: const LatLng(-33.75, -66.0),
  );

  /// Fuente nativa de MapLibre para el archivo local.
  ///
  /// Activa `validatesHitGeometry` solo aquí. `defaultCoverage` es false, de
  /// modo que los identificadores llevan el prefijo de cobertura, igual que
  /// las demás provincias en multi-cobertura.
  static GisNativeMapSource nativeSource({required String archivePath}) {
    return GisNativeMapSource(
      id: 'soil-$id',
      coverageId: id,
      layerName: AssetPaths.gisLayerName,
      archivePath: archivePath,
      validatesHitGeometry: true,
    );
  }
}
