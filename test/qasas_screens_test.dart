import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:noor_ai/core/qasas/qasas.dart';
import 'package:noor_ai/presentation/screens/qasas/qasas_screen.dart';
import 'package:noor_ai/presentation/screens/qasas/qasas_story_screen.dart';

void main() {
  testWidgets('timeline lists the prophets and the story screen switches mode', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final content = await QasasLibrary().load();

    await tester.pumpWidget(const MaterialApp(home: QasasScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Stories of the Prophets'), findsWidgets);
    expect(find.text('Adam'), findsOneWidget);
    expect(find.text('Nuh'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: QasasStoryScreen(story: content.prophetById('adam')!, content: content),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Content pending review'), findsWidgets);

    await tester.tap(find.text('Listen'));
    await tester.pumpAndSettle();
    expect(find.text('Narration pending review'), findsWidgets);
  });
}
