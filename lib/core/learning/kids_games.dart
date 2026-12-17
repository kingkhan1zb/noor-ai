/// Pure logic for the kids games: Arabic letter matching and dua
/// memorisation.
///
/// The letters are the Arabic alphabet (content-neutral), and the dua words
/// come from the bundled, sourced duas library at runtime. No religious text
/// is authored here.
///
/// No Flutter imports, so it runs on the Dart VM in unit tests.
library;

import 'dart:math';

/// The 28 Arabic letters used by the matching game.
const List<String> arabicLetters = <String>[
  'ا', 'ب', 'ت', 'ث', 'ج', 'ح', 'خ', 'د', 'ذ', 'ر', 'ز', 'س', 'ش', 'ص',
  'ض', 'ط', 'ظ', 'ع', 'غ', 'ف', 'ق', 'ك', 'ل', 'م', 'ن', 'ه', 'و', 'ي',
];

/// What a tap did, so the UI knows when to wait before hiding a mismatch.
enum MatchFlip { ignored, first, secondMatch, secondMismatch }

/// One round of "find the matching letters".
class LetterMatchGame {
  LetterMatchGame._(this.cards);

  /// Builds a round with [pairs] distinct letters, each twice, shuffled.
  factory LetterMatchGame({
    int pairs = 6,
    List<String>? letters,
    Random? random,
  }) {
    final source = List<String>.from(letters ?? arabicLetters)..shuffle(random);
    final picked = source.take(pairs.clamp(1, source.length)).toList();
    final cards = <String>[...picked, ...picked]..shuffle(random);
    return LetterMatchGame._(cards);
  }

  /// Two cards per letter, in display order.
  final List<String> cards;

  final Set<int> matched = <int>{};
  final List<int> flipped = <int>[];
  int moves = 0;

  bool get finished => matched.length == cards.length;

  /// Number of completed pairs.
  int get matchedPairs => matched.length ~/ 2;

  /// Total pairs in the round.
  int get totalPairs => cards.length ~/ 2;

  /// Flips the card at [index]. A mismatch stays visible until
  /// [clearMismatch] (called by the UI after a short delay) or the next tap.
  MatchFlip flip(int index) {
    if (index < 0 || index >= cards.length) return MatchFlip.ignored;
    if (finished || matched.contains(index) || flipped.contains(index)) {
      return MatchFlip.ignored;
    }
    if (flipped.length == 2) flipped.clear();
    flipped.add(index);
    if (flipped.length == 1) return MatchFlip.first;
    moves++;
    if (cards[flipped[0]] == cards[flipped[1]]) {
      matched.addAll(flipped);
      flipped.clear();
      return MatchFlip.secondMatch;
    }
    return MatchFlip.secondMismatch;
  }

  /// Hides a visible mismatch.
  void clearMismatch() {
    if (flipped.length == 2) flipped.clear();
  }

  /// Starts again with the same letters reshuffled.
  LetterMatchGame restart({Random? random}) {
    final letters = <String>{...cards}.toList();
    return LetterMatchGame(pairs: letters.length, letters: letters, random: random);
  }
}

/// Fill-the-blank memorisation of one dua.
class DuaMemoriseRound {
  DuaMemoriseRound({required String arabic, int blankEvery = 3, int maxBlanks = 6, Random? random}) {
    words = arabic
        .split(RegExp(r'\s+'))
        .where((word) => word.trim().isNotEmpty)
        .toList(growable: false);
    final positions = <int>[];
    if (words.length > 1 && blankEvery > 0) {
      for (var index = 1; index < words.length && positions.length < maxBlanks; index += blankEvery) {
        positions.add(index);
      }
    }
    blanks = positions;
    filled = List<String?>.filled(blanks.length, null);
    bank = <String>[for (final index in blanks) words[index]]..shuffle(random);
  }

  late final List<String> words;

  /// Indices of the hidden words.
  late final List<int> blanks;

  /// The user's answer per blank, null when empty.
  late final List<String?> filled;

  /// Shuffled words still available.
  late final List<String> bank;

  bool get playable => blanks.isNotEmpty;

  bool get solved {
    if (!playable) return false;
    for (var slot = 0; slot < blanks.length; slot++) {
      if (filled[slot] != words[blanks[slot]]) return false;
    }
    return true;
  }

  /// Blanks answered correctly so far.
  int get correctCount {
    var count = 0;
    for (var slot = 0; slot < blanks.length; slot++) {
      if (filled[slot] != null && filled[slot] == words[blanks[slot]]) count++;
    }
    return count;
  }

  /// The first empty blank, or null when every blank is filled.
  int? get nextEmptySlot {
    for (var slot = 0; slot < filled.length; slot++) {
      if (filled[slot] == null) return slot;
    }
    return null;
  }

  /// Words as shown: hidden positions show the answer or a dash.
  List<String> get displayWords {
    final byPosition = <int, int>{
      for (var slot = 0; slot < blanks.length; slot++) blanks[slot]: slot,
    };
    final result = <String>[];
    for (var index = 0; index < words.length; index++) {
      final slot = byPosition[index];
      result.add(slot == null ? words[index] : (filled[slot] ?? '____'));
    }
    return result;
  }

  /// Places [word] from the bank into [slot]. Returns false when the slot is
  /// filled or the word is not in the bank.
  bool place(int slot, String word) {
    if (slot < 0 || slot >= filled.length) return false;
    if (filled[slot] != null) return false;
    final bankIndex = bank.indexOf(word);
    if (bankIndex < 0) return false;
    bank.removeAt(bankIndex);
    filled[slot] = word;
    return true;
  }

  /// Empties [slot] and returns its word to the bank.
  void clear(int slot) {
    if (slot < 0 || slot >= filled.length) return;
    final word = filled[slot];
    if (word == null) return;
    filled[slot] = null;
    bank.add(word);
  }
}
