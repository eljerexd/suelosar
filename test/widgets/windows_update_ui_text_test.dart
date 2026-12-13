import 'package:flutter_test/flutter_test.dart';
import 'package:suelosar/widgets/windows_update_ui_text.dart';

void main() {
  test(
    'removes semantic versions, build metadata, and explicit build labels',
    () {
      expect(
        sanitizeWindowsUpdateUiText(
          'Nueva versión 1.8.2+27; build 28 y compilación número 29.',
        ),
        'Nueva versión esta versión; compilación actual y compilación actual.',
      );
    },
  );

  test('leaves ordinary progress numbers and text unchanged', () {
    expect(
      sanitizeWindowsUpdateUiText('Descarga: 63% (24,3 MB de 66,5 MB).'),
      'Descarga: 63% (24,3 MB de 66,5 MB).',
    );
  });
}
