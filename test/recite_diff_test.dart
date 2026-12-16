import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/presentation/screens/hifz/recite_diff.dart';

void main() {
  group('diffRecitation', () {
    test('ignores diacritics on an identical recitation', () {
      final diff = diffRecitation(
        expected: 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
        spoken: 'بسم الله الرحمن الرحيم',
      );
      expect(diff.words, hasLength(4));
      expect(
        diff.words.every((word) => word.status == ReciteWordStatus.matched),
        isTrue,
      );
      expect(diff.extraWords, isEmpty);
      expect(diff.accuracy, 1);
      expect(diff.perfect, isTrue);
    });

    test('marks a skipped word as missing', () {
      final diff = diffRecitation(
        expected: 'قل هو الله أحد',
        spoken: 'قل الله أحد',
      );
      expect(diff.words.map((word) => word.status), <ReciteWordStatus>[
        ReciteWordStatus.matched,
        ReciteWordStatus.missing,
        ReciteWordStatus.matched,
        ReciteWordStatus.matched,
      ]);
      expect(diff.matched, 3);
      expect(diff.missing, 1);
      expect(diff.total, 4);
      expect(diff.accuracy, 0.75);
      expect(diff.perfect, isFalse);
    });

    test('marks a wrong word as replaced and keeps the spoken form', () {
      final diff = diffRecitation(
        expected: 'قل هو الله أحد',
        spoken: 'قل هي الله أحد',
      );
      expect(diff.words[1].status, ReciteWordStatus.replaced);
      expect(diff.words[1].expected, 'هو');
      expect(diff.words[1].spoken, 'هي');
      expect(diff.replaced, 1);
    });

    test('collects extra spoken words in order', () {
      final diff = diffRecitation(
        expected: 'قل هو الله أحد',
        spoken: 'يا قل هو الله أحد',
      );
      expect(diff.extraWords, <String>['يا']);
      expect(diff.matched, 4);
    });

    test('handles an empty transcript', () {
      final diff = diffRecitation(expected: 'قل هو الله أحد', spoken: '');
      expect(diff.words, hasLength(4));
      expect(
        diff.words.every((word) => word.status == ReciteWordStatus.missing),
        isTrue,
      );
      expect(diff.accuracy, 0);
    });

    test('handles an empty expected verse', () {
      final diff = diffRecitation(expected: ' ', spoken: 'قل هو الله أحد');
      expect(diff.words, isEmpty);
      expect(diff.extraWords, hasLength(4));
      expect(diff.accuracy, 0);
    });

    test('keeps display spelling while comparing normalized forms', () {
      final diff = diffRecitation(expected: 'إِنَّ', spoken: 'ان');
      expect(diff.words.single.expected, 'إِنَّ');
      expect(diff.words.single.status, ReciteWordStatus.matched);
    });
  });
}
