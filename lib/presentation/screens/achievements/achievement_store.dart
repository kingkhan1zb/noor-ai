import 'package:shared_preferences/shared_preferences.dart';

/// Local persistence for already-earned achievement ids.
///
/// The study data itself lives in the backend; this store only remembers
/// which badges have already been celebrated so they are not celebrated
/// twice, and so the achievements screen can show them while offline.
class AchievementStore {
  AchievementStore(this._prefs);

  /// SharedPreferences key holding the earned badge ids.
  static const String earnedKey = 'noor_earned_achievements';

  /// Set once the store has been seeded, so pre-existing progress is never
  /// celebrated as "new" on the first launch after an update.
  static const String initializedKey = 'noor_achievements_initialized';

  final SharedPreferences _prefs;

  static Future<AchievementStore> load() async =>
      AchievementStore(await SharedPreferences.getInstance());

  /// Persisted badge ids, newest save wins.
  Set<String> get earned =>
      (_prefs.getStringList(earnedKey) ?? const <String>[]).toSet();

  bool get initialized => _prefs.getBool(initializedKey) ?? false;

  /// Persists [ids] (sorted for a stable on-disk order) and marks the store
  /// as seeded.
  Future<void> save(Set<String> ids) async {
    final sorted = ids.toList()..sort();
    await _prefs.setStringList(earnedKey, sorted);
    await _prefs.setBool(initializedKey, true);
  }
}
