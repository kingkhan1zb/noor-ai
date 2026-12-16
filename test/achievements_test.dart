import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/presentation/screens/achievements/achievement_rules.dart';
import 'package:noor_ai/presentation/screens/achievements/achievement_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('achievement rules', () {
    test('a fresh account has no badges', () {
      expect(earnedAchievementIds(const AchievementStats()), isEmpty);
    });

    test('thresholds unlock their badges and nothing beyond', () {
      const stats = AchievementStats(streak: 7, versesRead: 50);
      final earned = earnedAchievementIds(stats);
      expect(earned, containsAll(<String>['streak_3', 'streak_7', 'verses_50']));
      expect(earned, isNot(contains('streak_30')));
      expect(earned, isNot(contains('verses_100')));
    });

    test('khatm badges use whole percentages', () {
      final earned = earnedAchievementIds(const AchievementStats(khatmPercent: 50));
      expect(earned, containsAll(<String>['khatm_25', 'khatm_50']));
      expect(earned, isNot(contains('khatm_75')));
    });

    test('newly earned ignores badges already stored', () {
      final fresh = newlyEarnedAchievements(
        <String>{'khatm_25'},
        const AchievementStats(khatmPercent: 50),
      );
      expect(fresh.map((badge) => badge.id), <String>['khatm_50']);
    });

    test('progress is clamped between zero and one', () {
      final badge = achievementById('verses_100')!;
      expect(badge.progress(const AchievementStats()), 0);
      expect(badge.progress(const AchievementStats(versesRead: 50)), 0.5);
      expect(badge.progress(const AchievementStats(versesRead: 500)), 1);
    });
  });

  group('achievement store', () {
    test('persists earned ids and the seeded flag', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final store = await AchievementStore.load();
      expect(store.earned, isEmpty);
      expect(store.initialized, isFalse);

      await store.save(<String>{'verses_50', 'streak_3'});

      final reloaded = await AchievementStore.load();
      expect(reloaded.earned, <String>{'streak_3', 'verses_50'});
      expect(reloaded.initialized, isTrue);
    });
  });
}
