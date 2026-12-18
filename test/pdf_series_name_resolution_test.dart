import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:suelosar/repositories/pdf_series_repository.dart';

/// PDF filenames in assets/pdfs whose normalized key equals the series name.
List<String> pdfsForSeries(String series) {
  final key = PdfSeriesRepository.normalizeName(series);
  return Directory('assets/pdfs')
      .listSync()
      .whereType<File>()
      .map((file) => file.uri.pathSegments.last)
      .where(
        (name) =>
            name.toLowerCase().endsWith('.pdf') &&
            PdfSeriesRepository.normalizeName(name) == key,
      )
      .toList()
    ..sort();
}

void main() {
  test('corrected Cañada Honda name resolves to its single PDF', () {
    expect(pdfsForSeries('Cañada Honda'), ['Cañada_Honda.pdf']);
  });

  test('corrected Cañada Seca name matches two PDFs (ambiguity pending a decision)', () {
    // Both files describe the same series; the choice is documented in
    // validacion/comparacion_pdf_canada_seca.md and is NOT resolved here.
    expect(pdfsForSeries('Cañada Seca'), ['Cañada Seca.pdf', 'Cañada_Seca.pdf']);
  });

  test('the old mojibake name matches no PDF', () {
    expect(pdfsForSeries('CaÃ±ada Seca'), isEmpty);
  });

  test('C-115 RP (hyphen in the series name) resolves to C_115_RP.pdf', () {
    // Regression: the hyphen was not normalized, so the profile PDF present
    // in assets/pdfs was never offered for the series "C-115 RP".
    expect(pdfsForSeries('C-115 RP'), ['C_115_RP.pdf']);
    expect(
      PdfSeriesRepository.normalizeName('C-115 RP'),
      PdfSeriesRepository.normalizeName('C_115_RP.pdf'),
    );
  });
}
