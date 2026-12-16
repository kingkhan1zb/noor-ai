import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/learning_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../data/sources/word_by_word_source.dart';
import '../../widgets/noor_ornaments.dart';
import '../reading/reader_screen.dart';

const String wordByWordAsset = 'assets/quran/word_by_word.json';

/// One aggregated word of the Qur'an with its frequency and every verse it
/// appears in.
class WordEntry {
  const WordEntry({
    required this.arabic,
    required this.meaning,
    required this.transliteration,
    required this.count,
    required this.references,
  });

  final String arabic;
  final String meaning;
  final String transliteration;
  final int count;
  final List<String> references;
}

class _WordAccumulator {
  _WordAccumulator(this.arabic);

  final String arabic;
  int count = 0;
  String meaning = '';
  String transliteration = '';
  final List<String> references = <String>[];

  WordEntry toEntry() => WordEntry(
        arabic: arabic,
        meaning: meaning,
        transliteration: transliteration,
        count: count,
        references: List<String>.unmodifiable(references),
      );
}

class _WordIndex {
  const _WordIndex({required this.words, required this.verseText});

  final List<WordEntry> words;
  final Map<String, String> verseText;
}

/// Cached across screen instances so the 4.5 MB asset is parsed only once.
Future<_WordIndex>? _wordIndexCache;

Map<String, dynamic> _decodeWordByWord(String raw) =>
    jsonDecode(raw) as Map<String, dynamic>;

Future<_WordIndex> _loadWordIndex() async {
  final cached = _wordIndexCache;
  if (cached != null) return cached;
  final future = _buildWordIndex();
  _wordIndexCache = future;
  try {
    return await future;
  } on Object {
    if (identical(_wordIndexCache, future)) _wordIndexCache = null;
    rethrow;
  }
}

Future<_WordIndex> _buildWordIndex() async {
  final data = await rootBundle.load(wordByWordAsset);
  final raw = utf8.decode(Uint8List.sublistView(data));
  // JSON decoding is the expensive part: keep it off the UI isolate.
  final decoded = await compute(_decodeWordByWord, raw);
  return _aggregateWords(decoded);
}

// Waqf (pause) marks and whitespace trailing a token are display marks, not
// part of the word, so they are ignored when grouping identical words.
final RegExp _trailingMarks = RegExp(r'[\s\u06D6-\u06ED]+$');
final RegExp _diacritics = RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED\u0640]');

String _cleanToken(String token) => token.replaceAll(_trailingMarks, '').trim();

String _searchKey(String text) =>
    text.replaceAll(_diacritics, '').toLowerCase().trim();

_WordIndex _aggregateWords(Map<String, dynamic> decoded) {
  final byWord = <String, _WordAccumulator>{};
  final verseText = <String, String>{};

  for (final entry in decoded.entries) {
    final reference = entry.key;
    final tokens = entry.value as List<dynamic>;
    final buffer = StringBuffer();
    for (final item in tokens) {
      final word = WordByWordEntry.fromJson(item as Map<String, dynamic>);
      final clean = _cleanToken(word.arabic);
      if (clean.isEmpty) continue;
      if (buffer.isNotEmpty) buffer.write(' ');
      buffer.write(word.arabic.trim());

      final accumulator = byWord.putIfAbsent(clean, () => _WordAccumulator(clean));
      accumulator.count += 1;
      if (accumulator.references.isEmpty || accumulator.references.last != reference) {
        accumulator.references.add(reference);
      }
      final meaning = word.meaning.trim();
      if (accumulator.meaning.isEmpty && meaning.isNotEmpty) {
        accumulator.meaning = meaning;
      }
      final transliteration = word.transliteration.trim();
      if (accumulator.transliteration.isEmpty && transliteration.isNotEmpty) {
        accumulator.transliteration = transliteration;
      }
    }
    verseText[reference] = buffer.toString();
  }

  final words = byWord.values.map((accumulator) => accumulator.toEntry()).toList()
    ..sort((a, b) {
      final byCount = b.count.compareTo(a.count);
      return byCount != 0 ? byCount : a.arabic.compareTo(b.arabic);
    });
  return _WordIndex(words: words, verseText: verseText);
}

/// Browses the most frequent Qur'anic words and jumps from a word to the
/// verses that contain it.
class WordExplorerScreen extends StatefulWidget {
  const WordExplorerScreen({super.key});

  @override
  State<WordExplorerScreen> createState() => _WordExplorerScreenState();
}

class _WordExplorerScreenState extends State<WordExplorerScreen> {
  final TextEditingController _search = TextEditingController();
  List<WordEntry> _words = const <WordEntry>[];
  Map<String, String> _verseText = const <String, String>{};
  bool _loading = true;
  bool _failed = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final index = await _loadWordIndex();
      if (!mounted) return;
      setState(() {
        _words = index.words;
        _verseText = index.verseText;
        _loading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  List<WordEntry> get _visibleWords {
    final query = _searchKey(_query);
    if (query.isEmpty) {
      return _words.take(200).toList(growable: false);
    }
    return _words
        .where(
          (word) =>
              _searchKey(word.arabic).contains(query) ||
              _searchKey(word.meaning).contains(query) ||
              _searchKey(word.transliteration).contains(query),
        )
        .take(300)
        .toList(growable: false);
  }

  void _openVerses(WordEntry word) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _WordVersesScreen(word: word, verseText: _verseText),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final visible = _visibleWords;

    return Scaffold(
      appBar: AppBar(title: Text(context.learning('learning.wordExplorer'))),
      body: _loading
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const CircularProgressIndicator(),
                  const SizedBox(height: 14),
                  Text(context.learning('learning.loading'), style: theme.textTheme.bodySmall),
                ],
              ),
            )
          : _failed
              ? NoorEmptyState(
                  title: context.learning('learning.wordExplorer'),
                  message: context.learning('learning.failed'),
                  glyph: NoorGlyph.book,
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 780),
                    child: Column(
                      children: <Widget>[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                          child: TextField(
                            controller: _search,
                            onChanged: (value) => setState(() => _query = value),
                            decoration: InputDecoration(
                              hintText: context.learning('learning.searchWordsHint'),
                              prefixIcon: const Icon(Icons.search_rounded),
                              suffixIcon: _query.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: MaterialLocalizations.of(context).clearButtonTooltip,
                                      icon: const Icon(Icons.close_rounded),
                                      onPressed: () {
                                        _search.clear();
                                        setState(() => _query = '');
                                      },
                                    ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                          child: Row(
                            children: <Widget>[
                              Icon(Icons.format_list_numbered_rounded, size: 14, color: noor.goldInk),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  context.learning(
                                    'learning.topWords',
                                    <String, String>{'count': '${visible.length}'},
                                  ),
                                  style: theme.textTheme.labelSmall,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: visible.isEmpty
                              ? NoorEmptyState(
                                  title: context.learning('learning.wordExplorer'),
                                  message: context.learning('learning.noWords'),
                                  glyph: NoorGlyph.medallion,
                                )
                              : ListView.separated(
                                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                                  itemCount: visible.length,
                                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                                  itemBuilder: (context, index) {
                                    final word = visible[index];
                                    return _WordTile(
                                      word: word,
                                      onTap: () => _openVerses(word),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
    );
  }
}

class _WordTile extends StatelessWidget {
  const _WordTile({required this.word, required this.onTap});

  final WordEntry word;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(
        children: <Widget>[
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: noor.gold.withValues(alpha: 0.1),
              border: Border.all(color: noor.gold.withValues(alpha: 0.35)),
            ),
            child: Icon(Icons.translate_rounded, size: 17, color: noor.goldInk),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Directionality(
                  textDirection: TextDirection.rtl,
                  child: Text(
                    word.arabic,
                    textAlign: TextAlign.right,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontFamily: NoorFonts.quran,
                      fontSize: 24,
                      height: 1.5,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
                if (word.transliteration.isNotEmpty)
                  Text(
                    word.transliteration,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic),
                  ),
                if (word.meaning.isNotEmpty)
                  Text(
                    word.meaning,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: noor.gold.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(NoorRadii.pill),
                ),
                child: Text(
                  '${word.count}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: noor.goldInk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Icon(
                Directionality.of(context) == TextDirection.rtl
                    ? Icons.chevron_left_rounded
                    : Icons.chevron_right_rounded,
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WordVersesScreen extends StatelessWidget {
  const _WordVersesScreen({required this.word, required this.verseText});

  final WordEntry word;
  final Map<String, String> verseText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(context.learning('learning.verses'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: SoftCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Directionality(
                        textDirection: TextDirection.rtl,
                        child: Text(
                          word.arabic,
                          textAlign: TextAlign.right,
                          textDirection: TextDirection.rtl,
                          style: TextStyle(
                            fontFamily: NoorFonts.quran,
                            fontSize: 28,
                            height: 1.6,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                      ),
                      if (word.transliteration.isNotEmpty)
                        Text(
                          word.transliteration,
                          style: theme.textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic),
                        ),
                      if (word.meaning.isNotEmpty) Text(word.meaning, style: theme.textTheme.bodyMedium),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          NoorBadge(
                            label: context.learning(
                              'learning.occurrences',
                              <String, String>{'count': '${word.count}'},
                            ),
                          ),
                          NoorBadge(
                            label: context.learning(
                              'learning.verseCount',
                              <String, String>{'count': '${word.references.length}'},
                            ),
                            tint: noor.accent,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: word.references.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final reference = word.references[index];
                    final parts = reference.split(':');
                    final surah = int.tryParse(parts.first) ?? 1;
                    final verse = parts.length > 1 ? int.tryParse(parts[1]) : null;
                    return SoftCard(
                      padding: const EdgeInsets.all(14),
                      onTap: () => Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) => ReaderScreen(
                            surahNumber: surah,
                            initialVerse: verse,
                          ),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                NoorBadge(label: reference),
                                const SizedBox(height: 8),
                                Directionality(
                                  textDirection: TextDirection.rtl,
                                  child: Text(
                                    verseText[reference] ?? '',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.right,
                                    textDirection: TextDirection.rtl,
                                    style: TextStyle(
                                      fontFamily: NoorFonts.quran,
                                      fontSize: 20,
                                      height: 1.8,
                                      color: theme.colorScheme.onSurface,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.open_in_new_rounded,
                            size: 18,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
