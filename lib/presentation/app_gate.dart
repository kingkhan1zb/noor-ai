import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/sources/preferences_store.dart';
import '../state/auth_controller.dart';
import 'screens/auth_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/security/mfa_challenge_screen.dart';
import 'screens/set_new_password_screen.dart';
import 'screens/splash_screen.dart';
import 'shell.dart';

/// Decides what the app shows: splash, one-time onboarding, auth or the main
/// shell. Keeps first-run state in [PreferencesStore].
class AppGate extends StatefulWidget {
  const AppGate({super.key, required this.preferences, this.splashDuration = const Duration(milliseconds: 1400)});

  final PreferencesStore preferences;
  final Duration splashDuration;

  @override
  State<AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<AppGate> {
  bool _splashDone = false;
  late bool _onboardingDone = widget.preferences.onboardingComplete;

  @override
  void initState() {
    super.initState();
    _finishSplash();
  }

  Future<void> _finishSplash() async {
    await Future<void>.delayed(widget.splashDuration);
    if (mounted) setState(() => _splashDone = true);
  }

  Future<void> _completeOnboarding() async {
    await widget.preferences.markOnboardingComplete();
    if (mounted) setState(() => _onboardingDone = true);
  }

  @override
  Widget build(BuildContext context) {
    if (!_splashDone) return const SplashScreen();
    if (!_onboardingDone) return OnboardingScreen(onComplete: _completeOnboarding);
    final auth = context.watch<AuthController>();
    if (auth.user != null) {
      if (auth.recoveryPending) return const SetNewPasswordScreen();
      if (auth.mfaPending) return const MfaChallengeScreen();
      return const MainShell();
    }
    return const AuthScreen();
  }
}
