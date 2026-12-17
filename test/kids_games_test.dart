import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/learning/kids_games.dart';

void main() {
  group('LetterMatchGame', () {
    test('builds two cards per letter and shuffles', () {
      final game = LetterMatchGame(pairs: 3, letters: <String>['ا', 'ب', 'ت'], random: Random(1));
      expect(game.cards, hasLength(6));
      expect(game.cards.toSet(), <String>{'ا', 'ب', 'ت'});
      expect(game.totalPairs, 3);
    });

    test('clamps the pairs to the available letters', () {
      final game = LetterMatchGame(pairs: 99, letters: <String>['ا', 'ب'], random: Random(1));
      expect(game.totalPairs, 2);
    });

    test('matches a pair and ignores repeats', () {
      final game = LetterMatchGame(pairs: 2, letters: <String>['ا', 'ب'], random: Random(2));
      final first = game.cards.indexOf('ا');
      final second = game.cards.lastIndexOf('ا');
      expect(game.flip(first), MatchFlip.first);
      expect(game.flip(second), MatchFlip.secondMatch);
      expect(game.matched, containsAll(<int>[first, second]));
      expect(game.moves, 1);
      expect(game.flip(first), MatchFlip.ignored, reason: 'already matched');
      expect(game.flip(-1), MatchFlip.ignored);
      expect(game.flip(99), MatchFlip.ignored);
    });

    test('a mismatch stays until cleared and a new tap also clears it', () {
      final game = LetterMatchGame(pairs: 3, letters: <String>['ا', 'ب', 'ت'], random: Random(3));
      final a = game.cards.indexOf('ا');
      final b = game.cards.indexOf('ب');
      game.flip(a);
      expect(game.flip(b), MatchFlip.secondMismatch);
      expect(game.flipped, hasLength(2));
      game.clearMismatch();
      expect(game.flipped, isEmpty);

      game.flip(a);
      game.flip(b);
      final t = game.cards.indexOf('ت');
      expect(game.flip(t), MatchFlip.first);
      expect(game.flipped, <int>[t], reason: 'the old mismatch was cleared');
    });

    test('finishes after every pair is matched', () {
      final game = LetterMatchGame(pairs: 2, letters: <String>['ا', 'ب'], random: Random(4));
      for (final letter in <String>['ا', 'ب']) {
        game.flip(game.cards.indexOf(letter));
        game.flip(game.cards.lastIndexOf(letter));
      }
      expect(game.finished, isTrue);
      expect(game.matchedPairs, 2);
    });
  });

  group('DuaMemoriseRound', () {
    const arabic = 'بسم الله الرحمن الرحيم';

    test('hides every other word and starts empty', () {
      final round = DuaMemoriseRound(arabic: arabic, blankEvery: 2, random: Random(1));
      expect(round.words, <String>['بسم', 'الله', 'الرحمن', 'الرحيم']);
      expect(round.blanks, <int>[1, 3]);
      expect(round.filled, <String?>[null, null]);
      expect(round.playable, isTrue);
      expect(round.solved, isFalse);
      expect(round.displayWords, <String>['بسم', '____', 'الرحمن', '____']);
      expect(round.bank, hasLength(2));
    });

    test('correct answers solve the round', () {
      final round = DuaMemoriseRound(arabic: arabic, blankEvery: 2, random: Random(1));
      expect(round.place(0, 'الله'), isTrue);
      expect(round.place(0, 'الرحيم'), isFalse, reason: 'slot filled');
      expect(round.place(1, 'الرحيم'), isTrue);
      expect(round.solved, isTrue);
      expect(round.correctCount, 2);
      expect(round.nextEmptySlot, isNull);
      expect(round.displayWords, <String>['بسم', 'الله', 'الرحمن', 'الرحيم']);
    });

    test('wrong answers are kept but not counted as correct', () {
      final round = DuaMemoriseRound(arabic: arabic, blankEvery: 2, random: Random(1));
      expect(round.place(0, 'الرحيم'), isTrue);
      expect(round.correctCount, 0);
      expect(round.solved, isFalse);
      expect(round.place(1, 'الله'), isTrue);
      expect(round.correctCount, 0);
      expect(round.solved, isFalse);
    });

    test('clearing returns the word to the bank', () {
      final round = DuaMemoriseRound(arabic: arabic, blankEvery: 2, random: Random(1));
      round.place(0, 'الله');
      final bankSize = round.bank.length;
      round.clear(0);
      expect(round.filled[0], isNull);
      expect(round.bank, hasLength(bankSize + 1));
      round.clear(0); // already empty: no-op
      expect(round.bank, hasLength(bankSize + 1));
    });

    test('a single word has no playable round', () {
      final round = DuaMemoriseRound(arabic: 'الله', blankEvery: 2);
      expect(round.playable, isFalse);
      expect(round.solved, isFalse);
    });
  });
}
