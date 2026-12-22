import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suelosar/constants/asset_paths.dart';
import 'package:suelosar/gis/gis_repository.dart';
import 'package:suelosar/gis/gis_soil_series.dart';
import 'package:suelosar/gis/map_coverage.dart';
import 'package:suelosar/gis/multi_coverage_repository.dart';
import 'package:suelosar/gis/san_luis_province_config.dart';
import 'package:suelosar/gis/series_resolver.dart';
import 'package:suelosar/repositories/san_luis_series_repository.dart';

/// Integración de San Luis con el flujo GIS usando el asset real de
/// `rootBundle`. Ninguna prueba compila binarios ni ejecuta el mapa nativo:
/// la selección MapLibre sigue sin estar validada en la aplicación.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory support;

  setUp(() {
    support = Directory.systemTemp.createTempSync('san_luis_gis_');
  });

  tearDown(() {
    if (support.existsSync()) support.deleteSync(recursive: true);
  });

  Future<Directory> supportProvider() async => support;

  // Mismo expresión que usa gis_map_screen.dart al construir el repositorio.
  bool validatesFor(MapCoverage coverage) =>
      coverage.id == SanLuisProvince.id;

  group('San Luis en la pantalla GIS', () {
    test('1. San Luis está registrada y es reconocida por su id', () {
      expect(SanLuisProvince.id, 'san_luis');
      expect(
        MapCoverage.all.map((coverage) => coverage.id),
        contains(SanLuisProvince.id),
      );
    });

    test('2. el asset se materializa mediante rootBundle', () async {
      final available = await pmtilesAssetIsCachedLocally(
        assetPath: AssetPaths.sanLuisGisPmTiles,
        supportDirectoryProvider: supportProvider,
      );
      expect(available, isTrue);

      final materialized = File(
        '${support.path}${Platform.pathSeparator}suelosar_maps'
        '${Platform.pathSeparator}san_luis_soil_polygons-'
        '${File(AssetPaths.sanLuisGisPmTilesVersion).readAsStringSync().trim()}'
        '.pmtiles',
      );
      expect(materialized.existsSync(), isTrue);
    });

    test('3. el SHA-256 del archivo materializado coincide con el sidecar', () async {
      final expected = (await rootBundle.loadString(
        AssetPaths.sanLuisGisPmTilesVersion,
      )).trim();
      expect(expected, matches(RegExp(r'^[a-f0-9]{64}$')));

      final repository = PmTilesGisRepository.fromAsset(
        assetPath: AssetPaths.sanLuisGisPmTiles,
        versionAssetPath: AssetPaths.sanLuisGisPmTilesVersion,
        layerName: AssetPaths.gisLayerName,
        supportDirectoryProvider: supportProvider,
        validatesHitGeometry: true,
      );
      final sources = await repository.getNativeMapSources();
      final archive = File(sources.single.archivePath);

      expect(archive.existsSync(), isTrue);
      final digest = await sha256.bind(archive.openRead()).first;
      expect(digest.toString(), expected);
    });

    test('4. la fuente nativa de San Luis se inicializa con su capa y archivo', () async {
      final repository = PmTilesGisRepository.fromAsset(
        assetPath: AssetPaths.sanLuisGisPmTiles,
        versionAssetPath: AssetPaths.sanLuisGisPmTilesVersion,
        layerName: AssetPaths.gisLayerName,
        supportDirectoryProvider: supportProvider,
        validatesHitGeometry: true,
      );
      final sources = await repository.getNativeMapSources();

      expect(sources, hasLength(1));
      expect(sources.single.layerName, AssetPaths.gisLayerName);
      expect(sources.single.archivePath, endsWith('.pmtiles'));
    });

    test('5. validatesHitGeometry: true se conserva en todo el recorrido', () async {
      final repository = PmTilesGisRepository.fromAsset(
        assetPath: AssetPaths.sanLuisGisPmTiles,
        versionAssetPath: AssetPaths.sanLuisGisPmTilesVersion,
        layerName: AssetPaths.gisLayerName,
        supportDirectoryProvider: supportProvider,
        validatesHitGeometry: true,
      );
      final multi = MultiCoverageRepository(
        coverages: [MapCoverage.sanLuis],
        defaultCoverageId: SanLuisProvince.id,
        isCoverageAvailable: (_) async => true,
        repositoryBuilder: (_) => repository,
      );

      final sources = await multi.getNativeMapSources();

      expect(sources, hasLength(1));
      expect(sources.single.coverageId, SanLuisProvince.id);
      expect(sources.single.validatesHitGeometry, isTrue);
      expect(sources.single.defaultCoverage, isTrue);
    });
  });

  group('Provincias existentes sin cambio', () {
    test('6. solo San Luis activa validatesHitGeometry en la pantalla', () {
      expect(validatesFor(MapCoverage.sanLuis), isTrue);
      expect(validatesFor(MapCoverage.buenosAires), isFalse);
      expect(validatesFor(MapCoverage.cordoba), isFalse);
      expect(validatesFor(MapCoverage.santaFe), isFalse);
    });

    test('6b. un repositorio sin el flag no lo propaga (valor por defecto false)', () async {
      final repository = PmTilesGisRepository.fromAsset(
        assetPath: AssetPaths.sanLuisGisPmTiles,
        versionAssetPath: AssetPaths.sanLuisGisPmTilesVersion,
        layerName: AssetPaths.gisLayerName,
        supportDirectoryProvider: supportProvider,
      );
      final sources = await repository.getNativeMapSources();
      expect(sources.single.validatesHitGeometry, isFalse);
    });

    test('la configuración de San Luis no cambia la de Buenos Aires', () {
      expect(MapCoverage.all.first.id, 'buenos_aires');
      expect(
        MapCoverage.buenosAires.bounds.minLatitude,
        -41.054502,
      );
    });
  });

  group('Ausencia de series y PDF', () {
    test('8a. las propiedades de San Luis no producen series inventadas', () {
      final series = GisSoilSeries.fromProperties({
        'CLAVE': 'Arizona|211',
        'OBJECTID': 100211,
        'HOJA': 'Arizona',
        'SIMBC': 'LV3',
        'CAP_USO': 'VIIes',
      });
      expect(series, isEmpty);
    });

    test('8b. sin ID interno el resolutor de San Luis no ofrece PDF', () async {
      final resolver = SanLuisSeriesResolver(SanLuisSeriesRepository());
      final location = await resolver.resolve(
        GisSoilSeries.fromProperties({'SERIE1': 'Cualquiera'}).single,
      );
      expect(location, isNull);
    });
  });
}
