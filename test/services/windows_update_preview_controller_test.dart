import 'package:flutter_test/flutter_test.dart';
import 'package:suelosar/services/windows_update_indicator_controller.dart';
import 'package:suelosar/services/windows_update_preview_mode.dart';

void main() {
  test(
    'preview state is volatile and cannot run a real update check',
    () async {
      if (!updatePreviewModeEnabled) {
        expect(
          () => WindowsUpdateIndicatorController.forDevelopmentPreview(),
          throwsStateError,
        );
        return;
      }
      final controller =
          WindowsUpdateIndicatorController.forDevelopmentPreview();
      addTearDown(controller.dispose);

      await controller.initialize();

      expect(controller.isDevelopmentPreview, isTrue);
      expect(controller.state, WindowsUpdateIndicatorState.updateAvailable);
      expect(controller.latestAvailableRelease?.version.toString(), '1.8.0');
      expect(controller.lastStableRelease?.version.toString(), '1.8.0');
      expect(await controller.checkManually(), isNull);
      expect(controller.state, WindowsUpdateIndicatorState.updateAvailable);
    },
  );

  test('preview factory follows the explicit debug preview mode', () {
    if (updatePreviewModeEnabled) {
      expect(
        WindowsUpdateIndicatorController.forDevelopmentPreview,
        returnsNormally,
      );
    } else {
      expect(
        WindowsUpdateIndicatorController.forDevelopmentPreview,
        throwsStateError,
      );
    }
  });
}
