import 'package:flutter_test/flutter_test.dart';
import 'package:suelosar/gis/map_coverage.dart';
import 'package:suelosar/gis/san_luis_pmtiles_delivery.dart';
import 'package:suelosar/gis/san_luis_province_config.dart';

void main() {
  group('MapCoverage con San Luis', () {
    test('1. San Luis aparece en MapCoverage.all', () {
      final ids = MapCoverage.all.map((coverage) => coverage.id).toList();
      expect(ids, contains('san_luis'));
      expect(MapCoverage.sanLuis.id, 'san_luis');
      expect(MapCoverage.all.last, same(MapCoverage.sanLuis));
    });

    test('2. Buenos Aires sigue siendo la cobertura predeterminada', () {
      // gis_map_screen.dart usa `_coverages.first` como predeterminada.
      expect(MapCoverage.all.first, same(MapCoverage.buenosAires));
      expect(MapCoverage.all.first.id, 'buenos_aires');
    });

    test('3. Buenos Aires conserva el límite sur previo de -41,05', () {
      expect(MapCoverage.buenosAires.bounds.minLatitude, -41.054502);
      expect(MapCoverage.buenosAires.bounds.maxLatitude, -33.270843);
      expect(MapCoverage.buenosAires.bounds.minLongitude, -63.457031);
      expect(MapCoverage.buenosAires.bounds.maxLongitude, -56.656494);
    });

    test(
      'San Luis usa los límites del encabezado PMTiles y su configuración',
      () {
        expect(
          MapCoverage.sanLuis.bounds.minLatitude,
          SanLuisProvince.minLatitude,
        );
        expect(
          MapCoverage.sanLuis.bounds.maxLongitude,
          SanLuisProvince.maxLongitude,
        );
        expect(MapCoverage.sanLuis.config, same(SanLuisProvince.config));
        // Sin entrega bajo demanda: se empaqueta como asset.
        expect(
          MapCoverage.sanLuis.onDemandDelivery,
          same(SanLuisPmtilesDelivery.instance),
        );
      },
    );

    test('las demás coberturas mantienen su orden y sus datos', () {
      expect(MapCoverage.all.map((c) => c.id).toList(), [
        'buenos_aires',
        'santa_fe',
        'cordoba',
        'san_luis',
      ]);
      expect(MapCoverage.santaFe.onDemandDelivery, isNotNull);
      expect(MapCoverage.cordoba.onDemandDelivery, isNotNull);
      expect(MapCoverage.buenosAires.onDemandDelivery, isNotNull);
    });
  });
}
