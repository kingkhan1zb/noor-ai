import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:noor_ai/presentation/screens/settings/accessibility_tile.dart';
import 'package:noor_ai/state/accessibility_controller.dart';

void main() {
  testWidgets('the tile changes text scale and high contrast', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final controller = AccessibilityController();
    await controller.ready;

    await tester.pumpWidget(
      ChangeNotifierProvider<AccessibilityController>.value(
        value: controller,
        child: const MaterialApp(home: Scaffold(body: AccessibilityTile())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Large text'), findsOneWidget);
    expect(find.text('High contrast'), findsOneWidget);

    await tester.tap(find.text('Large'));
    await tester.pumpAndSettle();
    expect(controller.textScale, 1.3);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(controller.highContrast, isTrue);
  });
}
