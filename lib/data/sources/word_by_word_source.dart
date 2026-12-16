import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Base URL for the per-word recitation clips stored in `word_by_word.json`.
const String wordAudioBaseUrl = 'https://audio.qurancdn.com/';

/// One word of an ayah with its transliteration and English meaning.
class WordByWordEntry {
  const WordByWordEntry({
    required this.arabic,
    required this.meaning,
    required this.transliteration,
    this.audioPath = '',
  });

  /// The Arabic word as stored in the dataset (`a`).
  final String arabic;

  /// English meaning (`m`).
  final String meaning;

  /// Latin transliteration (`t`).
  final String transliteration;

  /// Relative recitation clip path (`u`), e.g. `wbw/001_001_001.mp3`.
  ///
  /// Empty when the dataset has no clip for this word.
  final String audioPath;

  /// Absolute audio URL, or null when [audioPath] is empty.
  String? get audioUrl {
    final path = audioPath.trim();
    if (path.isEmpty) return null;
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    return '$wordAudioBaseUrl$path';
  }

  factory WordByWordEntry.fromJson(Map<String, dynamic> json) {
    return WordByWordEntry(
      arabic: json['a'] as String? ?? '',
      meaning: json['m'] as String? ?? '',
      transliteration: json['t'] as String? ?? '',
      audioPath: json['u'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'a': arabic,
        'm': meaning,
        't': transliteration,
        'u': audioPath,
      };
}

/// A word of the displayed verse text paired with its stored meaning.
///
/// [entry] is null when the stored list is shorter than the verse text, so the
/// UI can still render every Arabic word.
class AlignedWord {
  const AlignedWord({required this.text, this.entry});

  final String text;
  final WordByWordEntry? entry;

  bool get hasEntry => entry != null;
}

final RegExp _whitespace = RegExp(r'\s+');

/// Aligns the words of [arabic] with the stored [entries] by splitting the
/// verse on whitespace and pairing each token with the entry at the same index.
///
/// Token counts can differ because the word-by-word dataset and the Uthmani
/// verse text tokenise some compounds differently; extra tokens keep a null
/// entry and extra entries are dropped.
List<AlignedWord> alignVerseWords(String arabic, List<WordByWordEntry> entries) {
  final tokens = arabic
      .split(_whitespace)
      .where((token) => token.isNotEmpty)
      .toList(growable: false);
  return <AlignedWord>[
    for (var i = 0; i < tokens.length; i++)
      AlignedWord(text: tokens[i], entry: i < entries.length ? entries[i] : null),
  ];
}

/// Whether the stored word list lines up one-to-one with the verse text.
bool verseWordsAligned(String arabic, List<WordByWordEntry> entries) =>
    alignVerseWords(arabic, entries).length == entries.length;

/// Decodes `word_by_word.json`. Top-level so it can run in an isolate.
Map<String, List<WordByWordEntry>> _decodeWordByWord(Uint8List bytes) {
  final decoded = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  return <String, List<WordByWordEntry>>{
    for (final entry in decoded.entries)
      entry.key: (entry.value as List<dynamic>)
          .map((item) => WordByWordEntry.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
  };
}

/// Parses off the main isolate where isolates are available.
///
/// Web has no isolates, so it parses inline. Debug builds (including widget
/// tests) also stay inline: the test binding's fake clock never delivers the
/// isolate's completion message, and synchronous errors are easier to read.
Future<Map<String, List<WordByWordEntry>>> _decodeWordByWordAsync(Uint8List bytes) {
  if (kIsWeb || kDebugMode) {
    return Future<Map<String, List<WordByWordEntry>>>.value(_decodeWordByWord(bytes));
  }
  return compute(_decodeWordByWord, bytes);
}

/// Lazily loads `assets/quran/word_by_word.json`, once per instance.
class WordByWordSource {
  WordByWordSource({AssetBundle? assetBundle})
      : _bundle = assetBundle ?? rootBundle;

  static const String assetPath = 'assets/quran/word_by_word.json';

  final AssetBundle _bundle;
  Map<String, List<WordByWordEntry>>? _data;
  Future<void>? _loading;

  bool get loaded => _data != null;

  /// Loads the asset on first use; later calls are no-ops.
  Future<void> load() {
    if (_data != null) return Future<void>.value();
    return _loading ??= _load();
  }

  Future<void> _load() async {
    try {
      final raw = await _bundle.load(assetPath);
      _data = await _decodeWordByWordAsync(Uint8List.sublistView(raw));
    } finally {
      _loading = null;
    }
  }

  /// Stored words for [reference] (`surah:ayah`), empty when not loaded.
  List<WordByWordEntry> wordsFor(String reference) =>
      _data?[reference] ?? const <WordByWordEntry>[];

  /// Every stored verse word list keyed by `surah:ayah`, empty until [load]
  /// completes.
  Map<String, List<WordByWordEntry>> get allWords =>
      _data ?? const <String, List<WordByWordEntry>>{};
}
