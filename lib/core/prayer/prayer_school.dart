/// The fiqh school selected by the reader.
///
/// Used by the Wudu and Namaz guide to show school-specific detail when it has
/// been reviewed. Stored locally under its own key (`noor_fiqh_school`), never
/// in the synced study settings, so no existing data format changes.
library;

import 'package:shared_preferences/shared_preferences.dart';

enum PrayerSchool { hanafi, shafi, maliki, hanbali, other }

extension PrayerSchoolInfo on PrayerSchool {
  /// Localisation key for the school's name.
  String get labelKey => 'school.$name';

  /// True for the four named schools (`other` has no specific detail).
  bool get isNamed => this != PrayerSchool.other;
}

/// Parses a stored or JSON value; unknown values become [PrayerSchool.other].
PrayerSchool prayerSchoolFrom(Object? value) => switch (value) {
      'hanafi' => PrayerSchool.hanafi,
      'shafi' => PrayerSchool.shafi,
      'maliki' => PrayerSchool.maliki,
      'hanbali' => PrayerSchool.hanbali,
      _ => PrayerSchool.other,
    };

/// SharedPreferences key for the selection.
const String prayerSchoolPrefsKey = 'noor_fiqh_school';

/// Reads the saved school, defaulting to `other` (never assumes a school).
Future<PrayerSchool> loadPrayerSchool() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return prayerSchoolFrom(prefs.getString(prayerSchoolPrefsKey));
  } catch (_) {
    return PrayerSchool.other;
  }
}

/// Saves the school; storage failures keep the session's choice only.
Future<bool> savePrayerSchool(PrayerSchool school) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return await prefs.setString(prayerSchoolPrefsKey, school.name);
  } catch (_) {
    return false;
  }
}
