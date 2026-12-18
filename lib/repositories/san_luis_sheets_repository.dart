import 'dart:convert';

import 'package:flutter/services.dart';

import '../constants/asset_paths.dart';

/// One Carta de Suelos sheet (hoja) of San Luis: its display name and the
/// physical page range inside the consolidated San Luis PDF.
class SanLuisSheetEntry {
  const SanLuisSheetEntry({
    required this.name,
    required this.startPage,
    required this.endPage,
  });

  final String name;
  final int startPage;
  final int endPage;
}

/// Resolves San Luis catalog entries against the single consolidated PDF
/// built from the six INTA hoja PDFs (see `assets/data/san_luis_series_index.json`).
///
/// San Luis has no series-level index: the GIS shapefile carries no series
/// names and the scanned sheet PDFs have no text layer, so each catalog
/// card is one hoja ("Carta de Suelos"), not one series. Names come from the
/// index file as written there; nothing is inferred.
class SanLuisSheetsRepository {
  SanLuisSheetsRepository({AssetBundle? assetBundle})
    : _assetBundle = assetBundle ?? rootBundle;

  final AssetBundle _assetBundle;

  static Future<_SanLuisIndex>? _indexFuture;

  /// Only for tests: drops the process-wide cache.
  static void resetCacheForTesting() => _indexFuture = null;

  /// Asset path of the consolidated San Luis PDF, as declared in the index.
  Future<String> get pdfAsset async => (await _loadIndex()).pdfAsset;

  /// All hojas, in index order.
  Future<List<SanLuisSheetEntry>> loadAllSheets() async =>
      (await _loadIndex()).entries;

  Future<_SanLuisIndex> _loadIndex() {
    return _indexFuture ??= _buildIndex();
  }

  Future<_SanLuisIndex> _buildIndex() async {
    final raw = await _assetBundle.loadString(AssetPaths.sanLuisSheetsIndex);
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final pdfAsset = json['pdfAsset'] as String;
    final entries = [
      for (final item in json['series'] as List)
        SanLuisSheetEntry(
          name: (item as Map)['name'] as String,
          startPage: item['startPage'] as int,
          endPage: item['endPage'] as int,
        ),
    ];
    return _SanLuisIndex(pdfAsset: pdfAsset, entries: entries);
  }
}

class _SanLuisIndex {
  const _SanLuisIndex({required this.pdfAsset, required this.entries});

  final String pdfAsset;
  final List<SanLuisSheetEntry> entries;
}
