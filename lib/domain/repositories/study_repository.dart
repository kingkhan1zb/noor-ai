import '../../data/models/quran_models.dart';
import '../../data/models/user_models.dart';

abstract interface class StudyRepository {
  String get uid;

  AppSettings get settings;

  List<Bookmark> get bookmarks;

  /// Notes and highlights keyed by global verse number.
  Map<int, VerseNote> get verseNotes;

  ReadingProgress? get lastRead;

  /// Verses read per calendar day, keyed by `yyyy-MM-dd`.
  Map<String, int> get readingLog;

  Map<String, TajweedProgress> get tajweedProgress;

  List<HifzPlan> get hifzPlans;

  List<MemorizedVerse> get memorizedVerses;

  List<RevisionLog> get revisionLogs;

  List<AiPlan> get aiPlans;

  List<QuizAttempt> get quizAttempts;

  Future<void> hydrate(String uid);

  /// Raw snapshot of every stored document, grouped by collection. Used for
  /// user-initiated backups.
  Future<Map<String, List<Map<String, dynamic>>>> exportAll();

  /// Upserts a backup snapshot produced by [exportAll].
  ///
  /// Documents are keyed by `doc['id']`, falling back to the current uid.
  /// In-memory state is not refreshed here: call [hydrate] afterwards.
  Future<void> importAll(Map<String, List<Map<String, dynamic>>> data);

  Future<void> updateSettings(AppSettings settings);

  Future<void> toggleBookmark(Verse verse);

  /// Creates (or moves) the bookmark on [verse] into [collection].
  Future<void> setBookmarkCollection(Verse verse, String collection);

  /// Creates or replaces the note stored for [note.globalNumber].
  Future<void> upsertVerseNote(VerseNote note);

  /// Removes the note (and highlight) stored for [globalNumber].
  Future<void> deleteVerseNote(int globalNumber);

  Future<void> recordReading(Verse verse);

  Future<void> recordQuizAnswer(
    TajweedQuizQuestion question, {
    required String ruleId,
    required int selectedIndex,
  });

  Future<void> createHifzPlan({
    required int surahNumber,
    required int startVerse,
    required int endVerse,
    required DateTime targetDate,
    required List<Verse> verses,
  });

  Future<void> setMemoryState(
    Verse verse, {
    required VerseMemoryState state,
    required String planId,
  });

  Future<void> applyRevisionResult(
    MemorizedVerse verse, {
    required bool recalled,
    required DateTime now,
    required List<int> intervals,
  });

  Future<void> saveAiPlan(AiPlan plan);

  Future<void> deleteHifzPlan(String planId);
}
