import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:suelosar/repositories/pdf_series_repository.dart';

/// Las 17 fichas de Patagones y Villarino elaboradas por SuelosAR.
const _series = [
  'Barga',
  'C-101 RP',
  'C-104 RP',
  'C-105 RP',
  'C-107 RP',
  'C-109 RP',
  'C-111 RP',
  'C-114 RP',
  'Cardenal Cagliero',
  'Complejo de suelos aluviales del arroyo Chasicó',
  'Emilio Lamarca',
  'La Erita',
  'Los Cuatro Hermanos',
  'Miguel Ángel',
  'Pradere',
  'Rancho Alegre',
  'Stroeder',
];

void main() {
  final pdfs = Directory('assets/pdfs')
      .listSync()
      .whereType<File>()
      .map((file) => file.uri.pathSegments.last)
      .toList();
  final catalog =
      (jsonDecode(File('assets/data/soil_maps.json').readAsStringSync())
              as List)
          .cast<Map<String, dynamic>>();

  test('cada serie resuelve a un único PDF catalogado', () {
    for (final series in _series) {
      final key = PdfSeriesRepository.normalizeName(series);
      final matches = pdfs
          .where((name) => PdfSeriesRepository.normalizeName(name) == key)
          .toList();
      expect(matches, hasLength(1), reason: series);
      expect(
        catalog.where((entry) => entry['pdf'] == matches.single),
        hasLength(1),
        reason: series,
      );
    }
  });

  test('la grafía sin acento de Miguel Ángel usa la misma ficha', () {
    expect(
      PdfSeriesRepository.normalizeName('Miguel Angel'),
      PdfSeriesRepository.normalizeName('Miguel_Angel.pdf'),
    );
  });

  test('el catálogo no repite identificadores', () {
    final ids = catalog.map((entry) => entry['id']).toList();
    expect(ids.toSet().length, ids.length);
  });
}
