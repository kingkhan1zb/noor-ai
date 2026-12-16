@Tags(<String>['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:noor_ai/core/l10n/noor_l10n.dart';
import 'package:noor_ai/core/theme/app_theme.dart';
import 'package:noor_ai/presentation/screens/onboarding_screen.dart';
import 'package:noor_ai/presentation/screens/splash_screen.dart';

/// Loads the bundled fonts so goldens render real text instead of the test
/// placeholder font.
Future<void> _loadFonts() async {
  const families = <String, List<String>>{
    'Lora': <String>['assets/fonts/Lora-Regular.ttf', 'assets/fonts/Lora-Bold.ttf'],
    'NunitoSans': <String>[
      'assets/fonts/NunitoSans-Regular.ttf',
      'assets/fonts/NunitoSans-Bold.ttf',
    ],
    'ReemKufi': <String>['assets/fonts/ReemKufi-Regular.ttf'],
    'AmiriQuran': <String>['assets/fonts/AmiriQuran-Regular.ttf'],
  };
  for (final entry in families.entries) {
    final loader = FontLoader(entry.key);
    for (final path in entry.value) {
      loader.addFont(rootBundle.load(path));
    }
    await loader.load();
  }
}

Widget _wrap(Widget child, Brightness brightness, {AppLanguage? language}) {
  final strings = NoorStrings(language ?? AppLanguage.english);
  return MaterialApp(
    theme: buildTheme(brightness),
    home: NoorLocalizations(
      strings: strings,
      child: Directionality(
        textDirection: strings.isRtl ? TextDirection.rtl : TextDirection.ltr,
        child: child,
      ),
    ),
  );
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('splash matches its golden in both themes', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    for (final entry in <String, Brightness>{
      'splash_light': Brightness.light,
      'splash_dark': Brightness.dark,
    }.entries) {
      await tester.pumpWidget(_wrap(const SplashScreen(), entry.value));
      await tester.pump(const Duration(seconds: 1));
      await expectLater(find.byType(SplashScreen), matchesGoldenFile('goldens/${entry.key}.png'));
    }
  });

  testWidgets('onboarding matches its golden in English and Urdu', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    for (final entry in <String, ({Brightness brightness, AppLanguage language})>{
      'onboarding_light': (brightness: Brightness.light, language: AppLanguage.english),
      'onboarding_dark': (brightness: Brightness.dark, language: AppLanguage.english),
      'onboarding_urdu': (brightness: Brightness.light, language: AppLanguage.urdu),
    }.entries) {
      await tester.pumpWidget(
        _wrap(
          OnboardingScreen(onComplete: () async {}),
          entry.value.brightness,
          language: entry.value.language,
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(find.byType(OnboardingScreen), matchesGoldenFile('goldens/${entry.key}.png'));
    }
  });
}
