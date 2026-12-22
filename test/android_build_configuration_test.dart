import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Las compilaciones oficiales deben usar MapLibre. Sin el dart-define la app
/// cae en FlutterMap sin avisar, así que se comprueba cada entrada de build.
void main() {
  const define = '--dart-define=SUelosAR_MAPLIBRE_NATIVE=true';
  const disabled = 'SUelosAR_MAPLIBRE_NATIVE=false';

  // Ignora las líneas comentadas: una línea desactivada no cuenta.
  String code(String path) => File(path)
      .readAsLinesSync()
      .where(
        (line) => !RegExp(
          r'^\s*(#|//|::|rem\s)',
          caseSensitive: false,
        ).hasMatch(line),
      )
      .join('\n');

  test('official batch builds enable MapLibre and verify the artifact', () {
    const flavors = {
      'build_android.bat': '--flavor prod',
      'build_googleplay.bat': '--flavor prod',
      'build_windows.bat': 'flutter build windows',
    };
    for (final entry in flavors.entries) {
      final script = code(entry.key);
      expect(script, contains(entry.value), reason: entry.key);
      expect(script, contains(define), reason: entry.key);
      expect(script, isNot(contains(disabled)), reason: entry.key);
      expect(script, contains('verify_build_artifact.ps1'), reason: entry.key);
    }
  });

  test('release script enables MapLibre for every flavor, including beta', () {
    final script = code('scripts/build_android_release.ps1');

    expect(script, contains('[ValidateSet("prod", "beta")]'));
    // The define must be added unconditionally, not inside a flavor check.
    expect(
      script,
      contains(
        RegExp('^    \\\$flutterArguments \\+= "$define"', multiLine: true),
      ),
    );
    expect(script, isNot(contains(r'if ($Flavor -eq "prod")')));
    expect(script, isNot(contains(disabled)));
  });

  test(
    'every VS Code launch configuration with a map flavor uses MapLibre',
    () {
      final launch = code('.vscode/launch.json');
      final configurations = launch.split('"name":').skip(1).toList();
      final mapFlavor = RegExp(r'"--flavor",\s*"(prod|beta|web)"');

      expect(configurations.where(mapFlavor.hasMatch), isNotEmpty);
      for (final configuration in configurations.where(mapFlavor.hasMatch)) {
        expect(configuration, contains(define), reason: configuration);
      }
    },
  );

  test('Gradle requires true for Release and lets Debug/Profile opt out', () {
    final gradle = code('android/app/build.gradle.kts');

    expect(
      gradle,
      contains(
        'registerMapLibreCheck("checkMapLibreDefine", allowFalse = true)',
      ),
    );
    expect(
      gradle,
      contains(
        'registerMapLibreCheck("checkMapLibreDefineRelease", allowFalse = false)',
      ),
    );
    expect(gradle, contains('pre(Prod|Beta|Web)(Debug|Profile)Build'));
    expect(gradle, contains('pre(Prod|Beta|Web)ReleaseBuild'));
    expect(gradle, contains('dependsOn(checkMapLibreDefineRelease)'));
  });

  test('Windows runs the MapLibre define check before assembling', () {
    final cmake = code('windows/CMakeLists.txt');

    expect(cmake, contains('check_maplibre_define.cmake'));
    expect(
      cmake,
      contains('add_dependencies(flutter_assemble check_maplibre_define)'),
    );
  });
}
