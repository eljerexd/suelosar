import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:suelosar/constants/asset_paths.dart';
import 'package:suelosar/gis/engine/maplibre_reference_basemap.dart';
import 'package:suelosar/gis/san_luis_province_config.dart';

Map<String, dynamic> _load(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

void main() {
  final san = _load(AssetPaths.sanLuisAgronomicReferenceMap);
  final cordoba = _load(AssetPaths.cordobaAgronomicReferenceMap);
  final layers = san['layers'] as Map<String, dynamic>;

  Iterable<List<num>> allPoints() sync* {
    for (final key in [
      'provincialBoundaries',
      'departmentBoundaries',
      'majorRivers',
      'nationalRoads',
      'provincialRoads',
    ]) {
      for (final line in (layers[key] as List)) {
        for (final point in (line as List)) {
          yield (point as List).cast<num>();
        }
      }
    }
  }

  group('Mapa de referencia de San Luis', () {
    test('el asset existe y está registrado en la configuración', () {
      expect(
        File(AssetPaths.sanLuisAgronomicReferenceMap).existsSync(),
        isTrue,
      );
      expect(
        SanLuisProvince.config.referenceMapAsset,
        AssetPaths.sanLuisAgronomicReferenceMap,
      );
    });

    test('tiene el mismo esquema de nivel superior que Córdoba', () {
      final sanKeys = san.keys.toSet()..remove('localitySourceDate');
      expect(sanKeys, cordoba.keys.toSet());
      expect(san['schema'], cordoba['schema']);
      expect(san['crs'], cordoba['crs']);
      expect(san['projection'], cordoba['projection']);
    });

    test('tiene exactamente las mismas capas que Córdoba', () {
      final cordobaLayers = (cordoba['layers'] as Map<String, dynamic>).keys;
      expect(layers.keys.toSet(), cordobaLayers.toSet());
    });

    test('las claves de cada elemento coinciden con Córdoba', () {
      final cordobaLayers = cordoba['layers'] as Map<String, dynamic>;
      Map<String, dynamic> tertiaryOf(List<dynamic> cities) => cities
          .cast<Map<String, dynamic>>()
          .firstWhere((city) => city['importance'] == 'tertiary');
      expect(
        tertiaryOf(layers['majorCities'] as List).keys.toSet(),
        tertiaryOf(cordobaLayers['majorCities'] as List).keys.toSet(),
      );
      expect(
        (layers['departmentLabels'] as List).first.keys.toSet(),
        (cordobaLayers['departmentLabels'] as List).first.keys.toSet(),
      );
    });

    test('tiene los 9 departamentos y 91 localidades de San Luis', () {
      expect((layers['departmentLabels'] as List), hasLength(9));
      expect((layers['departmentBoundaries'] as List).isNotEmpty, isTrue);
      expect((layers['majorCities'] as List), hasLength(91));
    });

    test('cada límite departamental es un anillo cerrado', () {
      final rings = layers['departmentBoundaries'] as List;
      for (final ring in rings.cast<List<dynamic>>()) {
        expect(ring.length, greaterThan(3));
        expect(ring.first, ring.last);
      }
    });

    test('el motor nativo asigna los límites a San Luis', () {
      final converted = MapLibreReferenceBasemapData.fromAssetJson([
        MapEntry(AssetPaths.sanLuisAgronomicReferenceMap, jsonEncode(san)),
      ]);
      final features =
          (jsonDecode(converted.featureCollections['departmentBoundaries']!)
                  as Map)['features']
              as List;
      expect(features, isNotEmpty);
      for (final feature in features) {
        expect(feature['properties']['provinceId'], 'san_luis');
      }
      expect(
        MapLibreReferenceBasemapData.provinceIds,
        contains(SanLuisProvince.id),
      );
    });

    test('la visibilidad por zoom de las localidades coincide con Córdoba', () {
      final cities = (layers['majorCities'] as List)
          .cast<Map<String, dynamic>>();
      final tertiary = cities.where((c) => c['importance'] == 'tertiary');
      final quaternary = cities.where((c) => c['importance'] == 'quaternary');
      expect(tertiary, isNotEmpty);
      expect(quaternary, isNotEmpty);
      for (final city in tertiary) {
        expect(city['minZoom'], 9.5);
        expect(city['fadeInEndZoom'], 10.3);
      }
      for (final city in quaternary) {
        expect(city['minZoom'], 11.5);
        expect(city['fadeInEndZoom'], 12.3);
      }
      expect(cities.where((c) => c['importance'] == 'secondary'), isEmpty);
      final cordobaTertiary = (cordoba['layers']['majorCities'] as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((c) => c['importance'] == 'tertiary');
      expect(cordobaTertiary['minZoom'], tertiary.first['minZoom']);
      expect(cordobaTertiary['fadeInEndZoom'], tertiary.first['fadeInEndZoom']);
    });

    test('la capital es primaria y tiene el identificador oficial', () {
      final capital = (layers['majorCities'] as List)
          .cast<Map<String, dynamic>>()
          .singleWhere((city) => city['name'] == 'San Luis');
      expect(capital['importance'], 'primary');
      expect(capital['sourceId'], '74056150');
      expect(capital['provinceCode'], '74');
    });

    test('todas las coordenadas caen dentro de los límites de San Luis', () {
      var count = 0;
      for (final point in allPoints()) {
        final lon = point[0].toDouble();
        final lat = point[1].toDouble();
        expect(lon, inInclusiveRange(-67.7, -64.7));
        expect(lat, inInclusiveRange(-36.2, -31.7));
        count++;
      }
      expect(count, greaterThan(1000));
    });

    test('la caja declarada contiene a San Luis', () {
      final bbox = (san['bbox'] as List).cast<num>();
      expect(bbox[0], inInclusiveRange(-67.7, -64.7));
      expect(bbox[2], inInclusiveRange(-67.7, -64.7));
      expect(bbox[1], inInclusiveRange(-36.2, -31.7));
      expect(bbox[3], inInclusiveRange(-36.2, -31.7));
    });
  });
}
