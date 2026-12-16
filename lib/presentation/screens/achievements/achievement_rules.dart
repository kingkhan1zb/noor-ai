/// Pure achievement rules for Noor AI.
///
/// This file deliberately imports nothing from Flutter (or the app's state
/// layer) so the rules can be unit-tested on their own: feed an
/// [AchievementStats] snapshot in, get the earned badge ids out.
///
/// Badge titles and descriptions are localised by the UI through the
/// `home.badge.<id>.name` / `home.badge.<id>.description` string keys.
library;

/// A tracked number that a badge can be earned from.
enum AchievementMeasure {
  bookmarks,
  streak,
  hifzPlans,
  versesRead,
  khatmPercent,
  quizAnswers,
  memorizedVerses,
}

/// A snapshot of the study numbers the achievement rules look at.
///
/// Built from [StudyController] by `achievement_progress.dart`; tests can
/// construct it directly.
class AchievementStats {
  const AchievementStats({
    this.bookmarks = 0,
    this.streak = 0,
    this.hifzPlans = 0,
    this.versesRead = 0,
    this.khatmPercent = 0,
    this.quizAnswers = 0,
    this.memorizedVerses = 0,
  });

  /// Saved bookmarks.
  final int bookmarks;

  /// Consecutive revision days (`StudyController.streak`).
  final int streak;

  /// Hifz plans created.
  final int hifzPlans;

  /// Verses read in total (`StudyController.totalVersesRead`).
  final int versesRead;

  /// Whole-percent Qur'an progress, 0..100.
  final int khatmPercent;

  /// Tajweed quiz answers recorded.
  final int quizAnswers;

  /// Verses currently memorised.
  final int memorizedVerses;

  /// The current value of [measure] in this snapshot.
  int valueFor(AchievementMeasure measure) => switch (measure) {
        AchievementMeasure.bookmarks => bookmarks,
        AchievementMeasure.streak => streak,
        AchievementMeasure.hifzPlans => hifzPlans,
        AchievementMeasure.versesRead => versesRead,
        AchievementMeasure.khatmPercent => khatmPercent,
        AchievementMeasure.quizAnswers => quizAnswers,
        AchievementMeasure.memorizedVerses => memorizedVerses,
      };
}

/// One badge: which number it watches and how much is needed.
class AchievementDefinition {
  const AchievementDefinition({
    required this.id,
    required this.measure,
    required this.target,
  });

  /// Stable id, also used as the SharedPreferences key fragment and the
  /// localisation key fragment.
  final String id;

  final AchievementMeasure measure;

  /// The value of [measure] at which the badge is earned.
  final int target;

  int value(AchievementStats stats) => stats.valueFor(measure);

  bool isEarned(AchievementStats stats) => value(stats) >= target;

  /// 0..1 progress towards the badge.
  double progress(AchievementStats stats) {
    if (target <= 0) return 1;
    return (value(stats) / target).clamp(0.0, 1.0).toDouble();
  }
}

/// Every badge in the app, in display order.
const List<AchievementDefinition> achievementCatalog = <AchievementDefinition>[
  AchievementDefinition(
    id: 'first_bookmark',
    measure: AchievementMeasure.bookmarks,
    target: 1,
  ),
  AchievementDefinition(
    id: 'first_hifz_plan',
    measure: AchievementMeasure.hifzPlans,
    target: 1,
  ),
  AchievementDefinition(
    id: 'first_memorized',
    measure: AchievementMeasure.memorizedVerses,
    target: 1,
  ),
  AchievementDefinition(
    id: 'streak_3',
    measure: AchievementMeasure.streak,
    target: 3,
  ),
  AchievementDefinition(
    id: 'streak_7',
    measure: AchievementMeasure.streak,
    target: 7,
  ),
  AchievementDefinition(
    id: 'streak_30',
    measure: AchievementMeasure.streak,
    target: 30,
  ),
  AchievementDefinition(
    id: 'verses_50',
    measure: AchievementMeasure.versesRead,
    target: 50,
  ),
  AchievementDefinition(
    id: 'verses_100',
    measure: AchievementMeasure.versesRead,
    target: 100,
  ),
  AchievementDefinition(
    id: 'verses_500',
    measure: AchievementMeasure.versesRead,
    target: 500,
  ),
  AchievementDefinition(
    id: 'khatm_25',
    measure: AchievementMeasure.khatmPercent,
    target: 25,
  ),
  AchievementDefinition(
    id: 'khatm_50',
    measure: AchievementMeasure.khatmPercent,
    target: 50,
  ),
  AchievementDefinition(
    id: 'khatm_75',
    measure: AchievementMeasure.khatmPercent,
    target: 75,
  ),
  AchievementDefinition(
    id: 'khatm_100',
    measure: AchievementMeasure.khatmPercent,
    target: 100,
  ),
  AchievementDefinition(
    id: 'quiz_10',
    measure: AchievementMeasure.quizAnswers,
    target: 10,
  ),
];

/// The badge with [id], or null when the id is unknown (for example a badge
/// removed in a later version but still persisted).
AchievementDefinition? achievementById(String id) {
  for (final achievement in achievementCatalog) {
    if (achievement.id == id) return achievement;
  }
  return null;
}

/// Every badge whose target is met by [stats].
Set<String> earnedAchievementIds(AchievementStats stats) => <String>{
      for (final achievement in achievementCatalog)
        if (achievement.isEarned(stats)) achievement.id,
    };

/// Badges earned by [stats] that are not in [known], in catalog order.
///
/// Used to celebrate only genuinely new badges and to seed the local store
/// silently on first run.
List<AchievementDefinition> newlyEarnedAchievements(
  Set<String> known,
  AchievementStats stats,
) =>
    <AchievementDefinition>[
      for (final achievement in achievementCatalog)
        if (!known.contains(achievement.id) && achievement.isEarned(stats)) achievement,
    ];
