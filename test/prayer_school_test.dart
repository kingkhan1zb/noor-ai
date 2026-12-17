import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/prayer/prayer_school.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('names parse and unknown values stay neutral', () {
    for (final school in PrayerSchool.values) {
      expect(prayerSchoolFrom(school.name), school);
    }
    expect(prayerSchoolFrom('bogus'), PrayerSchool.other);
    expect(prayerSchoolFrom(null), PrayerSchool.other);
    expect(PrayerSchool.hanafi.labelKey, 'school.hanafi');
    expect(PrayerSchool.other.isNamed, isFalse);
    expect(PrayerSchool.shafi.isNamed, isTrue);
  });

  test('the choice is stored locally and defaults to other', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    expect(await loadPrayerSchool(), PrayerSchool.other);
    expect(await savePrayerSchool(PrayerSchool.shafi), isTrue);
    expect(await loadPrayerSchool(), PrayerSchool.shafi);
  });
}
