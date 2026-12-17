/// Levelled quiz for Seerah, Hadith and Qur'an.
///
/// Content comes from `assets/seed/learning_quiz.json`. The bundled file only
/// carries questions that are verifiable facts; levels without reviewed
/// questions stay empty and say so. The app never writes quiz questions about
/// the Prophet's life, hadith or the Qur'an itself.
library;

import 'dart:convert';

import 'package:flutter/services.dart';

enum QuizSubject { seerah, hadith, quran }

QuizSubject quizSubjectFrom(Object? value) => switch (value) {
      'seerah' => QuizSubject.seerah,
      'hadith' => QuizSubject.hadith,
      _ => QuizSubject.quran,
    };

/// Bilingual text; missing Urdu falls back to English.
class QuizText {
  const QuizText({this.en = '', this.ur = ''});

  final String en;
  final String ur;

  bool get isEmpty => en.isEmpty && ur.isEmpty;

  String get(bool urdu) => urdu && ur.isNotEmpty ? ur : en;

  static QuizText fromJson(Object? value) {
    if (value is String) return QuizText(en: value);
    if (value is Map) {
      return QuizText(en: value['en'] as String? ?? '', ur: value['ur'] as String? ?? '');
    }
    return const QuizText();
  }
}

/// One multiple-choice question.
class QuizQuestion {
  const QuizQuestion({
    required this.id,
    required this.subject,
    required this.level,
    required this.question,
    required this.options,
    required this.answerIndex,
    this.source = '',
  });

  final String id;
  final QuizSubject subject;
  final int level;
  final QuizText question;
  final List<QuizText> options;
  final int answerIndex;

  /// Where the fact comes from, shown after answering.
  final String source;

  QuizText get answer => options[answerIndex];

  static QuizQuestion? fromJson(
    Object? value, {
    required QuizSubject subject,
    required int level,
  }) {
    if (value is! Map) return null;
    final id = value['id'] as String? ?? '';
    final question = QuizText.fromJson(value['question']);
    final options = <QuizText>[
      for (final item in (value['options'] as List<dynamic>? ?? const <dynamic>[]))
        QuizText.fromJson(item),
    ];
    final answerIndex = (value['answerIndex'] as num?)?.toInt();
    if (id.isEmpty || question.isEmpty || options.length < 2 || answerIndex == null) return null;
    if (answerIndex < 0 || answerIndex >= options.length) return null;
    return QuizQuestion(
      id: id,
      subject: subject,
      level: level,
      question: question,
      options: options,
      answerIndex: answerIndex,
      source: value['source'] as String? ?? '',
    );
  }
}

/// All questions of one subject and level.
class QuizLevel {
  const QuizLevel({required this.subject, required this.level, this.questions = const <QuizQuestion>[]});

  final QuizSubject subject;
  final int level;
  final List<QuizQuestion> questions;

  bool get isEmpty => questions.isEmpty;
}

/// The parsed asset.
class QuizContent {
  const QuizContent({this.levels = const <QuizLevel>[], this.note = '', this.curated = false});

  final List<QuizLevel> levels;
  final String note;
  final bool curated;

  QuizLevel levelFor(QuizSubject subject, int level) {
    for (final item in levels) {
      if (item.subject == subject && item.level == level) return item;
    }
    return QuizLevel(subject: subject, level: level);
  }

  /// Levels of one subject, ordered.
  List<QuizLevel> levelsOf(QuizSubject subject) =>
      <QuizLevel>[for (final item in levels) if (item.subject == subject) item]
        ..sort((a, b) => a.level.compareTo(b.level));
}

/// Parses the asset; malformed input yields empty content.
QuizContent parseQuiz(String jsonText) {
  final Object? decoded;
  try {
    decoded = jsonDecode(jsonText);
  } on FormatException {
    return const QuizContent();
  }
  if (decoded is! Map<String, dynamic>) return const QuizContent();
  final levels = <QuizLevel>[];
  for (final item in (decoded['levels'] as List<dynamic>? ?? const <dynamic>[])) {
    if (item is! Map<String, dynamic>) continue;
    final subject = quizSubjectFrom(item['subject']);
    final level = (item['level'] as num?)?.toInt() ?? 1;
    final questions = <QuizQuestion>[
      for (final raw in (item['questions'] as List<dynamic>? ?? const <dynamic>[]))
        ?QuizQuestion.fromJson(raw, subject: subject, level: level),
    ];
    levels.add(QuizLevel(subject: subject, level: level < 1 ? 1 : level, questions: questions));
  }
  return QuizContent(
    levels: levels,
    note: decoded['note'] as String? ?? '',
    curated: decoded['curated'] as bool? ?? false,
  );
}

/// Loads the bundled quiz once.
class QuizLibrary {
  QuizLibrary({AssetBundle? assetBundle}) : _assetBundle = assetBundle ?? rootBundle;

  static const String assetPath = 'assets/seed/learning_quiz.json';

  final AssetBundle _assetBundle;
  QuizContent? _content;

  Future<QuizContent> load() async {
    final cached = _content;
    if (cached != null) return cached;
    final data = await _assetBundle.load(assetPath);
    final content = parseQuiz(utf8.decode(Uint8List.sublistView(data)));
    _content = content;
    return content;
  }
}

/// A running attempt at one level.
class QuizSession {
  QuizSession(this.questions);

  final List<QuizQuestion> questions;

  int _index = 0;
  int _score = 0;
  int? _selected;

  int get index => _index;
  int get score => _score;
  int? get selected => _selected;

  bool get finished => _index >= questions.length;
  bool get answered => _selected != null;

  QuizQuestion? get current => finished ? null : questions[_index];

  double get ratio => questions.isEmpty ? 0 : _score / questions.length;

  /// A level passes at 60% or more.
  bool get passed => questions.isNotEmpty && ratio >= 0.6;

  /// Records an answer; returns false when it is out of range or already
  /// answered.
  bool answer(int option) {
    final question = current;
    if (question == null || _selected != null) return false;
    if (option < 0 || option >= question.options.length) return false;
    _selected = option;
    if (option == question.answerIndex) _score++;
    return true;
  }

  /// Moves to the next question after an answer.
  void next() {
    if (_selected == null || finished) return;
    _selected = null;
    _index++;
  }
}

/// Key stored when a level is passed: `quran:1`.
String quizLevelKey(QuizSubject subject, int level) => '${subject.name}:$level';

/// Level 1 is always open; the next level needs the previous one passed.
bool quizLevelUnlocked({
  required QuizSubject subject,
  required int level,
  required Set<String> passed,
}) =>
    level <= 1 || passed.contains(quizLevelKey(subject, level - 1));
