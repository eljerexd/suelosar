import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suelosar/constants/asset_paths.dart';
import 'package:suelosar/gis/gis_repository.dart';

/// Paquete de assets falso que cuenta qué claves se cargaron.
class _FakeBundle extends AssetBundle {
  _FakeBundle(this.assets);

  final Map<String, Uint8List> assets;
  final List<String> loadedKeys = [];

  @override
  Future<ByteData> load(String key) async {
    loadedKeys.add(key);
    final bytes = assets[key];
    if (bytes == null) {
      throw StateError('Asset not found: $key');
    }
    return ByteData.sublistView(bytes);
  }
}

String _sha(Uint8List bytes) => sha256.convert(bytes).toString();

void main() {
  const assetPath = AssetPaths.sanLuisGisPmTiles;
  const versionPath = AssetPaths.sanLuisGisPmTilesVersion;
  // Más de 127 bytes para que pase la comprobación de tamaño.
  final goodBytes = Uint8List.fromList(
    List<int>.generate(4096, (i) => (i * 31 + 7) & 0xff),
  );
  final goodHash = _sha(goodBytes);

  late Directory support;
  late Directory mapDir;

  setUp(() {
    support = Directory.systemTemp.createTempSync('san_luis_materialize_');
    mapDir = Directory('${support.path}${Platform.pathSeparator}suelosar_maps');
  });

  tearDown(() {
    if (support.existsSync()) support.deleteSync(recursive: true);
  });

  Future<Directory> supportProvider() async => support;

  _FakeBundle bundleWith({required String versionText}) => _FakeBundle({
    assetPath: goodBytes,
    versionPath: Uint8List.fromList(versionText.codeUnits),
  });

  File targetFor(String version) =>
      File('${mapDir.path}${Platform.pathSeparator}san_luis_soil_polygons-$version.pmtiles');

  group('Materialización de PMTiles incluidos', () {
    test('4. el asset de San Luis se materializa en almacenamiento local', () async {
      final bundle = bundleWith(versionText: goodHash);
      final file = await materializeBundledPmtilesAsset(
        assetBundle: bundle,
        assetPath: assetPath,
        versionAssetPath: versionPath,
        supportDirectoryProvider: supportProvider,
      );

      expect(file.existsSync(), isTrue);
      expect(file.path, targetFor(goodHash).path);
      expect(_sha(file.readAsBytesSync()), goodHash);
      expect(file.lengthSync(), goodBytes.length);
    });

    test('5. una copia válida existente no se vuelve a copiar', () async {
      mapDir.createSync(recursive: true);
      targetFor(goodHash).writeAsBytesSync(goodBytes);

      final bundle = bundleWith(versionText: goodHash);
      final file = await materializeBundledPmtilesAsset(
        assetBundle: bundle,
        assetPath: assetPath,
        versionAssetPath: versionPath,
        supportDirectoryProvider: supportProvider,
      );

      expect(file.path, targetFor(goodHash).path);
      // Solo se lee el sidecar de versión; el archivo PMTiles no se vuelve a cargar.
      expect(bundle.loadedKeys, [versionPath]);
    });

    test('6a. una copia con contenido incorrecto no se considera válida', () async {
      mapDir.createSync(recursive: true);
      // Mismo nombre y tamaño válido, pero contenido distinto del hash esperado.
      final wrong = Uint8List.fromList(List<int>.filled(4096, 0x41));
      targetFor(goodHash).writeAsBytesSync(wrong);

      final bundle = bundleWith(versionText: goodHash);
      final file = await materializeBundledPmtilesAsset(
        assetBundle: bundle,
        assetPath: assetPath,
        versionAssetPath: versionPath,
        supportDirectoryProvider: supportProvider,
      );

      // Se recopió desde el asset correcto: la copia incorrecta fue descartada.
      expect(bundle.loadedKeys, contains(assetPath));
      expect(_sha(file.readAsBytesSync()), goodHash);
    });

    test('6b. un asset cuyo contenido no coincide con su hash se rechaza', () async {
      final bundle = bundleWith(versionText: _sha(Uint8List.fromList([1, 2, 3])));

      await expectLater(
        materializeBundledPmtilesAsset(
          assetBundle: bundle,
          assetPath: assetPath,
          versionAssetPath: versionPath,
          supportDirectoryProvider: supportProvider,
        ),
        throwsA(isA<FormatException>()),
      );
      // Nada queda a medias en disco: ni destino ni temporal.
      final leftovers = mapDir.existsSync()
          ? mapDir.listSync().whereType<File>().toList()
          : <File>[];
      expect(leftovers, isEmpty);
    });

    test('6c. la disponibilidad no se concede si el hash no coincide', () async {
      final bundle = bundleWith(versionText: _sha(Uint8List.fromList([9, 9])));

      final available = await pmtilesAssetIsCachedLocally(
        assetPath: assetPath,
        supportDirectoryProvider: supportProvider,
        assetBundle: bundle,
      );
      expect(available, isFalse);
    });

    test('la disponibilidad solo se concede tras materializar y verificar', () async {
      final bundle = bundleWith(versionText: goodHash);

      final available = await pmtilesAssetIsCachedLocally(
        assetPath: assetPath,
        supportDirectoryProvider: supportProvider,
        assetBundle: bundle,
      );
      expect(available, isTrue);
      expect(targetFor(goodHash).existsSync(), isTrue);
    });

    test('el sidecar con formato inválido se rechaza', () async {
      final bundle = bundleWith(versionText: 'no-es-un-hash');

      await expectLater(
        materializeBundledPmtilesAsset(
          assetBundle: bundle,
          assetPath: assetPath,
          versionAssetPath: versionPath,
          supportDirectoryProvider: supportProvider,
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('Provincias existentes sin cambio de comportamiento', () {
    test('7a. Buenos Aires, Córdoba y Santa Fe no están en la lista de verificación', () {
      expect(integrityVerifiedAssets.keys, [AssetPaths.sanLuisGisPmTiles]);
      expect(
        integrityVerifiedAssets.containsKey(AssetPaths.cordobaGisPmTiles),
        isFalse,
      );
      expect(
        integrityVerifiedAssets.containsKey(AssetPaths.santaFeGisPmTiles),
        isFalse,
      );
    });

    test('7b. una copia de otra provincia se reutiliza por tamaño, como antes', () async {
      const otherAsset = AssetPaths.santaFeGisPmTiles;
      const otherVersion = AssetPaths.santaFeGisPmTilesVersion;
      // Mismo nombre esperado, sin hash real: el criterio histórico de tamaño la acepta.
      mapDir.createSync(recursive: true);
      final legacyHash = goodHash;
      File(
        '${mapDir.path}${Platform.pathSeparator}santa_fe_soil_polygons-$legacyHash.pmtiles',
      ).writeAsBytesSync(List<int>.filled(200, 0x42));

      final bundle = _FakeBundle({
        otherAsset: goodBytes,
        otherVersion: Uint8List.fromList(legacyHash.codeUnits),
      });
      final file = await materializeBundledPmtilesAsset(
        assetBundle: bundle,
        assetPath: otherAsset,
        versionAssetPath: otherVersion,
        supportDirectoryProvider: supportProvider,
      );

      expect(file.readAsBytesSync().length, 200);
      expect(bundle.loadedKeys, [otherVersion]);
    });
  });
}
