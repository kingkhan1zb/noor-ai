import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/data/sources/word_by_word_source.dart';
import 'package:noor_ai/presentation/screens/hifz/vocab_srs.dart';

VocabCard _card(String key) => VocabCard(
  key: key,
  arabic: key,
  meaning: 'meaning',
  transliteration: 'transliteration',
  count: 1,
  exampleReference: '1:1',
);

void main() {
  final now = DateTime(2026, 5, 10, 15, 30);

  group('VocabCardState', () {
    test('a fresh card is due immediately', () {
      final state = VocabCardState.initial(now);
      expect(state.isDue(now), isTrue);
      expect(state.repetitions, 0);
      expect(state.intervalDays, 0);
    });

    test('good grows the interval 1 → 3 → ease-based', () {
      final first = VocabCardState.initial(now).review(VocabGrade.good, now);
      expect(first.repetitions, 1);
      expect(first.intervalDays, 1);
      expect(first.dueAt, DateTime(2026, 5, 11));
      expect(first.isDue(now), isFalse);

      final second = first.review(VocabGrade.good, now);
      expect(second.repetitions, 2);
      expect(second.intervalDays, 3);
      expect(second.dueAt, DateTime(2026, 5, 13));

      final third = second.review(VocabGrade.good, now);
      expect(third.repetitions, 3);
      expect(third.intervalDays, 8); // 3 days × 2.5 ease
      expect(third.dueAt, DateTime(2026, 5, 18));
    });

    test('easy starts at two days and raises the ease', () {
      final state = VocabCardState.initial(now).review(VocabGrade.easy, now);
      expect(state.repetitions, 1);
      expect(state.intervalDays, 2);
      expect(state.dueAt, DateTime(2026, 5, 12));
      expect(state.ease, greaterThan(2.5));
    });

    test('again lapses the card and retries in ten minutes', () {
      final learned = VocabCardState.initial(now)
          .review(VocabGrade.good, now)
          .review(VocabGrade.good, now);
      final lapsed = learned.review(VocabGrade.again, now);
      expect(lapsed.repetitions, 0);
      expect(lapsed.intervalDays, 0);
      expect(lapsed.lapses, 1);
      expect(lapsed.dueAt, now.add(const Duration(minutes: 10)));
      expect(lapsed.ease, lessThan(learned.ease));
    });

    test('ease stays within bounds', () {
      var state = VocabCardState.initial(now);
      for (var i = 0; i < 20; i++) {
        state = state.review(VocabGrade.again, now);
      }
      expect(state.ease, VocabCardState.minEase);
      for (var i = 0; i < 20; i++) {
        state = state.review(VocabGrade.easy, now);
      }
      expect(state.ease, VocabCardState.maxEase);
    });

    test('round-trips through JSON', () {
      final state = VocabCardState.initial(now)
          .review(VocabGrade.good, now)
          .review(VocabGrade.easy, now);
      final restored = VocabCardState.fromJson(state.toJson());
      expect(restored.dueAt, state.dueAt);
      expect(restored.ease, state.ease);
      expect(restored.intervalDays, state.intervalDays);
      expect(restored.repetitions, state.repetitions);
      expect(restored.lapses, state.lapses);
    });
  });

  group('advanceStreak', () {
    test('same day keeps the streak', () {
      expect(advanceStreak(streak: 4, lastDay: '2026-05-10', now: now), 4);
    });

    test('yesterday extends the streak', () {
      expect(advanceStreak(streak: 4, lastDay: '2026-05-09', now: now), 5);
    });

    test('a gap restarts the streak', () {
      expect(advanceStreak(streak: 4, lastDay: '2026-05-01', now: now), 1);
      expect(advanceStreak(streak: 0, lastDay: null, now: now), 1);
    });
  });

  group('dueSession', () {
    test('puts due cards first, then unseen, and caps the batch', () {
      final deck = <VocabCard>[_card('a'), _card('b'), _card('c'), _card('d')];
      final states = <String, VocabCardState>{
        'a': VocabCardState(dueAt: now.subtract(const Duration(days: 2))),
        'b': VocabCardState(dueAt: now.add(const Duration(days: 2))),
        'c': VocabCardState(dueAt: now.subtract(const Duration(days: 1))),
      };
      final session = dueSession(deck, states, now, size: 3);
      expect(session.map((card) => card.key), <String>['a', 'c', 'd']);
    });

    test('empty when everything is scheduled in the future', () {
      final deck = <VocabCard>[_card('a')];
      final states = <String, VocabCardState>{
        'a': VocabCardState(dueAt: now.add(const Duration(days: 3))),
      };
      expect(dueSession(deck, states, now), isEmpty);
    });
  });

  group('buildVocabDeck', () {
    final data = <String, List<WordByWordEntry>>{
      '1:1': <WordByWordEntry>[
        const WordByWordEntry(
          arabic: 'بِسْمِ',
          meaning: 'In the name',
          transliteration: "bis'mi",
        ),
        const WordByWordEntry(
          arabic: 'اللَّهِ',
          meaning: 'Allah',
          transliteration: 'l-lahi',
        ),
      ],
      '1:2': <WordByWordEntry>[
        const WordByWordEntry(
          arabic: 'بِسْمِ',
          meaning: 'In (the) name',
          transliteration: "bis'mi",
        ),
      ],
      '1:3': <WordByWordEntry>[
        const WordByWordEntry(
          arabic: 'بِسْمِ',
          meaning: 'In the name',
          transliteration: "bis'mi",
        ),
        const WordByWordEntry(
          arabic: 'الرَّحْمَٰنِ',
          meaning: 'the Most Merciful',
          transliteration: 'l-rahmani',
        ),
        const WordByWordEntry(arabic: 'وَ', meaning: '', transliteration: 'wa'),
      ],
    };

    test('aggregates identical words and keeps the most common meaning', () {
      final deck = buildVocabDeck(data);
      final bism = deck.first;
      expect(bism.key, 'بسم');
      expect(bism.arabic, 'بِسْمِ');
      expect(bism.count, 3);
      expect(bism.meaning, 'In the name');
      expect(bism.transliteration, "bis'mi");
      expect(bism.exampleReference, '1:1');
    });

    test('sorts by frequency and honours the limit', () {
      final deck = buildVocabDeck(data);
      expect(deck.first.key, 'بسم');
      expect(buildVocabDeck(data, limit: 1), hasLength(1));
    });

    test('drops words without any stored meaning', () {
      final deck = buildVocabDeck(data);
      expect(deck.any((card) => card.key == 'و'), isFalse);
    });
  });
}
