import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:noor_ai/core/theme/app_theme.dart';
import 'package:noor_ai/data/sources/auth_service.dart';
import 'package:noor_ai/data/sources/preferences_store.dart';
import 'package:noor_ai/presentation/app_gate.dart';
import 'package:noor_ai/state/auth_controller.dart';

Widget _app(PreferencesStore preferences, AuthController auth) {
  return ChangeNotifierProvider<AuthController>.value(
    value: auth,
    child: MaterialApp(
      theme: buildTheme(Brightness.light),
      home: AppGate(preferences: preferences, splashDuration: Duration.zero),
    ),
  );
}

void main() {
  testWidgets('onboarding shows on first run and finishes into auth', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final preferences = await PreferencesStore.load();
    final auth = AuthController(const DemoAuthService(), onUserChanged: (_) async {});

    await tester.pumpWidget(_app(preferences, auth));
    await tester.pumpAndSettle();

    expect(find.text('Read with presence'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Learn Tajweed'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Memorise & revise'), findsOneWidget);

    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();

    expect(preferences.onboardingComplete, isTrue);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('onboarding is skipped once the flag is stored', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{PreferencesStore.onboardingKey: true});
    final preferences = await PreferencesStore.load();
    final auth = AuthController(const DemoAuthService(), onUserChanged: (_) async {});

    await tester.pumpWidget(_app(preferences, auth));
    await tester.pumpAndSettle();

    expect(find.text('Read with presence'), findsNothing);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('auth screen switches between sign in and create account', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{PreferencesStore.onboardingKey: true});
    final preferences = await PreferencesStore.load();
    final auth = AuthController(const DemoAuthService(), onUserChanged: (_) async {});

    await tester.pumpWidget(_app(preferences, auth));
    await tester.pumpAndSettle();

    expect(find.text('Sign in'), findsWidgets);
    await tester.tap(find.text('Create account').first);
    await tester.pumpAndSettle();

    expect(find.text('Create your study account'), findsOneWidget);
    expect(find.text('Confirm password'), findsOneWidget);
  });
}
