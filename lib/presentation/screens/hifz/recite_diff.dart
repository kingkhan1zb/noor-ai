import '../../../domain/services/mutashabihat.dart' show normalizeArabicToken;

/// How one expected word of the verse compared with the transcript.
enum ReciteWordStatus {
  /// The word was heard (after normalization).
  matched,

  /// The word was not heard at all.
  missing,

  /// A different word was heard in its place (see [ReciteWordResult.spoken]).
  replaced,
}

/// One expected word of the verse and what was heard for it.
class ReciteWordResult {
  const ReciteWordResult({
    required this.expected,
    required this.status,
    this.spoken,
  });

  /// The verse word as written (with its diacritics).
  final String expected;

  /// The transcript word, present for [ReciteWordStatus.replaced].
  final String? spoken;

  final ReciteWordStatus status;
}

/// Result of aligning a spoken transcript with a verse.
class ReciteDiffResult {
  const ReciteDiffResult({
    required this.words,
    required this.extraWords,
    required this.transcript,
  });

  /// One entry per expected verse word, in verse order.
  final List<ReciteWordResult> words;

  /// Spoken words with no counterpart in the verse.
  final List<String> extraWords;

  /// The raw transcript this result was built from.
  final String transcript;

  int get matched =>
      words.where((word) => word.status == ReciteWordStatus.matched).length;

  int get missing =>
      words.where((word) => word.status == ReciteWordStatus.missing).length;

  int get replaced =>
      words.where((word) => word.status == ReciteWordStatus.replaced).length;

  int get total => words.length;

  /// Fraction of expected words that were heard, 0..1.
  double get accuracy => total == 0 ? 0 : matched / total;

  bool get perfect =>
      total > 0 &&
      extraWords.isEmpty &&
      words.every((word) => word.status == ReciteWordStatus.matched);
}

class _Token {
  const _Token(this.display, this.normalized);

  final String display;
  final String normalized;
}

List<_Token> _tokens(String text) => text
    .split(RegExp(r'\s+'))
    .where((word) => word.trim().isNotEmpty)
    .map((word) => _Token(word.trim(), normalizeArabicToken(word)))
    .where((token) => token.normalized.isNotEmpty)
    .toList(growable: false);

enum _OpKind { match, substitute, delete, insert }

class _Op {
  const _Op(this.kind, {this.expected, this.spoken});

  final _OpKind kind;
  final _Token? expected;
  final _Token? spoken;
}

/// Aligns the spoken [transcript] with the [expected] verse text using
/// Levenshtein distance over normalized words, then classifies every expected
/// word as matched, missing or replaced.
///
/// This is an approximate check of what was heard, not a tajweed grade.
ReciteDiffResult diffRecitation({
  required String expected,
  required String spoken,
}) {
  final expectedTokens = _tokens(expected);
  final spokenTokens = _tokens(spoken);
  final m = expectedTokens.length;
  final n = spokenTokens.length;

  // dp[i][j] = edit distance between the first i expected and j spoken words.
  final dp = List<List<int>>.generate(m + 1, (i) => List<int>.filled(n + 1, 0));
  for (var i = 0; i <= m; i++) {
    dp[i][0] = i;
  }
  for (var j = 0; j <= n; j++) {
    dp[0][j] = j;
  }
  for (var i = 1; i <= m; i++) {
    for (var j = 1; j <= n; j++) {
      final substitute =
          dp[i - 1][j - 1] +
          (expectedTokens[i - 1].normalized == spokenTokens[j - 1].normalized
              ? 0
              : 1);
      final delete = dp[i - 1][j] + 1;
      final insert = dp[i][j - 1] + 1;
      dp[i][j] = substitute < delete
          ? (substitute < insert ? substitute : insert)
          : (delete < insert ? delete : insert);
    }
  }

  final ops = <_Op>[];
  var i = m;
  var j = n;
  while (i > 0 || j > 0) {
    if (i > 0 && j > 0) {
      final same =
          expectedTokens[i - 1].normalized == spokenTokens[j - 1].normalized;
      if (dp[i][j] == dp[i - 1][j - 1] + (same ? 0 : 1)) {
        ops.add(
          _Op(
            same ? _OpKind.match : _OpKind.substitute,
            expected: expectedTokens[i - 1],
            spoken: spokenTokens[j - 1],
          ),
        );
        i--;
        j--;
        continue;
      }
    }
    if (i > 0 && dp[i][j] == dp[i - 1][j] + 1) {
      ops.add(_Op(_OpKind.delete, expected: expectedTokens[i - 1]));
      i--;
      continue;
    }
    ops.add(_Op(_OpKind.insert, spoken: spokenTokens[j - 1]));
    j--;
  }

  final words = <ReciteWordResult>[];
  final extraWords = <String>[];
  for (final op in ops.reversed) {
    switch (op.kind) {
      case _OpKind.match:
        words.add(
          ReciteWordResult(
            expected: op.expected!.display,
            status: ReciteWordStatus.matched,
          ),
        );
      case _OpKind.substitute:
        words.add(
          ReciteWordResult(
            expected: op.expected!.display,
            spoken: op.spoken!.display,
            status: ReciteWordStatus.replaced,
          ),
        );
      case _OpKind.delete:
        words.add(
          ReciteWordResult(
            expected: op.expected!.display,
            status: ReciteWordStatus.missing,
          ),
        );
      case _OpKind.insert:
        extraWords.add(op.spoken!.display);
    }
  }

  return ReciteDiffResult(
    words: List<ReciteWordResult>.unmodifiable(words),
    extraWords: List<String>.unmodifiable(extraWords),
    transcript: spoken,
  );
}
