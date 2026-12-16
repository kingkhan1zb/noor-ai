import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/data/sources/word_by_word_source.dart';

void main() {
  const entries = <WordByWordEntry>[
    WordByWordEntry(arabic: 'بسم', meaning: 'In (the) name', transliteration: "bis'mi"),
    WordByWordEntry(arabic: 'الله', meaning: '(of) Allah', transliteration: 'l-lahi'),
  ];

  group('alignVerseWords', () {
    test('pairs each token with the entry at the same index', () {
      final words = alignVerseWords('بسم الله', entries);
      expect(words.map((word) => word.text), <String>['بسم', 'الله']);
      expect(words.map((word) => word.entry?.meaning), <String>['In (the) name', '(of) Allah']);
      expect(verseWordsAligned('بسم الله', entries), isTrue);
    });

    test('keeps every token when the stored list is shorter', () {
      final words = alignVerseWords('بسم الله الرحمن الرحيم', entries);
      expect(words, hasLength(4));
      expect(words[0].hasEntry, isTrue);
      expect(words[1].hasEntry, isTrue);
      expect(words[2].entry, isNull);
      expect(words[3].entry, isNull);
      expect(verseWordsAligned('بسم الله الرحمن الرحيم', entries), isFalse);
    });

    test('collapses extra whitespace and ignores surplus entries', () {
      final words = alignVerseWords('  بسم   الله  ', entries);
      expect(words, hasLength(2));
      expect(words[0].text, 'بسم');
      expect(words[1].text, 'الله');
    });
  });
}
