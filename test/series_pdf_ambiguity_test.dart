import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suelosar/gis/gis_soil_series.dart';
import 'package:suelosar/gis/series_resolver.dart';
import 'package:suelosar/repositories/pdf_series_repository.dart';
import 'package:suelosar/screens/pdf_viewer_screen.dart';

/// Repository stub that answers with a fixed list of documents per series,
/// so the resolver's behavior with 0, 1 and 2 documents can be tested
/// without bundling files.
class _FakePdfRepository extends PdfSeriesRepository {
  _FakePdfRepository(this._documents);

  final Map<String, List<String>> _documents;

  @override
  Future<List<String>> findPdfsForSeries(String seriesName) async =>
      _documents[PdfSeriesRepository.normalizeName(seriesName)] ?? const [];
}

const _canadaSecaA = 'assets/pdfs/Cañada Seca.pdf';
const _canadaSecaB = 'assets/pdfs/Cañada_Seca.pdf';
const _canadaHonda = 'assets/pdfs/Cañada_Honda.pdf';

void main() {
  const series = GisSoilSeries(name: 'Cañada Seca', percentage: '60');

  test('a series with two documents exposes both and marks it ambiguous', () async {
    final resolver = BuenosAiresSeriesResolver(
      _FakePdfRepository({
        'canada_seca': [_canadaSecaA, _canadaSecaB],
      }),
    );

    final location = await resolver.resolve(series);

    expect(location, isNotNull);
    expect(location!.isAmbiguous, isTrue);
    expect(location.alternativeAssetPaths, [_canadaSecaA, _canadaSecaB]);
    // Nothing is discarded: both documents remain reachable.
    expect(location.alternativeAssetPaths.toSet().length, 2);
  });

  test('a series with one document is not ambiguous', () async {
    final resolver = BuenosAiresSeriesResolver(
      _FakePdfRepository({
        'canada_honda': [_canadaHonda],
      }),
    );

    final location = await resolver.resolve(
      const GisSoilSeries(name: 'Cañada Honda', percentage: '40'),
    );

    expect(location!.assetPath, _canadaHonda);
    expect(location.isAmbiguous, isFalse);
    expect(location.alternativeAssetPaths, isEmpty);
  });

  test('a series without documents resolves to null', () async {
    final resolver = BuenosAiresSeriesResolver(_FakePdfRepository({}));

    expect(
      await resolver.resolve(
        const GisSoilSeries(name: 'Serie inexistente', percentage: '10'),
      ),
      isNull,
    );
  });

  testWidgets('chooseSeriesPdf returns the document the user picks', (
    tester,
  ) async {
    String? chosen;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                chosen = await chooseSeriesPdf(
                  context,
                  seriesName: 'Cañada Seca',
                  assetPaths: const [_canadaSecaA, _canadaSecaB],
                );
              },
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    // Both file names are offered; neither is preselected.
    expect(find.text('Cañada Seca.pdf'), findsOneWidget);
    expect(find.text('Cañada_Seca.pdf'), findsOneWidget);

    await tester.tap(find.text('Cañada_Seca.pdf'));
    await tester.pumpAndSettle();

    expect(chosen, _canadaSecaB);
  });

  testWidgets('chooseSeriesPdf returns null when cancelled', (tester) async {
    String? chosen = 'sin-cambios';
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                chosen = await chooseSeriesPdf(
                  context,
                  seriesName: 'Cañada Seca',
                  assetPaths: const [_canadaSecaA, _canadaSecaB],
                );
              },
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(chosen, isNull);
  });
}
