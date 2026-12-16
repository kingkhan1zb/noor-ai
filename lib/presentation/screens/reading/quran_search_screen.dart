import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/l10n/reading_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../data/models/quran_models.dart';
import '../../../domain/repositories/quran_repository.dart';
import '../../../state/study_controller.dart';
import '../../widgets/noor_ornaments.dart';

/// The verse a search result points at. Returned through `Navigator.pop` so
/// callers can open the reader on the exact ayah.
class QuranSearchResult {
  const QuranSearchResult({required this.surahNumber, required this.verseNumber});

  final int surahNumber;
  final int verseNumber;

  @override
  String toString() => 'QuranSearchResult($surahNumber:$verseNumber)';
}

/// Full-screen search over the bundled, verified Qur'an dataset.
///
/// Matches Arabic verse text, English meaning, transliteration, surah names
/// (English and Arabic) and references such as `2:255`. The dataset is indexed
/// once in [initState]; keystrokes are debounced before filtering.
class QuranSearchScreen extends StatefulWidget {
  const QuranSearchScreen({super.key, this.repository});

  /// Optional repository override for tests. When omitted the screen uses the
  /// already-loaded repository from [StudyController].
  final QuranRepository? repository;

  @override
  State<QuranSearchScreen> createState() => _QuranSearchScreenState();
}

class _QuranSearchScreenState extends State<QuranSearchScreen> {
  static const int _resultCap = 60;
  static const Duration _debounce = Duration(milliseconds: 250);

  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();

  late final QuranRepository _repository;
  Timer? _timer;
  List<_IndexEntry> _index = const <_IndexEntry>[];
  String _rawText = '';
  String _query = '';
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? context.read<StudyController>().quran;
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      await _repository.load();
      final index = <_IndexEntry>[];
      for (final surah in _repository.surahs) {
        for (final verse in _repository.versesForSurah(surah.number)) {
          index.add(
            _IndexEntry(
              verse: verse,
              surah: surah,
              arabicNorm: _normalizeArabic(verse.arabic),
              translationLower: verse.translation.toLowerCase(),
              transliterationLower: verse.transliteration.toLowerCase(),
              surahLatinLower:
                  '${surah.englishName} ${surah.englishNameTranslation}'.toLowerCase(),
              surahArabicNorm: _normalizeArabic(surah.arabicName),
            ),
          );
        }
      }
      if (!mounted) return;
      setState(() {
        _index = index;
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  void _onChanged(String value) {
    _timer?.cancel();
    setState(() => _rawText = value);
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      setState(() => _query = '');
      return;
    }
    _timer = Timer(_debounce, () {
      if (!mounted) return;
      setState(() => _query = trimmed);
    });
  }

  void _clear() {
    _timer?.cancel();
    _controller.clear();
    setState(() {
      _rawText = '';
      _query = '';
    });
    _focus.requestFocus();
  }

  ({List<_IndexEntry> items, int total}) _search() {
    if (_query.isEmpty) return (items: const <_IndexEntry>[], total: 0);
    final latin = _query.toLowerCase();
    final arabic = _normalizeArabic(_query);
    final reference = RegExp(r'^(\d+)(?::(\d*))?$').firstMatch(latin);
    final items = <_IndexEntry>[];
    var total = 0;
    for (final entry in _index) {
      if (!_matches(entry, latin, arabic, reference)) continue;
      total++;
      if (items.length < _resultCap) items.add(entry);
    }
    return (items: items, total: total);
  }

  bool _matches(_IndexEntry entry, String latin, String arabic, RegExpMatch? reference) {
    if (latin.isNotEmpty &&
        (entry.translationLower.contains(latin) ||
            entry.transliterationLower.contains(latin) ||
            entry.surahLatinLower.contains(latin))) {
      return true;
    }
    if (arabic.isNotEmpty &&
        (entry.arabicNorm.contains(arabic) || entry.surahArabicNorm.contains(arabic))) {
      return true;
    }
    if (reference != null) {
      final surah = int.parse(reference.group(1)!);
      final ayah = reference.group(2);
      if (entry.verse.surahNumber == surah &&
          (ayah == null || ayah.isEmpty || entry.verse.numberInSurah.toString().startsWith(ayah))) {
        return true;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final results = _search();

    return Scaffold(
      appBar: AppBar(title: Text(context.reading('reading.searchQuran'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    TextField(
                      controller: _controller,
                      focusNode: _focus,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onChanged: _onChanged,
                      decoration: InputDecoration(
                        hintText: context.reading('reading.searchHintDetail'),
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _rawText.isEmpty
                            ? null
                            : IconButton(
                                tooltip: context.reading('reading.clearSearch'),
                                icon: const Icon(Icons.close_rounded),
                                onPressed: _clear,
                              ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            _query.isEmpty
                                ? (_loading
                                    ? context.reading('reading.preparingIndex')
                                    : context.reading('reading.searchFullQuran'))
                                : results.total == 0
                                    ? context.reading('reading.noMatchesFor', <String, Object>{'query': _query})
                                    : results.items.length < results.total
                                        ? context.reading('reading.showingMatches', <String, Object>{
                                            'shown': results.items.length,
                                            'total': results.total,
                                          })
                                        : context.reading(
                                            results.total == 1
                                                ? 'reading.matchCountOne'
                                                : 'reading.matchCountMany',
                                            <String, Object>{'total': results.total},
                                          ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                        if (!_loading && _index.isNotEmpty)
                          NoorBadge(
                            label: '${_index.length} ${context.reading('reading.verses')}',
                            glyph: NoorGlyph.star8,
                            tint: noor.goldInk,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(child: _body(context, results)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, ({List<_IndexEntry> items, int total}) results) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _error!,
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      );
    }
    if (_query.isEmpty) {
      return NoorEmptyState(
        title: context.reading('reading.searchQuran'),
        message: context.reading('reading.searchEmptyMessage'),
        glyph: NoorGlyph.book,
      );
    }
    if (results.items.isEmpty) {
      return NoorEmptyState(
        title: context.reading('reading.noMatches'),
        message: context.reading('reading.nothingMatched', <String, Object>{'query': _query}),
        glyph: NoorGlyph.medallion,
      );
    }
    return ListView.separated(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 32),
      itemCount: results.items.length,
      separatorBuilder: (_, index) => _BookmarkDivider(gold: NoorTheme.of(context).gold),
      itemBuilder: (context, index) => _ResultTile(
        entry: results.items[index],
        query: _query,
        onTap: () => Navigator.of(context).pop(
          QuranSearchResult(
            surahNumber: results.items[index].verse.surahNumber,
            verseNumber: results.items[index].verse.numberInSurah,
          ),
        ),
      ),
    );
  }
}

class _IndexEntry {
  const _IndexEntry({
    required this.verse,
    required this.surah,
    required this.arabicNorm,
    required this.translationLower,
    required this.transliterationLower,
    required this.surahLatinLower,
    required this.surahArabicNorm,
  });

  final Verse verse;
  final SurahMeta surah;
  final String arabicNorm;
  final String translationLower;
  final String transliterationLower;
  final String surahLatinLower;
  final String surahArabicNorm;

  String get reference => '${verse.surahNumber}:${verse.numberInSurah}';
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({required this.entry, required this.query, required this.onTap});

  final _IndexEntry entry;
  final String query;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final verse = entry.verse;
    final surah = entry.surah;
    final latin = query.toLowerCase();
    final snippet = entry.translationLower.contains(latin)
        ? verse.translation
        : entry.transliterationLower.contains(latin)
            ? verse.transliteration
            : verse.translation;
    final highlight = TextStyle(
      fontFamily: NoorFonts.body,
      color: noor.isDark ? NoorColors.midnight : NoorColors.paper,
      backgroundColor: noor.gold.withValues(alpha: 0.55),
      fontWeight: FontWeight.w700,
    );

    return SoftCard(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 12),
      onTap: onTap,
      semanticLabel: context.reading('reading.searchResultSemantics', <String, Object>{
        'surah': surah.englishName,
        'verse': verse.numberInSurah,
      }),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              RubElHizbBadge(number: surah.number, size: 34),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  surah.englishName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(fontFamily: NoorFonts.heading),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${context.reading('reading.ayah')} ${verse.numberInSurah}',
                style: theme.textTheme.labelSmall,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Directionality(
            textDirection: TextDirection.rtl,
            child: Text(
              verse.arabic,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontFamily: NoorFonts.quran,
                fontFamilyFallback: const <String>[NoorFonts.quranFallback],
                fontSize: 17,
                height: 1.9,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          if (snippet.isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            _HighlightedSnippet(
              text: snippet,
              query: query,
              style: theme.textTheme.bodySmall?.copyWith(height: 1.5) ?? const TextStyle(),
              highlight: highlight,
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Text(
                entry.reference,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                ),
              ),
              const Spacer(),
              Icon(
                Icons.chevron_right_rounded,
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

class _HighlightedSnippet extends StatelessWidget {
  const _HighlightedSnippet({
    required this.text,
    required this.query,
    required this.style,
    required this.highlight,
  });

  final String text;
  final String query;
  final TextStyle style;
  final TextStyle highlight;

  @override
  Widget build(BuildContext context) {
    final lowerText = text.toLowerCase();
    final lowerQuery = query.toLowerCase();
    final start = lowerQuery.isEmpty ? -1 : lowerText.indexOf(lowerQuery);
    final end = start < 0 ? -1 : start + lowerQuery.length;
    if (start < 0 || end > text.length) {
      return Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: style);
    }
    return Text.rich(
      TextSpan(
        children: <InlineSpan>[
          if (start > 0) TextSpan(text: text.substring(0, start)),
          TextSpan(text: text.substring(start, end), style: highlight),
          if (end < text.length) TextSpan(text: text.substring(end)),
        ],
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }
}

class _BookmarkDivider extends StatelessWidget {
  const _BookmarkDivider({required this.gold});

  final Color gold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: <Widget>[
          Expanded(child: Container(height: 0.7, color: gold.withValues(alpha: 0.22))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: NoorIcon(NoorGlyph.bookmark, size: 12, color: gold.withValues(alpha: 0.5), strokeWidth: 1.2),
          ),
          Expanded(child: Container(height: 0.7, color: gold.withValues(alpha: 0.22))),
        ],
      ),
    );
  }
}

/// Strips Qur'anic diacritics and unifies common letter variants so a plain
/// Arabic query still matches the Uthmani text.
String _normalizeArabic(String input) {
  final buffer = StringBuffer();
  for (final rune in input.runes) {
    if ((rune >= 0x064B && rune <= 0x065F) ||
        rune == 0x0670 ||
        (rune >= 0x06D6 && rune <= 0x06ED) ||
        rune == 0x0640) {
      continue;
    }
    var normalized = rune;
    if (rune == 0x0622 || rune == 0x0623 || rune == 0x0625 || rune == 0x0671) {
      normalized = 0x0627; // alef variants
    } else if (rune == 0x0649) {
      normalized = 0x064A; // alef maqsura
    } else if (rune == 0x0629) {
      normalized = 0x0647; // ta marbuta
    }
    buffer.writeCharCode(normalized);
  }
  return buffer.toString();
}
