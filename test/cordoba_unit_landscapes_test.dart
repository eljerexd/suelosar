import 'package:flutter_test/flutter_test.dart';
import 'package:suelosar/gis/cordoba_feature_metadata_repository.dart';
import 'package:suelosar/gis/gis_feature.dart';

GisFeature _feature(Map<String, Object?> properties) => GisFeature(
  id: 'cordoba:test',
  geometry: const GisGeometry(type: 'Polygon', coordinates: <Object>[]),
  properties: properties,
  locality: '',
  soilMapId: 0,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('completa el paisaje con el texto de la hoja de la unidad', () async {
    final enriched = await CordobaFeatureMetadataRepository().enrichCardFeature(
      _feature({'OBJECTID': 893, 'SIMBC': 'Bag1'}),
    );

    expect(
      enriched.properties['PAISAJE'],
      endsWith('Fuente: Carta de Suelos, Hoja Alcira Gigena (INTA).'),
    );
  });

  test('conserva el paisaje que ya trae el mapa', () async {
    final enriched = await CordobaFeatureMetadataRepository().enrichCardFeature(
      _feature({'OBJECTID': 893, 'SIMBC': 'Bag1', 'PAISAJE': 'Sierras Chicas'}),
    );

    expect(enriched.properties['PAISAJE'], 'Sierras Chicas');
  });

  test('no asigna paisaje si el símbolo no coincide', () async {
    final enriched = await CordobaFeatureMetadataRepository().enrichCardFeature(
      _feature({'OBJECTID': 893, 'SIMBC': 'otro'}),
    );

    expect(enriched.properties['PAISAJE'], isNull);
  });
}
