import 'package:flutter_test/flutter_test.dart';
import 'package:suelosar/gis/gis_feature.dart';
import 'package:suelosar/gis/gis_layer.dart';
import 'package:suelosar/gis/gis_repository.dart';
import 'package:suelosar/gis/map_coverage.dart';
import 'package:suelosar/gis/multi_coverage_repository.dart';
import 'package:suelosar/gis/native_map_source.dart';
import 'package:suelosar/gis/province_config.dart';

/// Repositorio falso que expone una fuente nativa con el indicador indicado.
class _NativeFakeRepository implements GisRepository, GisNativeMapSourceProvider {
  _NativeFakeRepository({required this.validates, required this.archivePath});

  final bool validates;
  final String archivePath;

  @override
  Future<GisArchiveInfo> initialize() async => const GisArchiveInfo(
    minZoom: 4,
    maxZoom: 14,
    centerLatitude: 0,
    centerLongitude: 0,
  );

  @override
  Future<GisLayer> loadTile(GisTileCoordinates coordinates) async =>
      GisLayer(id: 'x', name: 'soil_polygons', features: const <GisFeature>[]);

  @override
  Future<void> close() async {}

  @override
  Future<List<GisNativeMapSource>> getNativeMapSources() async => [
    GisNativeMapSource(
      id: 'soil-origin',
      coverageId: 'origin',
      layerName: 'soil_polygons',
      archivePath: archivePath,
      validatesHitGeometry: validates,
    ),
  ];
}

MultiCoverageRepository _repositoryFor(
  List<MapCoverage> coverages, {
  required String defaultId,
  required Map<String, bool> validatesByCoverage,
}) {
  return MultiCoverageRepository(
    coverages: coverages,
    defaultCoverageId: defaultId,
    isCoverageAvailable: (_) async => true,
    repositoryBuilder: (coverage) => _NativeFakeRepository(
      validates: validatesByCoverage[coverage.id] ?? false,
      archivePath: '${coverage.id}.pmtiles',
    ),
  );
}

// Cobertura mínima con la misma configuración real de cada provincia.
MapCoverage _coverageFor(ProvinceConfig config) => MapCoverage(
  config: config,
  bounds: GeoBounds.everywhere,
);

void main() {
  group('Propagación de validatesHitGeometry por MultiCoverageRepository', () {
    test('una fuente con true conserva true', () async {
      final repository = _repositoryFor(
        [_coverageFor(ProvinceConfig.cordoba)],
        defaultId: 'cordoba',
        validatesByCoverage: {'cordoba': true},
      );
      addTearDown(repository.close);

      final sources = await repository.getNativeMapSources();
      expect(sources, hasLength(1));
      expect(sources.single.validatesHitGeometry, isTrue);
    });

    test('una fuente con false sigue false', () async {
      final repository = _repositoryFor(
        [_coverageFor(ProvinceConfig.cordoba)],
        defaultId: 'cordoba',
        validatesByCoverage: {'cordoba': false},
      );
      addTearDown(repository.close);

      final sources = await repository.getNativeMapSources();
      expect(sources.single.validatesHitGeometry, isFalse);
    });

    test('el valor por defecto de una fuente nueva sigue siendo false', () async {
      final repository = _repositoryFor(
        [_coverageFor(ProvinceConfig.cordoba)],
        defaultId: 'cordoba',
        validatesByCoverage: const {},
      );
      addTearDown(repository.close);

      final sources = await repository.getNativeMapSources();
      expect(sources.single.validatesHitGeometry, isFalse);
    });

    test('varias coberturas: solo la marcada como true propaga true', () async {
      final repository = _repositoryFor(
        [
          _coverageFor(ProvinceConfig.buenosAires),
          _coverageFor(ProvinceConfig.cordoba),
          _coverageFor(ProvinceConfig.santaFe),
        ],
        defaultId: 'buenos_aires',
        validatesByCoverage: {'cordoba': true},
      );
      addTearDown(repository.close);

      final sources = await repository.getNativeMapSources();
      final byCoverage = {
        for (final source in sources) source.coverageId: source,
      };
      expect(byCoverage['cordoba']!.validatesHitGeometry, isTrue);
      expect(byCoverage['buenos_aires']!.validatesHitGeometry, isFalse);
      expect(byCoverage['santa_fe']!.validatesHitGeometry, isFalse);
    });

    test('la identidad y la ruta de la fuente no cambian', () async {
      final repository = _repositoryFor(
        [_coverageFor(ProvinceConfig.cordoba)],
        defaultId: 'cordoba',
        validatesByCoverage: {'cordoba': true},
      );
      addTearDown(repository.close);

      final source = (await repository.getNativeMapSources()).single;
      expect(source.coverageId, 'cordoba');
      expect(source.layerName, 'soil_polygons');
      expect(source.archivePath, 'cordoba.pmtiles');
      expect(source.defaultCoverage, isTrue);
      expect(source.id, 'soil-cordoba');
    });
  });
}
