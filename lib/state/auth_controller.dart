import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/sources/auth_service.dart';
import '../data/sources/cloud_backup_service.dart';
import '../data/sources/preferences_store.dart';
import '../domain/entities/app_user.dart';

class AuthController extends ChangeNotifier {
  AuthController(this._service, {required this.onUserChanged, PreferencesStore? preferences})
      : _preferences = preferences,
        _recoveryPending = preferences?.passwordRecoveryPending ?? false;

  final AuthGateway _service;
  final Future<void> Function(String uid) onUserChanged;
  final PreferencesStore? _preferences;

  StreamSubscription<NoorUser?>? _subscription;
  NoorUser? _user;
  bool _busy = false;
  String? _error;
  String? _notice;
  String? _pendingEmail;
  bool _recoveryPending;
  bool _mfaPending = false;

  NoorUser? get user => _user;
  bool get busy => _busy;
  String? get error => _error;

  /// True after a password sign-in when the account has a verified second
  /// factor: the session exists but still needs the 6-digit code.
  bool get mfaPending => _mfaPending;

  /// True when the active backend supports TOTP two-factor authentication.
  bool get mfaSupported => _mfa != null;

  /// True when a verified authenticator app is attached to the account.
  bool get mfaEnabled => _mfa?.mfaEnabled ?? false;

  MfaGateway? get _mfa => _service is MfaGateway ? _service as MfaGateway : null;
  CaptchaAwareGateway? get _captcha =>
      _service is CaptchaAwareGateway ? _service as CaptchaAwareGateway : null;

  /// Non-error message, e.g. "check your inbox to verify the email".
  String? get notice => _notice;

  /// Email awaiting verification, when set a resend action is offered.
  String? get pendingEmail => _pendingEmail;

  /// True after a password reset email was requested; the next signed-in
  /// session is prompted to choose a new password.
  bool get recoveryPending => _recoveryPending;
  bool get isDemo => _user?.isDemo ?? _service.isDemo;

  /// True when the active backend can upgrade a guest session to an account.
  bool get canLinkAccount => _service is AccountLinkingGateway;

  Future<void> start() async {
    await _subscription?.cancel();
    _subscription = _service.authStateChanges().listen((user) {
      _user = user;
      _refreshMfaPending();
      if (user != null) {
        _notice = null;
        _pendingEmail = null;
      }
      notifyListeners();
      if (user != null) {
        unawaited(_afterUserChanged(user.uid));
      }
    });
  }

  /// Hydrates the study data, then runs the best-effort cloud backup.
  ///
  /// A backup failure is never surfaced as a sign-in error.
  Future<void> _afterUserChanged(String uid) async {
    try {
      await onUserChanged(uid);
    } on Object catch (error) {
      _error = error.toString();
      notifyListeners();
      return;
    }
    await CloudBackupService.autoBackupCurrentUser(appUid: uid);
  }

  Future<void> signInAnonymously() => _run(() => _service.signInAnonymously());

  Future<void> signIn(String email, String password, {String? captchaToken}) => _run(() {
        final captcha = _captcha;
        return captcha != null
            ? captcha.signInWithEmailCaptcha(email, password, captchaToken)
            : _service.signInWithEmail(email, password);
      });

  Future<void> register(String email, String password, {String? captchaToken}) {
    _pendingEmail = email;
    return _run(() {
      final captcha = _captcha;
      return captcha != null
          ? captcha.registerWithEmailCaptcha(email, password, captchaToken)
          : _service.registerWithEmail(email, password);
    });
  }

  Future<void> resendVerification() async {
    final email = _pendingEmail;
    if (email == null || _busy) return;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await _service.resendVerificationEmail(email);
      _notice = 'Verification email sent again to $email.';
    } on Object catch (error) {
      _error = error.toString();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> sendPasswordReset(String email, {String? captchaToken}) async {
    _busy = true;
    _error = null;
    _notice = null;
    notifyListeners();
    try {
      final captcha = _captcha;
      if (captcha != null) {
        await captcha.sendPasswordResetCaptcha(email, captchaToken);
      } else {
        await _service.sendPasswordReset(email);
      }
      _notice = 'Password reset link sent to $email.';
      _recoveryPending = true;
      await _preferences?.setPasswordRecoveryPending(true);
    } on Object catch (error) {
      _error = error.toString();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Returns true when the password was changed.
  Future<bool> updatePassword(String password) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await _service.updatePassword(password);
      await _clearRecovery();
      _notice = 'Password updated.';
      return true;
    } on Object catch (error) {
      _error = error.toString();
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> cancelRecovery() async {
    await _clearRecovery();
    notifyListeners();
  }

  /// Links an email and password to the current guest session.
  ///
  /// Returns true when the confirmation email was requested. The user id does
  /// not change, so the study data stays with the account.
  Future<bool> linkEmailPassword(String email, String password) async {
    final service = _service;
    if (service is! AccountLinkingGateway) {
      _error = 'Account linking is not available in this mode.';
      notifyListeners();
      return false;
    }
    _busy = true;
    _error = null;
    _notice = null;
    notifyListeners();
    try {
      await (service as AccountLinkingGateway).linkEmailPassword(email, password);
      _notice = 'Confirmation email sent to $email. Your progress stays with this account.';
      return true;
    } on Object catch (error) {
      _error = _friendlyLinkError(error);
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Turns backend errors into something a reader can act on.
  String _friendlyLinkError(Object error) {
    final text = error.toString().toLowerCase();
    if (text.contains('already') ||
        text.contains('exists') ||
        text.contains('registered')) {
      return 'That email is already linked to another account. Sign in with it instead.';
    }
    return error.toString();
  }

  Future<void> _clearRecovery() async {
    _recoveryPending = false;
    await _preferences?.setPasswordRecoveryPending(false);
  }

  void _refreshMfaPending() {
    _mfaPending = _user != null && (_mfa?.mfaChallengeRequired ?? false);
  }

  /// Answers the pending aal2 challenge after a password sign-in.
  Future<bool> verifyMfaCode(String code) async {
    final mfa = _mfa;
    if (mfa == null) {
      _error = 'Two-factor authentication is not available in this mode.';
      notifyListeners();
      return false;
    }
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await mfa.verifyMfaCode(code.trim());
      _mfaPending = false;
      _notice = 'Two-factor verification complete.';
      return true;
    } on Object catch (error) {
      _error = error.toString();
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<List<MfaFactor>> mfaFactors() async => _mfa?.listTotpFactors() ?? const <MfaFactor>[];

  /// Starts a TOTP enrollment. Returns null (and sets [error]) on failure.
  Future<MfaEnrollment?> enrollTotp() async {
    final mfa = _mfa;
    if (mfa == null) {
      _error = 'Two-factor authentication is not available in this mode.';
      notifyListeners();
      return null;
    }
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      return await mfa.enrollTotp();
    } on Object catch (error) {
      _error = error.toString();
      return null;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Confirms a fresh enrollment with a code from the authenticator app.
  Future<bool> confirmTotpEnrollment({required String factorId, required String code}) async {
    final mfa = _mfa;
    if (mfa == null) return false;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await mfa.verifyTotpEnrollment(factorId: factorId, code: code.trim());
      _mfaPending = false;
      _notice = 'Two-factor authentication enabled.';
      return true;
    } on Object catch (error) {
      _error = error.toString();
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Verifies a code and then removes the factor.
  Future<bool> disableMfa({required String factorId, required String code}) async {
    final mfa = _mfa;
    if (mfa == null) return false;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await mfa.verifyMfaCode(code.trim());
      await mfa.unenrollTotp(factorId);
      _mfaPending = false;
      _notice = 'Two-factor authentication disabled.';
      return true;
    } on Object catch (error) {
      _error = error.toString();
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    _busy = true;
    notifyListeners();
    try {
      await _service.signOut();
      _user = null;
      _mfaPending = false;
      await _clearRecovery();
    } on Object catch (error) {
      _error = error.toString();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> _run(Future<AuthResult> Function() action) async {
    _busy = true;
    _error = null;
    _notice = null;
    notifyListeners();
    try {
      final result = await action();
      final user = result.user;
      if (user != null) {
        _user = user;
        _refreshMfaPending();
      } else {
        _notice = result.message;
      }
    } on Object catch (error) {
      _error = error.toString();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
