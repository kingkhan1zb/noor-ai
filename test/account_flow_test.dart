import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:noor_ai/core/theme/app_theme.dart';
import 'package:noor_ai/data/repositories/study_repository_impl.dart';
import 'package:noor_ai/data/sources/auth_service.dart';
import 'package:noor_ai/data/sources/in_memory_study_data_source.dart';
import 'package:noor_ai/data/sources/preferences_store.dart';
import 'package:noor_ai/domain/entities/app_user.dart';
import 'package:noor_ai/presentation/app_gate.dart';
import 'package:noor_ai/presentation/screens/auth_screen.dart';
import 'package:noor_ai/presentation/screens/set_new_password_screen.dart';
import 'package:noor_ai/state/auth_controller.dart';

class FakeAuthGateway implements AuthGateway {
  FakeAuthGateway({this.user});

  NoorUser? user;
  int resetEmails = 0;
  String? updatedPassword;
  final StreamController<NoorUser?> _controller = StreamController<NoorUser?>.broadcast();

  void emit(NoorUser? next) => _controller.add(next);

  @override
  bool get isDemo => false;

  @override
  Stream<NoorUser?> authStateChanges() => _controller.stream;

  @override
  Future<AuthResult> signInAnonymously() async => AuthResult.signedIn(user!);

  @override
  Future<AuthResult> signInWithEmail(String email, String password) async =>
      AuthResult.signedIn(user!);

  @override
  Future<AuthResult> registerWithEmail(String email, String password) async =>
      AuthResult.signedIn(user!);

  @override
  Future<void> resendVerificationEmail(String email) async {}

  @override
  Future<void> sendPasswordReset(String email) async => resetEmails++;

  @override
  Future<void> updatePassword(String password) async => updatedPassword = password;

  @override
  Future<void> signOut() async {
    user = null;
    _controller.add(null);
  }
}

const _user = NoorUser(uid: 'user-1', email: 'reader@example.com', isDemo: false, isAnonymous: false);

Widget _gateApp(PreferencesStore preferences, AuthController auth) {
  return ChangeNotifierProvider<AuthController>.value(
    value: auth,
    child: MaterialApp(
      theme: buildTheme(Brightness.light),
      home: AppGate(preferences: preferences, splashDuration: Duration.zero),
    ),
  );
}

void main() {
  testWidgets('a recovery session prompts for a new password', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      PreferencesStore.onboardingKey: true,
      PreferencesStore.passwordRecoveryKey: true,
    });
    final preferences = await PreferencesStore.load();
    final gateway = FakeAuthGateway(user: _user);
    final auth = AuthController(gateway, preferences: preferences, onUserChanged: (_) async {});

    await tester.pumpWidget(_gateApp(preferences, auth));
    await auth.start();
    gateway.emit(_user);
    await tester.pumpAndSettle();

    expect(find.byType(SetNewPasswordScreen), findsOneWidget);
    expect(find.text('Choose a new password'), findsOneWidget);
  });

  testWidgets('updating the password clears the recovery flag', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      PreferencesStore.onboardingKey: true,
      PreferencesStore.passwordRecoveryKey: true,
    });
    final preferences = await PreferencesStore.load();
    final gateway = FakeAuthGateway(user: _user);
    final auth = AuthController(gateway, preferences: preferences, onUserChanged: (_) async {});

    expect(auth.recoveryPending, isTrue);
    final updated = await auth.updatePassword('new-secret');

    expect(updated, isTrue);
    expect(gateway.updatedPassword, 'new-secret');
    expect(auth.recoveryPending, isFalse);
    expect(preferences.passwordRecoveryPending, isFalse);
  });

  testWidgets('forgot password sends a reset link', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      PreferencesStore.onboardingKey: true,
    });
    final preferences = await PreferencesStore.load();
    final gateway = FakeAuthGateway();
    final auth = AuthController(gateway, preferences: preferences, onUserChanged: (_) async {});

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthController>.value(
        value: auth,
        child: MaterialApp(theme: buildTheme(Brightness.light), home: const AuthScreen()),
      ),
    );
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)),
      'reader@example.com',
    );
    await tester.tap(find.text('Send link'));
    await tester.pumpAndSettle();

    expect(gateway.resetEmails, 1);
    expect(auth.recoveryPending, isTrue);
    expect(auth.notice, contains('reader@example.com'));
  });

  test('repository exports every stored collection', () async {
    final repository = StudyRepositoryImpl(InMemoryStudyDataSource());
    await repository.hydrate('demo-user');
    final data = await repository.exportAll();

    expect(data.keys, containsAll(<String>['users', 'bookmarks', 'hifzPlans']));
    expect(data['users'], isNotEmpty);
  });
}
