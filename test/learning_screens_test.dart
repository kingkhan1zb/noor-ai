import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:noor_ai/presentation/screens/learning/baby_names_screen.dart';
import 'package:noor_ai/presentation/screens/learning/kids_games_screen.dart';
import 'package:noor_ai/presentation/screens/learning/learning_hub_screen.dart';
import 'package:noor_ai/presentation/screens/learning/quiz_screen.dart';

void main() {
  testWidgets('learning hub and its screens render', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});

    await tester.pumpWidget(const MaterialApp(home: LearningHubScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Learning & games'), findsOneWidget);
    expect(find.text('Levelled quiz'), findsOneWidget);
    expect(find.text('Kids games'), findsOneWidget);
    expect(find.text('Baby names'), findsOneWidget);

    await tester.pumpWidget(const MaterialApp(home: QuizScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Qur’an'), findsWidgets);
    expect(find.text('Level 1'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);

    await tester.pumpWidget(const MaterialApp(home: KidsGamesScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Match the letters'), findsOneWidget);
    expect(find.text('Dua memorisation'), findsOneWidget);

    await tester.pumpWidget(const MaterialApp(home: BabyNamesScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Islamic baby names'), findsOneWidget);
    expect(find.text('Search names'), findsOneWidget);
    expect(find.text('Aabad'), findsOneWidget);
  });
}
