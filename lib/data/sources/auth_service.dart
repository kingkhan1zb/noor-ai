import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/app_user.dart';

/// Outcome of a sign-in attempt.
///
/// Either a signed-in [user] is returned, or the account was created but the
/// email still needs verification before a session exists.
class AuthResult {
  const AuthResult.signedIn(this.user) : message = null;

  const AuthResult.pendingVerification(this.message) : user = null;

  final NoorUser? user;
  final String? message;
}

/// Swap-able identity boundary.
///
/// Implementations: Supabase (primary) and Firebase (legacy fallback).
abstract interface class AuthGateway {
  bool get isDemo;

  Stream<NoorUser?> authStateChanges();

  Future<AuthResult> signInAnonymously();

  Future<AuthResult> signInWithEmail(String email, String password);

  Future<AuthResult> registerWithEmail(String email, String password);

  /// Re-sends the sign-up verification email.
  Future<void> resendVerificationEmail(String email);

  /// Sends a password reset email.
  Future<void> sendPasswordReset(String email);

  /// Sets a new password for the signed-in user.
  Future<void> updatePassword(String password);

  Future<void> signOut();
}

/// Optional capability for auth backends that can turn an anonymous session
/// into a full email/password account without losing the user's data.
///
/// Kept separate from [AuthGateway] so backends without account linking
/// (Firebase legacy, demo) do not have to implement it.
abstract interface class AccountLinkingGateway {
  /// Links [email] and [password] to the signed-in anonymous user.
  ///
  /// The backend keeps the same user id, so everything stored for it stays
  /// attached. A confirmation email is sent to [email] before it becomes
  /// usable for signing in.
  Future<void> linkEmailPassword(String email, String password);
}

/// Optional capability for backends that can pass a CAPTCHA token to the
/// identity provider (Supabase supports hCaptcha/Turnstile).
///
/// Kept separate from [AuthGateway] so backends without CAPTCHA support
/// (Firebase legacy, demo) do not have to implement it. The token is obtained
/// by the UI, see `lib/presentation/screens/security/captcha_gate.dart`.
abstract interface class CaptchaAwareGateway {
  Future<AuthResult> signInWithEmailCaptcha(
    String email,
    String password,
    String? captchaToken,
  );

  Future<AuthResult> registerWithEmailCaptcha(
    String email,
    String password,
    String? captchaToken,
  );

  Future<void> sendPasswordResetCaptcha(String email, String? captchaToken);
}

/// One TOTP factor attached to the account.
class MfaFactor {
  const MfaFactor({required this.id, required this.verified, this.friendlyName});

  final String id;
  final bool verified;
  final String? friendlyName;
}

/// TOTP enrollment details: the secret to show and the `otpauth://` URI that
/// authenticator apps read from the QR code.
class MfaEnrollment {
  const MfaEnrollment({required this.factorId, required this.secret, required this.uri});

  final String factorId;
  final String secret;
  final String uri;
}

/// Optional capability: a TOTP second factor (authenticator apps).
///
/// The 6-digit code is the only value that ever leaves the device besides the
/// one-time challenge Supabase issues, so no secret is persisted locally.
abstract interface class MfaGateway {
  /// True when the session signed in with a password (aal1) but a verified
  /// factor exists, so a 6-digit code is still required (aal2).
  bool get mfaChallengeRequired;

  /// True when the account already has a verified TOTP factor.
  bool get mfaEnabled;

  Future<List<MfaFactor>> listTotpFactors();

  /// Starts an enrollment; the returned secret/URI is shown once.
  Future<MfaEnrollment> enrollTotp();

  /// Confirms a fresh enrollment with a code from the authenticator app.
  Future<void> verifyTotpEnrollment({required String factorId, required String code});

  /// Answers the pending aal2 challenge for the signed-in session.
  Future<void> verifyMfaCode(String code);

  /// Removes a factor. Supabase requires an aal2 session for a verified one.
  Future<void> unenrollTotp(String factorId);
}

NoorUser? _mapSupabaseUser(User? user) {
  if (user == null) return null;
  return NoorUser(
    uid: user.id,
    email: user.email ?? '',
    isDemo: false,
    isAnonymous: user.isAnonymous,
  );
}

/// Supabase Auth identity: email/password with email verification, plus
/// anonymous sessions for the "continue as guest" flow.
class SupabaseAuthService
    implements AuthGateway, AccountLinkingGateway, CaptchaAwareGateway, MfaGateway {
  SupabaseAuthService(this._client);

  final SupabaseClient _client;

  @override
  bool get isDemo => false;

  @override
  Stream<NoorUser?> authStateChanges() {
    // onAuthStateChange emits the current session as soon as it is listened to,
    // so a cold start with a stored session signs the user back in.
    return _client.auth.onAuthStateChange
        .map((state) => _mapSupabaseUser(state.session?.user));
  }

  @override
  Future<AuthResult> signInAnonymously() async {
    final response = await _client.auth.signInAnonymously();
    return AuthResult.signedIn(_mapSupabaseUser(response.user)!);
  }

  @override
  Future<AuthResult> signInWithEmail(String email, String password) =>
      signInWithEmailCaptcha(email, password, null);

  @override
  Future<AuthResult> signInWithEmailCaptcha(
    String email,
    String password,
    String? captchaToken,
  ) async {
    final response = await _client.auth.signInWithPassword(
      email: email,
      password: password,
      captchaToken: captchaToken,
    );
    return AuthResult.signedIn(_mapSupabaseUser(response.user)!);
  }

  /// Deep link the verification email returns to. Registered on Android
  /// (`AndroidManifest.xml`), iOS (`Info.plist`) and in Supabase's redirect
  /// allow list.
  static const String emailRedirectUrl = 'noorai://auth-callback';

  @override
  Future<AuthResult> registerWithEmail(String email, String password) =>
      registerWithEmailCaptcha(email, password, null);

  @override
  Future<AuthResult> registerWithEmailCaptcha(
    String email,
    String password,
    String? captchaToken,
  ) async {
    final response = await _client.auth.signUp(
      email: email,
      password: password,
      emailRedirectTo: emailRedirectUrl,
      captchaToken: captchaToken,
    );
    final user = response.user;
    if (response.session != null && user != null) {
      return AuthResult.signedIn(_mapSupabaseUser(user)!);
    }
    return const AuthResult.pendingVerification(
      'Account created. Check your inbox for the verification email, then sign in.',
    );
  }

  @override
  Future<void> resendVerificationEmail(String email) async {
    await _client.auth.resend(
      email: email,
      type: OtpType.signup,
      emailRedirectTo: emailRedirectUrl,
    );
  }

  @override
  Future<void> sendPasswordReset(String email) => sendPasswordResetCaptcha(email, null);

  @override
  Future<void> sendPasswordResetCaptcha(String email, String? captchaToken) =>
      _client.auth.resetPasswordForEmail(
        email,
        redirectTo: emailRedirectUrl,
        captchaToken: captchaToken,
      );

  @override
  Future<void> updatePassword(String password) =>
      _client.auth.updateUser(UserAttributes(password: password));

  @override
  Future<void> linkEmailPassword(String email, String password) async {
    final user = _client.auth.currentUser;
    if (user == null || !user.isAnonymous) {
      throw StateError('Only a guest session can be linked to an email account.');
    }
    // Supabase keeps the same user id, so all study data stays attached. The
    // address becomes usable after the confirmation email (sent through the
    // configured SMTP) is opened; the deep link returns to the app.
    await _client.auth.updateUser(
      UserAttributes(email: email, password: password),
      emailRedirectTo: emailRedirectUrl,
    );
  }

  // ── TOTP multi-factor authentication ─────────────────────────────────────

  @override
  bool get mfaChallengeRequired {
    final level = _client.auth.mfa.getAuthenticatorAssuranceLevel();
    return level.nextLevel == AuthenticatorAssuranceLevels.aal2 &&
        level.currentLevel != AuthenticatorAssuranceLevels.aal2;
  }

  @override
  bool get mfaEnabled {
    final factors = _client.auth.currentUser?.factors ?? const <Factor>[];
    return factors.any(
      (factor) => factor.factorType == FactorType.totp && factor.status == FactorStatus.verified,
    );
  }

  Factor? get _verifiedTotpFactor {
    final factors = _client.auth.currentUser?.factors ?? const <Factor>[];
    for (final factor in factors) {
      if (factor.factorType == FactorType.totp && factor.status == FactorStatus.verified) {
        return factor;
      }
    }
    return null;
  }

  @override
  Future<List<MfaFactor>> listTotpFactors() async {
    try {
      final response = await _client.auth.mfa.listFactors();
      return response.totp
          .map(
            (factor) => MfaFactor(
              id: factor.id,
              verified: factor.status == FactorStatus.verified,
              friendlyName: factor.friendlyName,
            ),
          )
          .toList(growable: false);
    } on Object {
      // Offline: fall back to the factors cached in the current session.
      final factors = _client.auth.currentUser?.factors ?? const <Factor>[];
      return factors
          .where((factor) => factor.factorType == FactorType.totp)
          .map(
            (factor) => MfaFactor(
              id: factor.id,
              verified: factor.status == FactorStatus.verified,
              friendlyName: factor.friendlyName,
            ),
          )
          .toList(growable: false);
    }
  }

  @override
  Future<MfaEnrollment> enrollTotp() async {
    final response = await _client.auth.mfa.enroll(
      factorType: FactorType.totp,
      friendlyName: 'Noor AI',
    );
    final totp = response.totp;
    if (totp == null) {
      throw StateError('The authenticator secret was not returned.');
    }
    return MfaEnrollment(factorId: response.id, secret: totp.secret, uri: totp.uri);
  }

  @override
  Future<void> verifyTotpEnrollment({required String factorId, required String code}) async {
    final challenge = await _client.auth.mfa.challenge(factorId: factorId);
    await _client.auth.mfa.verify(
      factorId: factorId,
      challengeId: challenge.id,
      code: code,
    );
  }

  @override
  Future<void> verifyMfaCode(String code) async {
    final factor = _verifiedTotpFactor;
    if (factor == null) {
      throw StateError('No verified authenticator app is set up for this account.');
    }
    final challenge = await _client.auth.mfa.challenge(factorId: factor.id);
    await _client.auth.mfa.verify(
      factorId: factor.id,
      challengeId: challenge.id,
      code: code,
    );
  }

  @override
  Future<void> unenrollTotp(String factorId) => _client.auth.mfa.unenroll(factorId);

  @override
  Future<void> signOut() => _client.auth.signOut();
}

/// Legacy Firebase identity, kept as a fallback when Supabase is not
/// configured. Pairs with `FirestoreStudyDataSource`.
class FirebaseAuthService implements AuthGateway {
  FirebaseAuthService(this._auth);

  final fb.FirebaseAuth _auth;

  @override
  bool get isDemo => false;

  @override
  Stream<NoorUser?> authStateChanges() => _auth.authStateChanges().map(_mapFirebaseUser);

  NoorUser? _mapFirebaseUser(fb.User? user) {
    if (user == null) return null;
    return NoorUser(
      uid: user.uid,
      email: user.email ?? '',
      isDemo: false,
      isAnonymous: user.isAnonymous,
    );
  }

  @override
  Future<AuthResult> signInAnonymously() async {
    final credential = await _auth.signInAnonymously();
    return AuthResult.signedIn(_mapFirebaseUser(credential.user)!);
  }

  @override
  Future<AuthResult> signInWithEmail(String email, String password) async {
    final credential = await _auth.signInWithEmailAndPassword(email: email, password: password);
    return AuthResult.signedIn(_mapFirebaseUser(credential.user)!);
  }

  @override
  Future<AuthResult> registerWithEmail(String email, String password) async {
    final credential = await _auth.createUserWithEmailAndPassword(email: email, password: password);
    return AuthResult.signedIn(_mapFirebaseUser(credential.user)!);
  }

  @override
  Future<void> resendVerificationEmail(String email) async {
    await _auth.currentUser?.sendEmailVerification();
  }

  @override
  Future<void> sendPasswordReset(String email) => _auth.sendPasswordResetEmail(email: email);

  @override
  Future<void> updatePassword(String password) async {
    final user = _auth.currentUser;
    if (user != null) await user.updatePassword(password);
  }

  @override
  Future<void> signOut() => _auth.signOut();
}

/// Offline demo identity used when no backend is configured.
class DemoAuthService implements AuthGateway {
  const DemoAuthService();

  static const NoorUser demoUser = NoorUser(
    uid: 'demo-user',
    email: '',
    isDemo: true,
    isAnonymous: true,
  );

  @override
  bool get isDemo => true;

  @override
  Stream<NoorUser?> authStateChanges() => Stream<NoorUser?>.value(demoUser);

  @override
  Future<AuthResult> signInAnonymously() async => const AuthResult.signedIn(demoUser);

  @override
  Future<AuthResult> signInWithEmail(String email, String password) async =>
      const AuthResult.signedIn(demoUser);

  @override
  Future<AuthResult> registerWithEmail(String email, String password) async =>
      const AuthResult.signedIn(demoUser);

  @override
  Future<void> resendVerificationEmail(String email) => Future<void>.value();

  @override
  Future<void> sendPasswordReset(String email) => Future<void>.value();

  @override
  Future<void> updatePassword(String password) => Future<void>.value();

  @override
  Future<void> signOut() => Future<void>.value();
}
