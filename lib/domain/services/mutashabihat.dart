import 'dart:math' as math;

import '../../data/models/quran_models.dart';

/// Default cut-off for "looks alike" verses, tuned so a shared phrase with a
/// couple of changed words still passes while a merely thematic echo does not.
const double kMutashabihatThreshold = 0.62;

/// Default number of matches kept per verse.
const int kMutashabihatLimit = 5;

/// Letter variants folded together before matching: alef forms, ya/alef
/// maqsura, hamza seats, ta marbuta and the Persian/Urdu yeh and kaf.
const Map<int, int> _letterFold = <int, int>{
  0x0622: 0x0627, // آ
  0x0623: 0x0627, // أ
  0x0625: 0x0627, // إ
  0x0671: 0x0627, // ٱ
  0x0649: 0x064A, // ى
  0x0626: 0x064A, // ئ
  0x0624: 0x0648, // ؤ
  0x0629: 0x0647, // ة
  0x06CC: 0x064A, // Persian yeh
  0x06A9: 0x0643, // Persian kaf
};

/// Whether [rune] is a harakah, Qur'anic annotation mark or tatweel.
bool _isArabicMark(int rune) =>
    (rune >= 0x0610 && rune <= 0x061A) ||
    (rune >= 0x064B && rune <= 0x065F) ||
    rune == 0x0670 ||
    (rune >= 0x06D6 && rune <= 0x06ED) ||
    rune == 0x0640;

bool _isArabicLetter(int rune) =>
    (rune >= 0x0621 && rune <= 0x063A) || (rune >= 0x0641 && rune <= 0x064A);

/// Normalizes one Arabic token for approximate matching.
///
/// Drops harakat, waqf marks, tatweel and non-letters, and folds the common
/// letter variants (alef/ya/ta-marbuta) so a reciter's spelling differences do
/// not count as a mismatch.
String normalizeArabicToken(String token) {
  final buffer = StringBuffer();
  for (final rune in token.runes) {
    if (_isArabicMark(rune)) continue;
    final folded = _letterFold[rune] ?? rune;
    if (_isArabicLetter(folded)) buffer.writeCharCode(folded);
  }
  return buffer.toString();
}

/// Splits [arabic] on whitespace and normalizes every token, dropping tokens
/// that carry no letters (stand-alone waqf signs, ayah numbers, punctuation).
List<String> normalizeArabicWords(String arabic) => arabic
    .split(RegExp(r'\s+'))
    .map(normalizeArabicToken)
    .where((token) => token.isNotEmpty)
    .toList(growable: false);

/// A candidate verse for similarity ranking.
///
/// [tokens] is computed once from [text] unless supplied, so an index can be
/// cached per surah and reused across many queries.
class MutashabihCandidate {
  MutashabihCandidate({
    required this.reference,
    required this.text,
    List<String>? tokens,
  }) : tokens = tokens ?? normalizeArabicWords(text);

  final String reference;
  final String text;
  final List<String> tokens;
}

/// A candidate paired with its similarity score.
class RankedMutashabih {
  const RankedMutashabih({required this.candidate, required this.score});

  final MutashabihCandidate candidate;
  final double score;
}

/// Multiset overlap of [a] and [b].
int _overlap(List<String> a, List<String> b) {
  final counts = <String, int>{};
  for (final token in a) {
    counts[token] = (counts[token] ?? 0) + 1;
  }
  var shared = 0;
  for (final token in b) {
    final count = counts[token] ?? 0;
    if (count > 0) {
      counts[token] = count - 1;
      shared++;
    }
  }
  return shared;
}

/// Longest common subsequence length, two rows of memory.
int _lcsLength(List<String> a, List<String> b) {
  if (a.isEmpty || b.isEmpty) return 0;
  var previous = List<int>.filled(b.length + 1, 0);
  var current = List<int>.filled(b.length + 1, 0);
  for (var i = 1; i <= a.length; i++) {
    for (var j = 1; j <= b.length; j++) {
      current[j] = a[i - 1] == b[j - 1]
          ? previous[j - 1] + 1
          : math.max(previous[j], current[j - 1]);
    }
    final swap = previous;
    previous = current;
    current = swap;
  }
  return previous[b.length];
}

/// Sequence similarity between two normalized token lists, 0..1.
///
/// Blends token-set overlap (handles repeated words and reordering) with the
/// longest common subsequence (rewards preserved order).
double tokenSequenceSimilarity(List<String> a, List<String> b) {
  if (a.isEmpty || b.isEmpty) return 0;
  final longest = math.max(a.length, b.length);
  final multiset = _overlap(a, b) / longest;
  final sequence = _lcsLength(a, b) / longest;
  return 0.45 * multiset + 0.55 * sequence;
}

/// Cheap gate before the O(n·m) similarity: reject very different lengths and
/// verses that share neither an opening nor a closing token.
bool passesMutashabihatPrefilter(List<String> a, List<String> b) {
  if (a.isEmpty || b.isEmpty) return false;
  final shorter = math.min(a.length, b.length);
  final longer = math.max(a.length, b.length);
  if (shorter / longer < 0.5) return false;
  return a.first == b.first || a.last == b.last;
}

/// Ranks [candidates] against [target] by [tokenSequenceSimilarity], keeping
/// only scores at or above [threshold], best first, at most [limit].
List<RankedMutashabih> rankSimilarVerses(
  String target,
  Iterable<MutashabihCandidate> candidates, {
  int limit = kMutashabihatLimit,
  double threshold = kMutashabihatThreshold,
}) => rankSimilarTokens(
  normalizeArabicWords(target),
  candidates,
  limit: limit,
  threshold: threshold,
);

/// [rankSimilarVerses] over already-normalized [target] tokens.
List<RankedMutashabih> rankSimilarTokens(
  List<String> target,
  Iterable<MutashabihCandidate> candidates, {
  int limit = kMutashabihatLimit,
  double threshold = kMutashabihatThreshold,
}) {
  if (target.isEmpty) return const <RankedMutashabih>[];
  final scored = <RankedMutashabih>[];
  for (final candidate in candidates) {
    if (!passesMutashabihatPrefilter(target, candidate.tokens)) continue;
    final score = tokenSequenceSimilarity(target, candidate.tokens);
    if (score < threshold) continue;
    scored.add(RankedMutashabih(candidate: candidate, score: score));
  }
  scored.sort((a, b) => b.score.compareTo(a.score));
  if (scored.length <= limit) return scored;
  return scored.sublist(0, limit);
}

/// One similar-verse hit for a target verse.
class MutashabihMatch {
  const MutashabihMatch({
    required this.reference,
    required this.otherReference,
    required this.otherArabic,
    required this.score,
  });

  /// The verse being checked (`surah:ayah`).
  final String reference;

  /// The look-alike verse (`surah:ayah`).
  final String otherReference;

  /// Full Arabic text of the look-alike, shortened by [preview].
  final String otherArabic;

  final double score;

  /// Order-independent key so A↔B and B↔A collapse into one pair.
  String get pairKey {
    final refs = <String>[reference, otherReference]..sort();
    return '${refs.first}|${refs.last}';
  }

  /// First few words of the look-alike verse.
  String get preview {
    final words = otherArabic
        .split(RegExp(r'\s+'))
        .where((word) => word.trim().isNotEmpty)
        .toList(growable: false);
    if (words.length <= 8) return otherArabic.trim();
    return '${words.take(8).join(' ')} …';
  }
}

/// Finds look-alike verses inside one surah, caching the normalized surah
/// index and each verse's result so repeated rebuilds stay cheap.
class MutashabihatFinder {
  final Map<int, List<MutashabihCandidate>> _surahIndex =
      <int, List<MutashabihCandidate>>{};
  final Map<int, List<MutashabihMatch>> _verseCache =
      <int, List<MutashabihMatch>>{};

  /// Similar verses to [verse] among [surahVerses] (usually the whole surah).
  List<MutashabihMatch> matchesForVerse(
    Verse verse,
    List<Verse> surahVerses, {
    int limit = kMutashabihatLimit,
    double threshold = kMutashabihatThreshold,
  }) {
    final cached = _verseCache[verse.globalNumber];
    if (cached != null) return cached;
    final index = _surahIndex.putIfAbsent(
      verse.surahNumber,
      () => <MutashabihCandidate>[
        for (final other in surahVerses)
          MutashabihCandidate(reference: other.reference, text: other.arabic),
      ],
    );
    final target = normalizeArabicWords(verse.arabic);
    final ranked = rankSimilarTokens(
      target,
      index.where((candidate) => candidate.reference != verse.reference),
      limit: limit,
      threshold: threshold,
    );
    final matches = <MutashabihMatch>[
      for (final hit in ranked)
        MutashabihMatch(
          reference: verse.reference,
          otherReference: hit.candidate.reference,
          otherArabic: hit.candidate.text,
          score: hit.score,
        ),
    ];
    _verseCache[verse.globalNumber] = matches;
    return matches;
  }

  /// Drops every cached index and result.
  void clear() {
    _surahIndex.clear();
    _verseCache.clear();
  }
}
