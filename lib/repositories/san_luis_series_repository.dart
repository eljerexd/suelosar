import 'dart:convert';

import 'package:flutter/services.dart';

import '../constants/asset_paths.dart';

/// Una ficha de serie de San Luis dentro del PDF consolidado.
class SanLuisSeriesEntry {
  const SanLuisSeriesEntry({
    required this.id,
    required this.name,
    required this.symbol,
    required this.startPage,
    required this.endPage,
  });

  /// ID interno (`SL-01`…`SL-70`). El símbolo no es único.
  final String id;
  final String name;
  final String symbol;
  final int startPage;
  final int endPage;
}

/// Índice de las series de San Luis, resuelto siempre por ID interno.
class SanLuisSeriesRepository {
  SanLuisSeriesRepository({AssetBundle? assetBundle})
    : _assetBundle = assetBundle ?? rootBundle;

  final AssetBundle _assetBundle;
  Future<({String pdfAsset, Map<String, SanLuisSeriesEntry> series})>? _index;
  Future<bool>? _pdfBundled;

  Future<String> get pdfAsset async => (await _load()).pdfAsset;

  Future<SanLuisSeriesEntry?> findById(String id) async =>
      (await _load()).series[id];

  Future<List<SanLuisSeriesEntry>> loadAllSeries() async =>
      List<SanLuisSeriesEntry>.unmodifiable((await _load()).series.values);

  /// El PDF de fichas sigue en revisión y puede no estar en la aplicación.
  /// Sin él no se ofrece abrir ninguna ficha.
  Future<bool> isPdfBundled() => _pdfBundled ??= () async {
    final manifest = await AssetManifest.loadFromAssetBundle(_assetBundle);
    return manifest.listAssets().contains(await pdfAsset);
  }();

  Future<({String pdfAsset, Map<String, SanLuisSeriesEntry> series})> _load() =>
      _index ??= () async {
        final json =
            jsonDecode(
                  await _assetBundle.loadString(
                    AssetPaths.sanLuisSeriesCatalog,
                  ),
                )
                as Map<String, dynamic>;
        return (
          pdfAsset: json['pdfAsset'] as String,
          series: <String, SanLuisSeriesEntry>{
            for (final item in (json['series'] as Map<String, dynamic>).entries)
              item.key: SanLuisSeriesEntry(
                id: item.key,
                name: item.value['name'] as String,
                symbol: item.value['symbol'] as String,
                startPage: item.value['startPage'] as int,
                endPage: item.value['endPage'] as int,
              ),
          },
        );
      }();
}
