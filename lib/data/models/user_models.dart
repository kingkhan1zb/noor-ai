/// Typed Firestore models for every collection used by Noor AI.
library;

DateTime _date(dynamic value) => DateTime.tryParse(value as String? ?? '') ?? DateTime.now();
String _dateString(DateTime value) => value.toUtc().toIso8601String();

/// Reads an optional positive integer, falling back when the field is missing
/// (older documents) or invalid.
int _positiveInt(dynamic value, int fallback) {
  final parsed = (value as num?)?.toInt();
  return parsed == null || parsed <= 0 ? fallback : parsed;
}

class AppSettings {
  const AppSettings({
    this.uid = 'demo-user',
    this.displayName = 'Guest learner',
    this.themeMode = 'system',
    this.readerTheme = 'night',
    this.fontSize = 26,
    this.revisionIntervalDays = const <int>[1, 3, 7, 14, 30],
    this.dailyReadingGoal = 3,
    this.khatmTargetDays = 30,
    this.translationEdition = 'en.sahih',
    this.wordByWord = false,
    this.createdAt,
    this.updatedAt,
  });

  final String uid;
  final String displayName;
  final String themeMode;
  final String readerTheme;
  final double fontSize;
  final List<int> revisionIntervalDays;

  /// Verses the reader aims to read each day.
  final int dailyReadingGoal;

  /// Days the reader aims to take for one complete Khatm.
  final int khatmTargetDays;

  /// Selected translation edition id (`en.sahih`, `ur.jalandhry`, …).
  final String translationEdition;

  /// Whether the reader shows tappable word-by-word meanings.
  final bool wordByWord;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final rawIntervals = json['revisionIntervalDays'] as List<dynamic>? ?? const <int>[1, 3, 7, 14, 30];
    return AppSettings(
      uid: json['uid'] as String? ?? 'demo-user',
      displayName: json['displayName'] as String? ?? 'Guest learner',
      themeMode: json['themeMode'] as String? ?? 'system',
      readerTheme: json['readerTheme'] as String? ?? 'night',
      fontSize: (json['fontSize'] as num?)?.toDouble() ?? 26,
      revisionIntervalDays: rawIntervals.map((v) => (v as num).toInt()).toList(growable: false),
      // Older documents predate these fields; the defaults keep them readable.
      dailyReadingGoal: _positiveInt(json['dailyReadingGoal'], 3),
      khatmTargetDays: _positiveInt(json['khatmTargetDays'], 30),
      translationEdition: json['translationEdition'] as String? ?? 'en.sahih',
      wordByWord: json['wordByWord'] as bool? ?? false,
      createdAt: json['createdAt'] != null ? _date(json['createdAt']) : null,
      updatedAt: json['updatedAt'] != null ? _date(json['updatedAt']) : null,
    );
  }

  AppSettings copyWith({
    String? uid,
    String? displayName,
    String? themeMode,
    String? readerTheme,
    double? fontSize,
    List<int>? revisionIntervalDays,
    int? dailyReadingGoal,
    int? khatmTargetDays,
    String? translationEdition,
    bool? wordByWord,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return AppSettings(
      uid: uid ?? this.uid,
      displayName: displayName ?? this.displayName,
      themeMode: themeMode ?? this.themeMode,
      readerTheme: readerTheme ?? this.readerTheme,
      fontSize: fontSize ?? this.fontSize,
      revisionIntervalDays: revisionIntervalDays ?? this.revisionIntervalDays,
      dailyReadingGoal: dailyReadingGoal ?? this.dailyReadingGoal,
      khatmTargetDays: khatmTargetDays ?? this.khatmTargetDays,
      translationEdition: translationEdition ?? this.translationEdition,
      wordByWord: wordByWord ?? this.wordByWord,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'uid': uid,
        'displayName': displayName,
        'themeMode': themeMode,
        'readerTheme': readerTheme,
        'fontSize': fontSize,
        'revisionIntervalDays': revisionIntervalDays,
        'dailyReadingGoal': dailyReadingGoal,
        'khatmTargetDays': khatmTargetDays,
        'translationEdition': translationEdition,
        'wordByWord': wordByWord,
        'createdAt': _dateString(createdAt ?? DateTime.now()),
        'updatedAt': _dateString(updatedAt ?? DateTime.now()),
      };
}

/// One day of reading activity. Docs live in the `readingLog` collection with
/// the day (`yyyy-MM-dd`) as their id.
class ReadingLogEntry {
  const ReadingLogEntry({
    required this.uid,
    required this.date,
    required this.verses,
    required this.updatedAt,
  });

  final String uid;

  /// Calendar day key, `yyyy-MM-dd`.
  final String date;
  final int verses;
  final DateTime updatedAt;

  factory ReadingLogEntry.fromJson(Map<String, dynamic> json) {
    return ReadingLogEntry(
      uid: json['uid'] as String? ?? '',
      // Older/manual docs may carry the day only in their document id.
      date: json['date'] as String? ?? json['id'] as String? ?? '',
      verses: (json['verses'] as num?)?.toInt() ?? 0,
      updatedAt: _date(json['updatedAt']),
    );
  }

  Map<String, dynamic> toJson() => {
        'uid': uid,
        'date': date,
        'verses': verses,
        'updatedAt': _dateString(updatedAt),
      };
}

class Bookmark {
  const Bookmark({
    required this.id,
    required this.uid,
    required this.surahNumber,
    required this.verseNumber,
    required this.globalNumber,
    required this.createdAt,
    this.collection = defaultCollection,
  });

  /// Name of the collection bookmarks fall into when none was chosen.
  static const String defaultCollection = 'General';

  final String id;
  final String uid;
  final int surahNumber;
  final int verseNumber;
  final int globalNumber;
  final DateTime createdAt;

  /// Reader-defined grouping, e.g. `General`, `Hifz`, `Tajweed examples`.
  final String collection;

  static String docId(String uid, int globalNumber) => '${uid}_$globalNumber';

  Bookmark copyWith({
    String? collection,
    DateTime? createdAt,
  }) {
    return Bookmark(
      id: id,
      uid: uid,
      surahNumber: surahNumber,
      verseNumber: verseNumber,
      globalNumber: globalNumber,
      createdAt: createdAt ?? this.createdAt,
      collection: collection ?? this.collection,
    );
  }

  factory Bookmark.fromJson(Map<String, dynamic> json) {
    final collection = (json['collection'] as String?)?.trim() ?? '';
    return Bookmark(
      id: json['id'] as String? ?? '',
      uid: json['uid'] as String? ?? '',
      surahNumber: (json['surahNumber'] as num).toInt(),
      verseNumber: (json['verseNumber'] as num).toInt(),
      globalNumber: (json['globalNumber'] as num).toInt(),
      createdAt: _date(json['createdAt']),
      // Older documents predate collections.
      collection: collection.isEmpty ? defaultCollection : collection,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'uid': uid,
        'surahNumber': surahNumber,
        'verseNumber': verseNumber,
        'globalNumber': globalNumber,
        'createdAt': _dateString(createdAt),
        'collection': collection,
      };
}

/// Highlight colour of a verse note, stored as [id] in the database.
enum NoteColor {
  gold('gold'),
  emerald('emerald'),
  lapis('lapis'),
  rose('rose');

  const NoteColor(this.id);

  final String id;

  static NoteColor fromId(String? id) =>
      values.firstWhere((color) => color.id == id, orElse: () => NoteColor.gold);
}

/// A private note (with a highlight colour) on one verse.
///
/// Docs live in the `verseNotes` collection with the global verse number as
/// their id, so each verse keeps at most one note per user.
class VerseNote {
  const VerseNote({
    required this.uid,
    required this.globalNumber,
    required this.surahNumber,
    required this.verseNumber,
    required this.note,
    required this.color,
    required this.updatedAt,
  });

  final String uid;
  final int globalNumber;
  final int surahNumber;
  final int verseNumber;

  /// Free-form note body; may be empty when the verse is only highlighted.
  final String note;
  final NoteColor color;
  final DateTime updatedAt;

  static String docId(int globalNumber) => '$globalNumber';

  bool get isHighlightOnly => note.trim().isEmpty;

  VerseNote copyWith({
    String? note,
    NoteColor? color,
    DateTime? updatedAt,
  }) {
    return VerseNote(
      uid: uid,
      globalNumber: globalNumber,
      surahNumber: surahNumber,
      verseNumber: verseNumber,
      note: note ?? this.note,
      color: color ?? this.color,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory VerseNote.fromJson(Map<String, dynamic> json) {
    return VerseNote(
      uid: json['uid'] as String? ?? '',
      globalNumber: (json['globalNumber'] as num?)?.toInt() ?? 0,
      surahNumber: (json['surahNumber'] as num?)?.toInt() ?? 1,
      verseNumber: (json['verseNumber'] as num?)?.toInt() ?? 1,
      note: json['note'] as String? ?? '',
      color: NoteColor.fromId(json['color'] as String?),
      updatedAt: _date(json['updatedAt']),
    );
  }

  Map<String, dynamic> toJson() => {
        'uid': uid,
        'globalNumber': globalNumber,
        'surahNumber': surahNumber,
        'verseNumber': verseNumber,
        'note': note,
        'color': color.id,
        'updatedAt': _dateString(updatedAt),
      };
}

class ReadingProgress {
  const ReadingProgress({
    required this.uid,
    required this.surahNumber,
    required this.verseNumber,
    required this.globalNumber,
    required this.updatedAt,
  });

  final String uid;
  final int surahNumber;
  final int verseNumber;
  final int globalNumber;
  final DateTime updatedAt;

  factory ReadingProgress.fromJson(Map<String, dynamic> json) {
    return ReadingProgress(
      uid: json['uid'] as String? ?? '',
      surahNumber: (json['surahNumber'] as num?)?.toInt() ?? 1,
      verseNumber: (json['verseNumber'] as num?)?.toInt() ?? 1,
      globalNumber: (json['globalNumber'] as num?)?.toInt() ?? 1,
      updatedAt: _date(json['updatedAt']),
    );
  }

  Map<String, dynamic> toJson() => {
        'uid': uid,
        'surahNumber': surahNumber,
        'verseNumber': verseNumber,
        'globalNumber': globalNumber,
        'updatedAt': _dateString(updatedAt),
      };
}

class TajweedProgress {
  const TajweedProgress({
    required this.id,
    required this.uid,
    required this.ruleId,
    required this.correctAnswers,
    required this.attempts,
    required this.lastReviewedAt,
  });

  final String id;
  final String uid;
  final String ruleId;
  final int correctAnswers;
  final int attempts;
  final DateTime lastReviewedAt;

  static String docId(String uid, String ruleId) => '${uid}_$ruleId';

  double get accuracy => attempts == 0 ? 0 : correctAnswers / attempts;

  factory TajweedProgress.fromJson(Map<String, dynamic> json) {
    return TajweedProgress(
      id: json['id'] as String? ?? '',
      uid: json['uid'] as String? ?? '',
      ruleId: json['ruleId'] as String? ?? '',
      correctAnswers: (json['correctAnswers'] as num?)?.toInt() ?? 0,
      attempts: (json['attempts'] as num?)?.toInt() ?? 0,
      lastReviewedAt: _date(json['lastReviewedAt']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'uid': uid,
        'ruleId': ruleId,
        'correctAnswers': correctAnswers,
        'attempts': attempts,
        'lastReviewedAt': _dateString(lastReviewedAt),
      };
}

class HifzPlan {
  const HifzPlan({
    required this.id,
    required this.uid,
    required this.surahNumber,
    required this.startVerse,
    required this.endVerse,
    required this.targetDate,
    required this.createdAt,
    this.active = true,
  });

  final String id;
  final String uid;
  final int surahNumber;
  final int startVerse;
  final int endVerse;
  final DateTime targetDate;
  final DateTime createdAt;
  final bool active;

  factory HifzPlan.fromJson(Map<String, dynamic> json) {
    return HifzPlan(
      id: json['id'] as String? ?? '',
      uid: json['uid'] as String? ?? '',
      surahNumber: (json['surahNumber'] as num).toInt(),
      startVerse: (json['startVerse'] as num).toInt(),
      endVerse: (json['endVerse'] as num).toInt(),
      targetDate: _date(json['targetDate']),
      createdAt: _date(json['createdAt']),
      active: json['active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'uid': uid,
        'surahNumber': surahNumber,
        'startVerse': startVerse,
        'endVerse': endVerse,
        'targetDate': _dateString(targetDate),
        'createdAt': _dateString(createdAt),
        'active': active,
      };
}

enum VerseMemoryState { memorized, needsReview }

class MemorizedVerse {
  const MemorizedVerse({
    required this.id,
    required this.uid,
    required this.surahNumber,
    required this.verseNumber,
    required this.globalNumber,
    required this.state,
    required this.lastReviewedAt,
    required this.nextReviewAt,
    required this.reviewCount,
    required this.planId,
  });

  final String id;
  final String uid;
  final int surahNumber;
  final int verseNumber;
  final int globalNumber;
  final VerseMemoryState state;
  final DateTime lastReviewedAt;
  final DateTime nextReviewAt;
  final int reviewCount;
  final String planId;

  static String docId(String uid, int globalNumber) => '${uid}_$globalNumber';

  String get stateLabel =>
      state == VerseMemoryState.memorized ? 'Memorized' : 'Needs review';

  MemorizedVerse copyWith({
    VerseMemoryState? state,
    DateTime? lastReviewedAt,
    DateTime? nextReviewAt,
    int? reviewCount,
    String? planId,
  }) {
    return MemorizedVerse(
      id: id,
      uid: uid,
      surahNumber: surahNumber,
      verseNumber: verseNumber,
      globalNumber: globalNumber,
      state: state ?? this.state,
      lastReviewedAt: lastReviewedAt ?? this.lastReviewedAt,
      nextReviewAt: nextReviewAt ?? this.nextReviewAt,
      reviewCount: reviewCount ?? this.reviewCount,
      planId: planId ?? this.planId,
    );
  }

  factory MemorizedVerse.fromJson(Map<String, dynamic> json) {
    return MemorizedVerse(
      id: json['id'] as String? ?? '',
      uid: json['uid'] as String? ?? '',
      surahNumber: (json['surahNumber'] as num).toInt(),
      verseNumber: (json['verseNumber'] as num).toInt(),
      globalNumber: (json['globalNumber'] as num).toInt(),
      state: json['state'] == 'needsReview'
          ? VerseMemoryState.needsReview
          : VerseMemoryState.memorized,
      lastReviewedAt: _date(json['lastReviewedAt']),
      nextReviewAt: _date(json['nextReviewAt']),
      reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
      planId: json['planId'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'uid': uid,
        'surahNumber': surahNumber,
        'verseNumber': verseNumber,
        'globalNumber': globalNumber,
        'state': state == VerseMemoryState.memorized ? 'memorized' : 'needsReview',
        'lastReviewedAt': _dateString(lastReviewedAt),
        'nextReviewAt': _dateString(nextReviewAt),
        'reviewCount': reviewCount,
        'planId': planId,
      };
}

class RevisionLog {
  const RevisionLog({
    required this.id,
    required this.uid,
    required this.globalNumber,
    required this.surahNumber,
    required this.verseNumber,
    required this.reviewedAt,
    required this.recalled,
  });

  final String id;
  final String uid;
  final int globalNumber;
  final int surahNumber;
  final int verseNumber;
  final DateTime reviewedAt;
  final bool recalled;

  factory RevisionLog.fromJson(Map<String, dynamic> json) {
    return RevisionLog(
      id: json['id'] as String? ?? '',
      uid: json['uid'] as String? ?? '',
      globalNumber: (json['globalNumber'] as num).toInt(),
      surahNumber: (json['surahNumber'] as num?)?.toInt() ?? 1,
      verseNumber: (json['verseNumber'] as num?)?.toInt() ?? 1,
      reviewedAt: _date(json['reviewedAt']),
      recalled: json['recalled'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'uid': uid,
        'globalNumber': globalNumber,
        'surahNumber': surahNumber,
        'verseNumber': verseNumber,
        'reviewedAt': _dateString(reviewedAt),
        'recalled': recalled,
      };
}

class AiPlanReference {
  const AiPlanReference({
    required this.surahNumber,
    required this.startVerse,
    required this.endVerse,
    required this.reason,
  });

  final int surahNumber;
  final int startVerse;
  final int endVerse;
  final String reason;

  factory AiPlanReference.fromJson(Map<String, dynamic> json) {
    return AiPlanReference(
      surahNumber: (json['surahNumber'] as num?)?.toInt() ?? 1,
      startVerse: (json['startVerse'] as num?)?.toInt() ?? 1,
      endVerse: (json['endVerse'] as num?)?.toInt() ?? 1,
      reason: json['reason'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'surahNumber': surahNumber,
        'startVerse': startVerse,
        'endVerse': endVerse,
        'reason': reason,
      };
}

class AiPlan {
  const AiPlan({
    required this.id,
    required this.uid,
    required this.generatedAt,
    required this.source,
    required this.promptVersion,
    required this.summary,
    required this.focusMinutes,
    required this.steps,
    required this.verses,
    required this.revisionTip,
    required this.quizRuleIds,
  });

  final String id;
  final String uid;
  final DateTime generatedAt;
  final String source;
  final String promptVersion;
  final String summary;
  final int focusMinutes;
  final List<String> steps;
  final List<AiPlanReference> verses;
  final String revisionTip;
  final List<String> quizRuleIds;

  factory AiPlan.fromJson(Map<String, dynamic> json) {
    return AiPlan(
      id: json['id'] as String? ?? '',
      uid: json['uid'] as String? ?? '',
      generatedAt: _date(json['generatedAt']),
      source: json['source'] as String? ?? 'local',
      promptVersion: json['promptVersion'] as String? ?? '',
      summary: json['summary'] as String? ?? '',
      focusMinutes: (json['focusMinutes'] as num?)?.toInt() ?? 20,
      steps: List<String>.from(json['steps'] as List<dynamic>? ?? const <String>[]),
      verses: (json['verses'] as List<dynamic>? ?? const <dynamic>[])
          .map((v) => AiPlanReference.fromJson(v as Map<String, dynamic>))
          .toList(growable: false),
      revisionTip: json['revisionTip'] as String? ?? '',
      quizRuleIds: List<String>.from(json['quizRuleIds'] as List<dynamic>? ?? const <String>[]),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'uid': uid,
        'generatedAt': _dateString(generatedAt),
        'source': source,
        'promptVersion': promptVersion,
        'summary': summary,
        'focusMinutes': focusMinutes,
        'steps': steps,
        'verses': verses.map((v) => v.toJson()).toList(),
        'revisionTip': revisionTip,
        'quizRuleIds': quizRuleIds,
      };
}

class QuizAttempt {
  const QuizAttempt({
    required this.id,
    required this.uid,
    required this.ruleId,
    required this.questionId,
    required this.selectedIndex,
    required this.correctIndex,
    required this.answeredAt,
  });

  final String id;
  final String uid;
  final String ruleId;
  final String questionId;
  final int selectedIndex;
  final int correctIndex;
  final DateTime answeredAt;

  bool get isCorrect => selectedIndex == correctIndex;

  factory QuizAttempt.fromJson(Map<String, dynamic> json) {
    return QuizAttempt(
      id: json['id'] as String? ?? '',
      uid: json['uid'] as String? ?? '',
      ruleId: json['ruleId'] as String? ?? '',
      questionId: json['questionId'] as String? ?? '',
      selectedIndex: (json['selectedIndex'] as num?)?.toInt() ?? 0,
      correctIndex: (json['correctIndex'] as num?)?.toInt() ?? 0,
      answeredAt: _date(json['answeredAt']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'uid': uid,
        'ruleId': ruleId,
        'questionId': questionId,
        'selectedIndex': selectedIndex,
        'correctIndex': correctIndex,
        'answeredAt': _dateString(answeredAt),
      };
}
