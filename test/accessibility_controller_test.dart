import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/state/accessibility_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('defaults, clamping and persistence', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final controller = AccessibilityController();
    await controller.ready;
    expect(controller.textScale, 1.0);
    expect(controller.highContrast, isFalse);

    await controller.setTextScale(5);
    expect(controller.textScale, AccessibilityController.maxScale);
    await controller.setTextScale(0);
    expect(controller.textScale, AccessibilityController.minScale);

    await controller.setHighContrast(true);
    expect(controller.highContrast, isTrue);

    final restored = AccessibilityController();
    await restored.ready;
    expect(restored.textScale, AccessibilityController.minScale);
    expect(restored.highContrast, isTrue);
  });
}
