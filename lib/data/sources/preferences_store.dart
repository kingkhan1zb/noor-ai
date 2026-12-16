import 'package:shared_preferences/shared_preferences.dart';

/// Small wrapper around [SharedPreferences] for one-time app state such as the
/// onboarding flag and a pending password recovery.
class PreferencesStore {
  PreferencesStore(this._prefs);

  static const String onboardingKey = 'noor_onboarding_complete';
  static const String passwordRecoveryKey = 'noor_password_recovery_pending';
  static const String languageKey = 'noor_ui_language';
  static const String remindersKey = 'noor_revision_reminders';
  static const String reminderTimeKey = 'noor_revision_reminder_minutes';

  final SharedPreferences _prefs;

  static Future<PreferencesStore> load() async =>
      PreferencesStore(await SharedPreferences.getInstance());

  bool get onboardingComplete => _prefs.getBool(onboardingKey) ?? false;

  Future<void> markOnboardingComplete() => _prefs.setBool(onboardingKey, true);

  bool get passwordRecoveryPending => _prefs.getBool(passwordRecoveryKey) ?? false;

  Future<void> setPasswordRecoveryPending(bool pending) => pending
      ? _prefs.setBool(passwordRecoveryKey, true)
      : _prefs.remove(passwordRecoveryKey);

  String? get languageCode => _prefs.getString(languageKey);

  Future<void> setLanguageCode(String code) => _prefs.setString(languageKey, code);

  bool get remindersEnabled => _prefs.getBool(remindersKey) ?? false;

  Future<void> setRemindersEnabled(bool enabled) =>
      enabled ? _prefs.setBool(remindersKey, true) : _prefs.remove(remindersKey);

  /// Reminder time in minutes since midnight (defaults to 20:00).
  int get reminderMinutes => _prefs.getInt(reminderTimeKey) ?? 20 * 60;

  Future<void> setReminderMinutes(int minutes) => _prefs.setInt(reminderTimeKey, minutes);
}
