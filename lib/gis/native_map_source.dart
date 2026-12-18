/// A local vector-tile source that a native map renderer can consume without
/// copying or decoding the archive in Dart.
class GisNativeMapSource {
  const GisNativeMapSource({
    required this.id,
    required this.coverageId,
    required this.layerName,
    required this.archivePath,
    this.defaultCoverage = false,
    this.validatesHitGeometry = false,
  });

  final String id;
  final String coverageId;
  final String layerName;
  final String archivePath;
  final bool defaultCoverage;

  /// When true, a native feature hit is accepted only if the touched
  /// coordinate really belongs to the feature geometry, honouring inner rings
  /// (see `soil_hit_geometry.dart`). Off by default: only sources that opt in
  /// (currently San Luis) change behaviour.
  final bool validatesHitGeometry;
}

/// Optional capability implemented by repositories backed by a local
/// PMTiles archive. Kept separate from [GisRepository] so test repositories
/// and other storage implementations do not need native-map concerns.
abstract interface class GisNativeMapSourceProvider {
  Future<List<GisNativeMapSource>> getNativeMapSources();
}
