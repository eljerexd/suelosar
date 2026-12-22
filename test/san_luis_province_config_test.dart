import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suelosar/constants/asset_paths.dart';
import 'package:suelosar/gis/gis_soil_series.dart';
import 'package:suelosar/gis/native_map_source.dart';
import 'package:suelosar/gis/san_luis_province_config.dart';
import 'package:suelosar/gis/series_resolver.dart';
import 'package:suelosar/repositories/san_luis_series_repository.dart';

void main() {
  group('Configuración aislada de San Luis (sin registrar)', () {
    test('identificador y rutas de activos coinciden con las constantes', () {
      expect(SanLuisProvince.id, 'san_luis');
      expect(SanLuisProvince.config.id, 'san_luis');
      expect(
        SanLuisProvince.config.pmtilesAsset,
        AssetPaths.sanLuisGisPmTiles,
      );
      expect(
        SanLuisProvince.config.pmtilesVersionAsset,
        AssetPaths.sanLuisGisPmTilesVersion,
      );
      expect(SanLuisProvince.config.pmtilesLayerName, 'soil_polygons');
    });

    test('el archivo PMTiles y su sidecar existen y el hash coincide', () {
      final archive = File(AssetPaths.sanLuisGisPmTiles);
      final sidecar = File(AssetPaths.sanLuisGisPmTilesVersion);
      expect(archive.existsSync(), isTrue);
      expect(sidecar.existsSync(), isTrue);
      final sidecarHash = sidecar.readAsStringSync().trim();
      expect(RegExp(r'^[a-f0-9]{64}$').hasMatch(sidecarHash), isTrue);
      final actual = sha256.convert(archive.readAsBytesSync()).toString();
      expect(actual, sidecarHash);
      expect(archive.lengthSync(), 13189246);
    });

    test('los límites cubren los siete puntos de prueba reales', () {
      const points = <(double, double)>[
        (-35.9400448608421, -65.7019517781164), // Arizona|211
        (-35.9097857038396, -65.5054436530938), // Arizona|280
        (-34.0496863682972, -65.6082683587989), // Buena Esperanza|1
        (-32.4934219209162, -65.9975806068072), // Concarán|1
        (-33.6244202384634, -66.7183748706937), // San Luis|1
        (-32.6804574397252, -66.432084554364), // Villa General Roca|248
        (-33.3029809272288, -65.8893767668208), // Villa Mercedes|282
      ];
      for (final (lat, lon) in points) {
        expect(
          lat >= SanLuisProvince.minLatitude &&
              lat <= SanLuisProvince.maxLatitude &&
              lon >= SanLuisProvince.minLongitude &&
              lon <= SanLuisProvince.maxLongitude,
          isTrue,
          reason: '$lat,$lon',
        );
      }
    });

    test('la configuración declara el tamaño de la descarga bajo demanda', () {
      expect(SanLuisProvince.config.pmtilesDownloadSizeBytes, 13189246);
      expect(SanLuisProvince.config.id, 'san_luis');
    });

    test('la atribución cita INTA y las Cartas de Suelos', () {
      final lines = SanLuisProvince.config.downloadMetadata.sourceLines;
      expect(
        lines.any((line) => line.contains('INTA') && line.contains('San Luis')),
        isTrue,
      );
      expect(lines.any((line) => line.contains('Cartas de Suelos')), isTrue);
    });

    test('sin ID interno el resolutor nunca ofrece un PDF', () async {
      final resolver = SanLuisSeriesResolver(SanLuisSeriesRepository());
      for (final name in ['Cañada Seca', 'Bz2', '']) {
        final location = await resolver.resolve(
          GisSoilSeries(name: name, percentage: ''),
        );
        expect(location, isNull, reason: name);
      }
    });

    test('la fuente nativa activa validatesHitGeometry solo para San Luis', () {
      final source = SanLuisProvince.nativeSource(
        archivePath: AssetPaths.sanLuisGisPmTiles,
      );
      expect(source.validatesHitGeometry, isTrue);
      expect(source.coverageId, 'san_luis');
      expect(source.defaultCoverage, isFalse);
      expect(source.layerName, 'soil_polygons');
    });

    test('las demás coberturas no usan el indicador de validación', () {
      // Sin cambios de comportamiento: el valor por defecto sigue siendo false.
      const plain = GisNativeMapSource(
        id: 'soil-other',
        coverageId: 'other',
        layerName: 'soil_polygons',
        archivePath: 'x.pmtiles',
      );
      expect(plain.validatesHitGeometry, isFalse);
    });
  });
}
