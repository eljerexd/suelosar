import 'buenos_aires_pmtiles_delivery.dart';
import 'cordoba_pmtiles_delivery.dart';
import 'san_luis_pmtiles_delivery.dart';
import 'pmtiles_delivery.dart';
import 'province_config.dart';
import 'santa_fe_pmtiles_delivery.dart';
import 'san_luis_province_config.dart';

/// A geographic rectangle in plain lat/lon — deliberately not
/// `flutter_map`'s `LatLngBounds`, so this stays usable from
/// `gis_repository.dart`'s engine-agnostic layer (which has never imported
/// `flutter_map`) as well as from `GisMapScreen`.
class GeoBounds {
  const GeoBounds({
    required this.minLatitude,
    required this.maxLatitude,
    required this.minLongitude,
    required this.maxLongitude,
  });

  final double minLatitude;
  final double maxLatitude;
  final double minLongitude;
  final double maxLongitude;

  bool containsPoint(double latitude, double longitude) {
    return latitude >= minLatitude &&
        latitude <= maxLatitude &&
        longitude >= minLongitude &&
        longitude <= maxLongitude;
  }

  bool intersects(GeoBounds other) {
    return minLatitude <= other.maxLatitude &&
        maxLatitude >= other.minLatitude &&
        minLongitude <= other.maxLongitude &&
        maxLongitude >= other.minLongitude;
  }

  /// Matches every possible tile — used to force a single coverage to act
  /// as if it were the only one registered (see GisMapScreen's
  /// `provinceConfig` parameter), without needing a special case in
  /// MultiCoverageRepository's intersection check.
  static const GeoBounds everywhere = GeoBounds(
    minLatitude: -90,
    maxLatitude: 90,
    minLongitude: -180,
    maxLongitude: 180,
  );
}

/// One provincial map source, positioned geographically — the unit
/// `MultiCoverageRepository` composes. Wraps [ProvinceConfig] (unchanged,
/// still exactly what a single-province `GisMapScreen` needs) rather than
/// folding bounds into it, since bounds are only meaningful once more than
/// one coverage exists at a time.
class MapCoverage {
  const MapCoverage({
    required this.config,
    required this.bounds,
    this.onDemandDelivery,
  });

  final ProvinceConfig config;
  final GeoBounds bounds;

  /// Non-null exactly for coverages delivered on demand via Play Feature/
  /// Asset Delivery (Santa Fe, Buenos Aires — Fase 11B/12A) rather than
  /// unconditionally bundled. Every place that used to special-case
  /// `id == 'santa_fe'` to decide "does this coverage need a download
  /// banner/manager entry/availability probe" now checks this field
  /// instead, so a coverage's on-demand-ness lives in exactly one place.
  final PmtilesDelivery? onDemandDelivery;

  String get id => config.id;

  /// Buenos Aires' real archive extent, read from its PMTiles header.
  /// minLatitude must cover Villarino and Patagones (about -41.05°): tiles
  /// south of this limit skip Buenos Aires entirely in MultiCoverageRepository.
  static final MapCoverage buenosAires = MapCoverage(
    config: ProvinceConfig.buenosAires,
    bounds: const GeoBounds(
      minLatitude: -41.054502,
      maxLatitude: -33.270843,
      minLongitude: -63.457031,
      maxLongitude: -56.656494,
    ),
    onDemandDelivery: BuenosAiresPmtilesDelivery.instance,
  );

  /// Santa Fe's real archive extent, read from its PMTiles header
  /// (Fase 3/6) — not estimated.
  static final MapCoverage santaFe = MapCoverage(
    config: ProvinceConfig.santaFe,
    bounds: const GeoBounds(
      minLatitude: -34.452218,
      maxLatitude: -27.994401,
      minLongitude: -62.885742,
      maxLongitude: -58.831787,
    ),
    onDemandDelivery: SantaFePmtilesDelivery.instance,
  );

  static final MapCoverage cordoba = MapCoverage(
    config: ProvinceConfig.cordoba,
    bounds: const GeoBounds(
      minLatitude: -35.047987,
      maxLatitude: -29.496988,
      minLongitude: -65.772057,
      maxLongitude: -61.743164,
    ),
    onDemandDelivery: CordobaPmtilesDelivery.instance,
  );

  /// Every coverage registered so far. Buenos Aires stays first — several
  /// call sites treat the first entry as the default/initial coverage
  /// (Fase 6 Parte 8: the app must keep opening on Buenos Aires).
  /// San Luis: entrega bajo demanda en Android, como las demás provincias.
  /// Límites leídos del encabezado PMTiles.
  static final MapCoverage sanLuis = MapCoverage(
    config: SanLuisProvince.config,
    bounds: const GeoBounds(
      minLatitude: SanLuisProvince.minLatitude,
      maxLatitude: SanLuisProvince.maxLatitude,
      minLongitude: SanLuisProvince.minLongitude,
      maxLongitude: SanLuisProvince.maxLongitude,
    ),
    onDemandDelivery: SanLuisPmtilesDelivery.instance,
  );

  /// Orden: Buenos Aires va primero y es la cobertura predeterminada
  /// (`gis_map_screen.dart` usa `_coverages.first`). San Luis va al final.
  static final List<MapCoverage> all = [
    buenosAires,
    santaFe,
    cordoba,
    sanLuis,
  ];
}
