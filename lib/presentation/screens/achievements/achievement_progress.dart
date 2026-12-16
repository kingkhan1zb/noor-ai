import '../../../state/study_controller.dart';
import 'achievement_rules.dart';

/// Maps live [StudyController] state onto the pure [AchievementStats] snapshot
/// used by the achievement rules, the badges screen and the progress card.
AchievementStats achievementStatsFor(StudyController study) => AchievementStats(
      bookmarks: study.bookmarks.length,
      // The reading streak (consecutive days with reading activity) is the
      // broadest daily habit, so badges reward it rather than the revision
      // streak shown on the metric card.
      streak: study.readingStreak,
      hifzPlans: study.plans.length,
      versesRead: study.totalVersesRead,
      khatmPercent: (study.khatmProgress * 100).floor(),
      // Every recorded Tajweed answer counts once, across all rules.
      quizAnswers: study.tajweed.values.fold<int>(
        0,
        (sum, progress) => sum + progress.attempts,
      ),
      memorizedVerses: study.memorizedVerses.length,
    );
