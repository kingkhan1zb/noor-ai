import 'package:flutter/foundation.dart';

import '../core/date_utils.dart';
import '../data/models/quran_models.dart';
import '../data/models/user_models.dart';
import '../domain/repositories/quran_repository.dart';
import '../domain/repositories/study_repository.dart';
import '../domain/services/revision_scheduler.dart';
import 'settings_controller.dart';

class StudyController extends ChangeNotifier {
  StudyController({
    required this.quran,
    required this.repository,
  });

  final QuranRepository quran;
  final StudyRepository repository;
  final RevisionScheduler _scheduler = const RevisionScheduler();

  bool _quranLoaded = false;
  String? _error;

  bool get quranLoaded => _quranLoaded;
  String? get error => _error;

  AppSettings get settings => repository.settings;
  List<Bookmark> get bookmarks => repository.bookmarks;
  Map<int, VerseNote> get verseNotes => repository.verseNotes;
  ReadingProgress? get lastRead => repository.lastRead;
  Map<String, TajweedProgress> get tajweed => repository.tajweedProgress;
  List<HifzPlan> get plans => repository.hifzPlans;
  List<MemorizedVerse> get memorizedVerses => repository.memorizedVerses;
  List<RevisionLog> get revisionLogs => repository.revisionLogs;
  String? get uid => repository.uid;

  Future<void> loadQuran() async {
    if (_quranLoaded) return;
    try {
      await quran.load();
      _quranLoaded = true;
    } on Object catch (error) {
      _error = error.toString();
    }
    notifyListeners();
  }

  Future<void> hydrate(String uid) async {
    try {
      await repository.hydrate(uid);
      _error = null;
    } on Object catch (error) {
      _error = 'Could not sync study data: $error';
    }
    notifyListeners();
  }

  /// Raw stored documents for a user-initiated backup.
  Future<Map<String, List<Map<String, dynamic>>>> exportData() => repository.exportAll();

  /// Restores a backup and re-hydrates the in-memory study state.
  Future<void> importData(Map<String, List<Map<String, dynamic>>> data) async {
    await repository.importAll(data);
    await hydrate(repository.uid);
  }

  bool isBookmarked(int globalNumber) =>
      bookmarks.any((bookmark) => bookmark.globalNumber == globalNumber);

  Future<void> toggleBookmark(Verse verse) async {
    await repository.toggleBookmark(verse);
    notifyListeners();
  }

  /// Distinct bookmark collection names, `General` first.
  List<String> get bookmarkCollections {
    final names = <String>{
      for (final bookmark in bookmarks)
        if (bookmark.collection.trim().isNotEmpty) bookmark.collection,
    }.toList()
      ..sort();
    names.remove(Bookmark.defaultCollection);
    return <String>[Bookmark.defaultCollection, ...names];
  }

  Bookmark? bookmarkFor(int globalNumber) =>
      bookmarks.where((bookmark) => bookmark.globalNumber == globalNumber).firstOrNull;

  Future<void> setBookmarkCollection(Verse verse, String collection) async {
    await repository.setBookmarkCollection(verse, collection);
    notifyListeners();
  }

  VerseNote? noteFor(int globalNumber) => verseNotes[globalNumber];

  Future<void> upsertVerseNote(VerseNote note) async {
    await repository.upsertVerseNote(note);
    notifyListeners();
  }

  Future<void> deleteVerseNote(int globalNumber) async {
    await repository.deleteVerseNote(globalNumber);
    notifyListeners();
  }

  Future<void> recordReading(Verse verse) async {
    await repository.recordReading(verse);
    notifyListeners();
  }

  Future<void> recordQuizAnswer(
    TajweedQuizQuestion question, {
    required String ruleId,
    required int selectedIndex,
  }) async {
    await repository.recordQuizAnswer(question, ruleId: ruleId, selectedIndex: selectedIndex);
    notifyListeners();
  }

  Future<void> createHifzPlan({
    required int surahNumber,
    required int startVerse,
    required int endVerse,
    required DateTime targetDate,
  }) async {
    final verses = quran
        .versesForSurah(surahNumber)
        .where((v) => v.numberInSurah >= startVerse && v.numberInSurah <= endVerse)
        .toList();
    await repository.createHifzPlan(
      surahNumber: surahNumber,
      startVerse: startVerse,
      endVerse: endVerse,
      targetDate: targetDate,
      verses: verses,
    );
    notifyListeners();
  }

  Future<void> setMemoryState(
    Verse verse, {
    required VerseMemoryState state,
    required String planId,
  }) async {
    await repository.setMemoryState(verse, state: state, planId: planId);
    notifyListeners();
  }

  Future<void> applyRevisionResult(
    MemorizedVerse verse, {
    required bool recalled,
    DateTime? now,
  }) async {
    await repository.applyRevisionResult(
      verse,
      recalled: recalled,
      now: now ?? DateTime.now(),
      intervals: settings.revisionIntervalDays,
    );
    notifyListeners();
  }

  Future<void> deleteHifzPlan(String planId) async {
    await repository.deleteHifzPlan(planId);
    notifyListeners();
  }

  List<MemorizedVerse> dueVerses({DateTime? now}) =>
      _scheduler.dailyQueue(memorizedVerses, now: now ?? DateTime.now(), intervals: settings.revisionIntervalDays);

  int get streak => _scheduler.streak(revisionLogs, DateTime.now());

  TajweedProgress? progressForRule(String ruleId) => repository.tajweedProgress[ruleId];

  // ── Reading goals, activity and Khatm ─────────────────────────────────────

  /// Total verses in the Qur'an, used as the Khatm denominator.
  static const int quranVerseCount = 6236;

  /// Verses read per day, keyed by `yyyy-MM-dd`.
  Map<String, int> get readingLog => repository.readingLog;

  int get dailyReadingGoal => settings.dailyReadingGoal;

  int get khatmTargetDays => settings.khatmTargetDays;

  int get todayVersesRead => readingLog[dayKey(DateTime.now())] ?? 0;

  double get dailyGoalProgress {
    final goal = dailyReadingGoal;
    if (goal <= 0) return 0;
    return (todayVersesRead / goal).clamp(0.0, 1.0).toDouble();
  }

  bool get dailyGoalMet => todayVersesRead >= dailyReadingGoal;

  int get totalVersesRead =>
      readingLog.values.fold<int>(0, (sum, verses) => sum + verses);

  /// 0..1 fraction of the Qur'an read.
  double get khatmProgress =>
      (totalVersesRead / quranVerseCount).clamp(0.0, 1.0).toDouble();

  double get khatmPercent => khatmProgress * 100;

  int get khatmRemainingVerses =>
      (quranVerseCount - totalVersesRead).clamp(0, quranVerseCount);

  /// Days needed to complete a Khatm at the current daily goal pace.
  int get estimatedDaysToKhatm {
    final goal = dailyReadingGoal;
    if (goal <= 0) return khatmRemainingVerses;
    return (khatmRemainingVerses / goal).ceil();
  }

  /// Consecutive days with reading activity, ending today (or yesterday when
  /// today has not been read yet).
  int get readingStreak {
    final days = <String>{
      for (final entry in readingLog.entries)
        if (entry.value > 0) entry.key,
    };
    if (days.isEmpty) return 0;
    var cursor = startOfDay(DateTime.now());
    if (!days.contains(dayKey(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    if (!days.contains(dayKey(cursor))) return 0;
    var count = 0;
    while (days.contains(dayKey(cursor))) {
      count++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return count;
  }

  /// Verses read on [day]; feeds the activity heatmap.
  int versesOn(DateTime day) => readingLog[dayKey(day)] ?? 0;

  /// The goal is persisted by [SettingsController]; this keeps the study view
  /// in sync after the change.
  Future<void> setDailyReadingGoal(int verses, SettingsController settingsController) async {
    await settingsController.setDailyReadingGoal(verses);
    notifyListeners();
  }

  Future<void> setKhatmTargetDays(int days, SettingsController settingsController) async {
    await settingsController.setKhatmTargetDays(days);
    notifyListeners();
  }
}
