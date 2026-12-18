import 'package:flutter_test/flutter_test.dart';
import 'package:suelosar/models/soil_card.dart';
import 'package:suelosar/repositories/san_luis_sheets_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(SanLuisSheetsRepository.resetCacheForTesting);

  group('San Luis sheets catalog', () {
    test('el índice declara las seis hojas con rangos contiguos', () async {
      final entries = await SanLuisSheetsRepository().loadAllSheets();
      expect(entries.map((e) => e.name), [
        'Hoja Arizona',
        'Hoja Buena Esperanza',
        'Hoja Concarán',
        'Hoja Martín de Loyola y Varela',
        'Hoja Villa General Roca',
        'Hoja Villa Mercedes',
      ]);
      expect(entries.first.startPage, 1);
      for (var i = 1; i < entries.length; i++) {
        expect(entries[i].startPage, entries[i - 1].endPage + 1);
      }
      expect(entries.last.endPage, 751);
    });

    test('el PDF consolidado está declarado como asset', () async {
      expect(
        await SanLuisSheetsRepository().pdfAsset,
        'assets/pdfs_san_luis/san_luis_soil_sheets.pdf',
      );
    });

    test('cada hoja se convierte en una tarjeta de San Luis', () async {
      final repository = SanLuisSheetsRepository();
      final entries = await repository.loadAllSheets();
      final pdf = await repository.pdfAsset;
      final cards = [
        for (final entry in entries) SoilCard.sanLuis(entry, pdfAsset: pdf),
      ];
      expect(cards.every((c) => c.province == SoilCardProvince.sanLuis), isTrue);
      expect(
        cards.map((c) => c.favoriteIdentifier).toSet().length,
        cards.length,
        reason: 'los identificadores de favoritos no deben repetirse',
      );
      expect(
        cards.every(
          (c) => c.favoriteIdentifier.startsWith(
            SoilCard.sanLuisFavoriteIdentifierPrefix,
          ),
        ),
        isTrue,
      );
      expect(cards.first.location.assetPath, pdf);
      expect(cards.first.location.startPage, 1);
      expect(cards.first.location.endPage, 104);
    });
  });
}
