/// Qasas-ul-Anbiya content model and loader.
///
/// The bundled JSON is a structural scaffold: names, Qur'anic ayah references
/// and chapter outlines. Story prose, lessons and narration stay empty until a
/// qualified human supplies reviewed text. This library never composes Arabic
/// scripture; ayah references open the existing reader instead.
library;

import 'dart:convert';

import 'package:flutter/services.dart';

/// One `surah:ayah` pointer into the Qur'an reader.
class AyahRef {
  const AyahRef({required this.surah, required this.ayah});

  final int surah;
  final int ayah;

  String get label => '$surah:$ayah';

  static AyahRef? fromJson(Object? value) {
    if (value is! Map) return null;
    final surah = (value['surah'] as num?)?.toInt();
    final ayah = (value['ayah'] as num?)?.toInt();
    if (surah == null || ayah == null) return null;
    if (surah < 1 || surah > 114 || ayah < 1) return null;
    return AyahRef(surah: surah, ayah: ayah);
  }
}

/// A bilingual text value. Content is English/Urdu like the other seed files;
/// missing translations fall back to English.
class LocalizedText {
  const LocalizedText({this.en = '', this.ur = ''});

  final String en;
  final String ur;

  bool get isEmpty => en.isEmpty && ur.isEmpty;

  String get(bool urdu) => urdu && ur.isNotEmpty ? ur : en;

  static LocalizedText fromJson(Object? value) {
    if (value is String) return LocalizedText(en: value);
    if (value is Map) {
      return LocalizedText(
        en: value['en'] as String? ?? '',
        ur: value['ur'] as String? ?? '',
      );
    }
    return const LocalizedText();
  }
}

/// One paragraph of a chapter, with an optional narration timestamp so the
/// read-and-listen mode can highlight it.
class QasasParagraph {
  const QasasParagraph({required this.text, this.audioStartSeconds});

  final LocalizedText text;
  final int? audioStartSeconds;

  bool get isEmpty => text.isEmpty;

  factory QasasParagraph.fromJson(Map<String, dynamic> json) => QasasParagraph(
        text: LocalizedText.fromJson(json['text']),
        audioStartSeconds: (json['audioStartSeconds'] as num?)?.toInt(),
      );
}

/// One chapter of a prophet's story.
class QasasChapter {
  const QasasChapter({
    required this.id,
    required this.title,
    required this.status,
    this.paragraphs = const <QasasParagraph>[],
    this.lessons = const <LocalizedText>[],
    this.ayahRefs = const <AyahRef>[],
    this.sources = const <String>[],
    this.audioPath,
  });

  final String id;
  final LocalizedText title;

  /// `pending_review` until a human has supplied and checked the content.
  final String status;
  final List<QasasParagraph> paragraphs;
  final List<LocalizedText> lessons;
  final List<AyahRef> ayahRefs;
  final List<String> sources;
  final String? audioPath;

  bool get hasText => paragraphs.any((paragraph) => !paragraph.isEmpty);

  bool get hasNarration => audioPath != null && audioPath!.trim().isNotEmpty;

  factory QasasChapter.fromJson(Map<String, dynamic> json) => QasasChapter(
        id: json['id'] as String? ?? '',
        title: LocalizedText.fromJson(json['title']),
        status: json['status'] as String? ?? 'pending_review',
        paragraphs: <QasasParagraph>[
          for (final item in (json['paragraphs'] as List<dynamic>? ?? const <dynamic>[]))
            if (item is Map<String, dynamic>) QasasParagraph.fromJson(item),
        ],
        lessons: <LocalizedText>[
          for (final item in (json['lessons'] as List<dynamic>? ?? const <dynamic>[]))
            LocalizedText.fromJson(item),
        ],
        ayahRefs: <AyahRef>[
          for (final item in (json['ayahRefs'] as List<dynamic>? ?? const <dynamic>[]))
            ?AyahRef.fromJson(item),
        ],
        sources: <String>[
          for (final item in (json['sources'] as List<dynamic>? ?? const <dynamic>[]))
            if (item is String) item,
        ],
        audioPath: json['audioPath'] as String?,
      );
}

/// The kids summary and the quiz questions that belong to a prophet.
class QasasKids {
  const QasasKids({this.summary = const LocalizedText(), this.quizIds = const <String>[]});

  final LocalizedText summary;
  final List<String> quizIds;

  bool get hasSummary => !summary.isEmpty;

  factory QasasKids.fromJson(Map<String, dynamic>? json) => QasasKids(
        summary: LocalizedText.fromJson(json?['summary']),
        quizIds: <String>[
          for (final item in (json?['quizIds'] as List<dynamic>? ?? const <dynamic>[]))
            if (item is String) item,
        ],
      );
}

/// One prophet entry of the timeline.
class ProphetStory {
  const ProphetStory({
    required this.id,
    required this.order,
    required this.name,
    required this.arabicName,
    required this.status,
    this.ayahRefs = const <AyahRef>[],
    this.chapters = const <QasasChapter>[],
    this.kids = const QasasKids(),
  });

  final String id;
  final int order;
  final LocalizedText name;
  final String arabicName;

  /// `chapters` when the outline exists, `pending` otherwise.
  final String status;
  final List<AyahRef> ayahRefs;
  final List<QasasChapter> chapters;
  final QasasKids kids;

  bool get hasChapters => chapters.isNotEmpty;

  factory ProphetStory.fromJson(Map<String, dynamic> json) => ProphetStory(
        id: json['id'] as String? ?? '',
        order: (json['order'] as num?)?.toInt() ?? 0,
        name: LocalizedText.fromJson(json['name']),
        arabicName: json['arabicName'] as String? ?? '',
        status: json['status'] as String? ?? 'pending',
        ayahRefs: <AyahRef>[
          for (final item in (json['ayahRefs'] as List<dynamic>? ?? const <dynamic>[]))
            ?AyahRef.fromJson(item),
        ],
        chapters: <QasasChapter>[
          for (final item in (json['chapters'] as List<dynamic>? ?? const <dynamic>[]))
            if (item is Map<String, dynamic>) QasasChapter.fromJson(item),
        ],
        kids: QasasKids.fromJson(json['kids'] as Map<String, dynamic>?),
      );
}

/// One kids quiz question. [answerIndex] is checked against [options] when
/// parsing.
class KidsQuizQuestion {
  const KidsQuizQuestion({
    required this.id,
    required this.question,
    required this.options,
    required this.answerIndex,
  });

  final String id;
  final LocalizedText question;
  final List<LocalizedText> options;
  final int answerIndex;

  LocalizedText get answer => options[answerIndex];

  static KidsQuizQuestion? fromJson(Object? value) {
    if (value is! Map) return null;
    final options = <LocalizedText>[
      for (final item in (value['options'] as List<dynamic>? ?? const <dynamic>[]))
        LocalizedText.fromJson(item),
    ];
    final answerIndex = (value['answerIndex'] as num?)?.toInt();
    if (options.isEmpty || answerIndex == null) return null;
    if (answerIndex < 0 || answerIndex >= options.length) return null;
    return KidsQuizQuestion(
      id: value['id'] as String? ?? '',
      question: LocalizedText.fromJson(value['question']),
      options: options,
      answerIndex: answerIndex,
    );
  }
}

/// The whole parsed asset.
class QasasContent {
  const QasasContent({
    this.prophets = const <ProphetStory>[],
    this.quiz = const <KidsQuizQuestion>[],
    this.note = '',
    this.curated = false,
  });

  /// Timeline order.
  final List<ProphetStory> prophets;
  final List<KidsQuizQuestion> quiz;
  final String note;
  final bool curated;

  ProphetStory? prophetById(String id) {
    for (final prophet in prophets) {
      if (prophet.id == id) return prophet;
    }
    return null;
  }

  KidsQuizQuestion? quizById(String id) {
    for (final question in quiz) {
      if (question.id == id) return question;
    }
    return null;
  }
}

/// Parses the compiled Qasas asset. Separated from loading so it can be unit
/// tested with a literal JSON string.
QasasContent parseQasas(String jsonText) {
  final Object? decoded;
  try {
    decoded = jsonDecode(jsonText);
  } on FormatException {
    return const QasasContent();
  }
  if (decoded is! Map<String, dynamic>) return const QasasContent();
  final prophets = <ProphetStory>[
    for (final item in (decoded['prophets'] as List<dynamic>? ?? const <dynamic>[]))
      if (item is Map<String, dynamic>) ProphetStory.fromJson(item),
  ]..sort((a, b) => a.order.compareTo(b.order));
  final quiz = <KidsQuizQuestion>[
    for (final item in (decoded['kidsQuiz'] as List<dynamic>? ?? const <dynamic>[]))
      ?KidsQuizQuestion.fromJson(item),
  ];
  return QasasContent(
    prophets: prophets,
    quiz: quiz,
    note: decoded['note'] as String? ?? '',
    curated: decoded['curated'] as bool? ?? false,
  );
}

/// Loads the bundled Qasas asset once.
class QasasLibrary {
  QasasLibrary({AssetBundle? assetBundle}) : _assetBundle = assetBundle ?? rootBundle;

  static const String assetPath = 'assets/seed/qasas_anbiya.json';

  final AssetBundle _assetBundle;
  QasasContent? _content;

  Future<QasasContent> load() async {
    final cached = _content;
    if (cached != null) return cached;
    final data = await _assetBundle.load(assetPath);
    final parsed = parseQasas(utf8.decode(Uint8List.sublistView(data)));
    _content = parsed;
    return parsed;
  }
}
