import 'dart:async';

import '../../core/date_utils.dart';
import '../../data/models/quran_models.dart';
import '../../data/models/user_models.dart';
import '../../domain/repositories/study_repository.dart';
import '../../domain/services/revision_scheduler.dart';
import '../sources/study_remote_data_source.dart';

class StudyRepositoryImpl implements StudyRepository {
  StudyRepositoryImpl(this._source);

  final StudyRemoteDataSource _source;
  final RevisionScheduler _scheduler = const RevisionScheduler();

  String _uid = 'demo-user';
  AppSettings _settings = const AppSettings();
  final Map<int, Bookmark> _bookmarks = <int, Bookmark>{};
  final Map<int, VerseNote> _verseNotes = <int, VerseNote>{};
  ReadingProgress? _lastRead;
  final Map<String, int> _readingLog = <String, int>{};
  final Map<String, TajweedProgress> _tajweed = <String, TajweedProgress>{};
  final List<HifzPlan> _plans = <HifzPlan>[];
  final Map<int, MemorizedVerse> _memorized = <int, MemorizedVerse>{};
  final List<RevisionLog> _logs = <RevisionLog>[];
  final List<AiPlan> _aiPlans = <AiPlan>[];
  final List<QuizAttempt> _attempts = <QuizAttempt>[];

  @override
  String get uid => _uid;

  @override
  AppSettings get settings => _settings;

  @override
  List<Bookmark> get bookmarks => List.unmodifiable(_bookmarks.values.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt)));

  @override
  Map<int, VerseNote> get verseNotes => Map.unmodifiable(_verseNotes);

  @override
  ReadingProgress? get lastRead => _lastRead;

  @override
  Map<String, int> get readingLog => Map.unmodifiable(_readingLog);

  @override
  Map<String, TajweedProgress> get tajweedProgress => Map.unmodifiable(_tajweed);

  @override
  List<HifzPlan> get hifzPlans => List.unmodifiable(_plans);

  @override
  List<MemorizedVerse> get memorizedVerses =>
      List.unmodifiable(_memorized.values.toList()..sort((a, b) => a.nextReviewAt.compareTo(b.nextReviewAt)));

  @override
  List<RevisionLog> get revisionLogs => List.unmodifiable(_logs);

  @override
  List<AiPlan> get aiPlans =>
      List.unmodifiable(_aiPlans.toList()..sort((a, b) => b.generatedAt.compareTo(a.generatedAt)));

  @override
  List<QuizAttempt> get quizAttempts => List.unmodifiable(_attempts);

  @override
  Future<void> hydrate(String uid) async {
    _uid = uid;
    final data = await _source.loadAll(uid);
    final users = data['users'] ?? <Map<String, dynamic>>[];
    _settings = users.isEmpty
        ? AppSettings(uid: uid, createdAt: DateTime.now(), updatedAt: DateTime.now())
        : AppSettings.fromJson(users.first);
    if (users.isEmpty) {
      await _write('users', uid, _settings.copyWith(uid: uid).toJson());
    }

    _bookmarks
      ..clear()
      ..addEntries((data['bookmarks'] ?? const <Map<String, dynamic>>[])
          .map((json) => Bookmark.fromJson(json))
          .map((b) => MapEntry(b.globalNumber, b)));
    _verseNotes
      ..clear()
      ..addEntries((data['verseNotes'] ?? const <Map<String, dynamic>>[])
          .map((json) => VerseNote.fromJson(json))
          .where((note) => note.globalNumber > 0)
          .map((note) => MapEntry(note.globalNumber, note)));
    final reading = data['readingProgress'] ?? const <Map<String, dynamic>>[];
    _lastRead = reading.isEmpty ? null : ReadingProgress.fromJson(reading.first);
    _readingLog
      ..clear()
      ..addEntries((data['readingLog'] ?? const <Map<String, dynamic>>[])
          .map((json) => ReadingLogEntry.fromJson(json))
          .where((entry) => entry.date.isNotEmpty)
          .map((entry) => MapEntry(entry.date, entry.verses)));
    _tajweed
      ..clear()
      ..addEntries((data['tajweedProgress'] ?? const <Map<String, dynamic>>[])
          .map((json) => TajweedProgress.fromJson(json))
          .map((p) => MapEntry(p.ruleId, p)));
    _plans
      ..clear()
      ..addAll((data['hifzPlans'] ?? const <Map<String, dynamic>>[])
          .map((json) => HifzPlan.fromJson(json))
          .where((plan) => plan.active));
    _memorized
      ..clear()
      ..addEntries((data['memorizedVerses'] ?? const <Map<String, dynamic>>[])
          .map((json) => MemorizedVerse.fromJson(json))
          .map((v) => MapEntry(v.globalNumber, v)));
    _logs
      ..clear()
      ..addAll((data['revisionLogs'] ?? const <Map<String, dynamic>>[])
          .map((json) => RevisionLog.fromJson(json)));
    _aiPlans
      ..clear()
      ..addAll((data['aiPlans'] ?? const <Map<String, dynamic>>[])
          .map((json) => AiPlan.fromJson(json)));
    _attempts
      ..clear()
      ..addAll((data['quizzes'] ?? const <Map<String, dynamic>>[])
          .map((json) => QuizAttempt.fromJson(json)));
  }

  @override
  Future<Map<String, List<Map<String, dynamic>>>> exportAll() => _source.loadAll(_uid);

  @override
  Future<void> importAll(Map<String, List<Map<String, dynamic>>> data) async {
    final writes = <Future<void>>[];
    data.forEach((collection, documents) {
      for (final document in documents) {
        final id = document['id'];
        final docId = id is String && id.isNotEmpty ? id : _uid;
        // Bypass _write: a failed import must surface instead of being
        // silently kept in memory.
        writes.add(_source.upsert(collection: collection, docId: docId, data: document));
      }
    });
    await Future.wait(writes);
  }

  Future<void> _write(String collection, String docId, Map<String, dynamic> json) async {
    try {
      await _source.upsert(collection: collection, docId: docId, data: json);
    } on Object catch (_) {
      // The in-memory state remains authoritative for this session; Firestore's
      // own offline queue retries the write when connectivity returns.
    }
  }

  Future<void> _remove(String collection, String docId) async {
    try {
      await _source.remove(collection: collection, docId: docId);
    } on Object catch (_) {
      // See _write.
    }
  }

  @override
  Future<void> updateSettings(AppSettings settings) async {
    _settings = settings.copyWith(uid: _uid, updatedAt: DateTime.now());
    await _write('users', _uid, _settings.toJson());
  }

  @override
  Future<void> toggleBookmark(Verse verse) async {
    final id = Bookmark.docId(_uid, verse.globalNumber);
    final existing = _bookmarks.remove(verse.globalNumber);
    if (existing != null) {
      await _remove('bookmarks', id);
      return;
    }
    final bookmark = Bookmark(
      id: id,
      uid: _uid,
      surahNumber: verse.surahNumber,
      verseNumber: verse.numberInSurah,
      globalNumber: verse.globalNumber,
      createdAt: DateTime.now(),
    );
    _bookmarks[verse.globalNumber] = bookmark;
    await _write('bookmarks', id, bookmark.toJson());
  }

  @override
  Future<void> setBookmarkCollection(Verse verse, String collection) async {
    final name = collection.trim();
    final target = name.isEmpty ? Bookmark.defaultCollection : name;
    final id = Bookmark.docId(_uid, verse.globalNumber);
    final existing = _bookmarks[verse.globalNumber];
    final bookmark = existing == null
        ? Bookmark(
            id: id,
            uid: _uid,
            surahNumber: verse.surahNumber,
            verseNumber: verse.numberInSurah,
            globalNumber: verse.globalNumber,
            createdAt: DateTime.now(),
            collection: target,
          )
        : existing.copyWith(collection: target);
    _bookmarks[verse.globalNumber] = bookmark;
    await _write('bookmarks', id, bookmark.toJson());
  }

  @override
  Future<void> upsertVerseNote(VerseNote note) async {
    final saved = VerseNote(
      uid: _uid,
      globalNumber: note.globalNumber,
      surahNumber: note.surahNumber,
      verseNumber: note.verseNumber,
      note: note.note,
      color: note.color,
      updatedAt: DateTime.now(),
    );
    _verseNotes[saved.globalNumber] = saved;
    await _write('verseNotes', VerseNote.docId(saved.globalNumber), saved.toJson());
  }

  @override
  Future<void> deleteVerseNote(int globalNumber) async {
    _verseNotes.remove(globalNumber);
    await _remove('verseNotes', VerseNote.docId(globalNumber));
  }

  @override
  Future<void> recordReading(Verse verse) async {
    final now = DateTime.now();
    _lastRead = ReadingProgress(
      uid: _uid,
      surahNumber: verse.surahNumber,
      verseNumber: verse.numberInSurah,
      globalNumber: verse.globalNumber,
      updatedAt: now,
    );
    final date = dayKey(now);
    final verses = (_readingLog[date] ?? 0) + 1;
    _readingLog[date] = verses;
    final entry = ReadingLogEntry(uid: _uid, date: date, verses: verses, updatedAt: now);
    await Future.wait(<Future<void>>[
      _write('readingProgress', _uid, _lastRead!.toJson()),
      _write('readingLog', date, entry.toJson()),
    ]);
  }

  @override
  Future<void> recordQuizAnswer(
    TajweedQuizQuestion question, {
    required String ruleId,
    required int selectedIndex,
  }) async {
    final now = DateTime.now();
    final correct = selectedIndex == question.correctIndex;
    final previous = _tajweed[ruleId];
    final progress = TajweedProgress(
      id: TajweedProgress.docId(_uid, ruleId),
      uid: _uid,
      ruleId: ruleId,
      correctAnswers: (previous?.correctAnswers ?? 0) + (correct ? 1 : 0),
      attempts: (previous?.attempts ?? 0) + 1,
      lastReviewedAt: now,
    );
    _tajweed[ruleId] = progress;
    final attempt = QuizAttempt(
      id: '${_uid}_${ruleId}_${now.microsecondsSinceEpoch}',
      uid: _uid,
      ruleId: ruleId,
      questionId: question.id,
      selectedIndex: selectedIndex,
      correctIndex: question.correctIndex,
      answeredAt: now,
    );
    _attempts.add(attempt);
    await Future.wait(<Future<void>>[
      _write('tajweedProgress', progress.id, progress.toJson()),
      _write('quizzes', attempt.id, attempt.toJson()),
    ]);
  }

  @override
  Future<void> createHifzPlan({
    required int surahNumber,
    required int startVerse,
    required int endVerse,
    required DateTime targetDate,
    required List<Verse> verses,
  }) async {
    final now = DateTime.now();
    final plan = HifzPlan(
      id: '${_uid}_plan_${now.microsecondsSinceEpoch}',
      uid: _uid,
      surahNumber: surahNumber,
      startVerse: startVerse,
      endVerse: endVerse,
      targetDate: targetDate,
      createdAt: now,
    );
    _plans.add(plan);
    final writes = <Future<void>>[_write('hifzPlans', plan.id, plan.toJson())];
    for (final verse in verses) {
      final record = MemorizedVerse(
        id: MemorizedVerse.docId(_uid, verse.globalNumber),
        uid: _uid,
        surahNumber: surahNumber,
        verseNumber: verse.numberInSurah,
        globalNumber: verse.globalNumber,
        state: VerseMemoryState.memorized,
        lastReviewedAt: now,
        nextReviewAt: startOfDay(now),
        reviewCount: 0,
        planId: plan.id,
      );
      _memorized[verse.globalNumber] = record;
      writes.add(_write('memorizedVerses', record.id, record.toJson()));
    }
    await Future.wait(writes);
  }

  @override
  Future<void> setMemoryState(
    Verse verse, {
    required VerseMemoryState state,
    required String planId,
  }) async {
    final now = DateTime.now();
    final previous = _memorized[verse.globalNumber];
    final next = state == VerseMemoryState.memorized
        ? RevisionScheduler.nextDate(now, _settings.revisionIntervalDays.first)
        : startOfDay(now);
    final record = MemorizedVerse(
      id: MemorizedVerse.docId(_uid, verse.globalNumber),
      uid: _uid,
      surahNumber: verse.surahNumber,
      verseNumber: verse.numberInSurah,
      globalNumber: verse.globalNumber,
      state: state,
      lastReviewedAt: now,
      nextReviewAt: next,
      reviewCount: previous?.reviewCount ?? 0,
      planId: planId.isEmpty ? (previous?.planId ?? '') : planId,
    );
    _memorized[verse.globalNumber] = record;
    await _write('memorizedVerses', record.id, record.toJson());
  }

  @override
  Future<void> applyRevisionResult(
    MemorizedVerse verse, {
    required bool recalled,
    required DateTime now,
    required List<int> intervals,
  }) async {
    final outcome = _scheduler.apply(
      verse: verse,
      recalled: recalled,
      now: now,
      intervals: intervals,
    );
    final updated = verse.copyWith(
      state: outcome.state,
      lastReviewedAt: now,
      nextReviewAt: outcome.nextReviewAt,
      reviewCount: recalled ? verse.reviewCount + 1 : 0,
    );
    _memorized[verse.globalNumber] = updated;
    final log = RevisionLog(
      id: '${_uid}_log_${now.microsecondsSinceEpoch}',
      uid: _uid,
      globalNumber: verse.globalNumber,
      surahNumber: verse.surahNumber,
      verseNumber: verse.verseNumber,
      reviewedAt: now,
      recalled: recalled,
    );
    _logs.add(log);
    await Future.wait(<Future<void>>[
      _write('memorizedVerses', updated.id, updated.toJson()),
      _write('revisionLogs', log.id, log.toJson()),
    ]);
  }

  @override
  Future<void> saveAiPlan(AiPlan plan) async {
    final json = plan.toJson();
    json['uid'] = _uid;
    final stored = AiPlan.fromJson(json);
    final index = _aiPlans.indexWhere((p) => p.id == stored.id);
    if (index == -1) {
      _aiPlans.add(stored);
    } else {
      _aiPlans[index] = stored;
    }
    await _write('aiPlans', stored.id, stored.toJson());
  }

  @override
  Future<void> deleteHifzPlan(String planId) async {
    _plans.removeWhere((plan) => plan.id == planId);
    final removed = _memorized.values.where((verse) => verse.planId == planId).toList();
    for (final verse in removed) {
      _memorized.remove(verse.globalNumber);
      await _remove('memorizedVerses', verse.id);
    }
    await _remove('hifzPlans', planId);
  }
}
