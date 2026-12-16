import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/domain/services/mutashabihat.dart';

void main() {
  group('normalizeArabicWords', () {
    test('strips harakat and waqf marks', () {
      expect(normalizeArabicWords('بِسْمِ اللَّهِ'), <String>['بسم', 'الله']);
      expect(normalizeArabicWords('مُحَمَّـــد'), <String>['محمد']);
      expect(normalizeArabicWords('۞ ٱلْحَمْدُ ۖ'), <String>['الحمد']);
    });

    test('folds alef, ya and ta-marbuta variants', () {
      expect(normalizeArabicWords('إِنَّ'), <String>['ان']);
      expect(normalizeArabicWords('رَحْمَةٌ'), <String>['رحمه']);
      expect(normalizeArabicWords('عَلَىٰ'), <String>['علي']);
      expect(normalizeArabicWords('آمَنُوا'), <String>['امنوا']);
    });

    test('drops tokens without letters', () {
      expect(normalizeArabicWords('ۖ ١٢٣ ۗ'), isEmpty);
    });
  });

  group('tokenSequenceSimilarity', () {
    final target = normalizeArabicWords('قل هو الله أحد');

    test('identical verses score 1', () {
      expect(tokenSequenceSimilarity(target, target), 1);
    });

    test('one changed word still scores high', () {
      final changed = normalizeArabicWords('قل هو الله الصمد');
      expect(tokenSequenceSimilarity(target, changed), greaterThan(0.7));
      expect(tokenSequenceSimilarity(target, changed), lessThan(1));
    });

    test('unrelated verses score low', () {
      final other = normalizeArabicWords('بسم الله الرحمن الرحيم');
      expect(tokenSequenceSimilarity(target, other), lessThan(0.4));
    });

    test('empty input scores 0', () {
      expect(tokenSequenceSimilarity(const <String>[], target), 0);
      expect(tokenSequenceSimilarity(target, const <String>[]), 0);
    });
  });

  group('passesMutashabihatPrefilter', () {
    final target = normalizeArabicWords('قل هو الله أحد');

    test('rejects very different lengths', () {
      expect(
        passesMutashabihatPrefilter(target, normalizeArabicWords('قل')),
        isFalse,
      );
    });

    test('requires a shared first or last token', () {
      expect(
        passesMutashabihatPrefilter(target, normalizeArabicWords('الله الصمد')),
        isFalse,
      );
      expect(
        passesMutashabihatPrefilter(
          target,
          normalizeArabicWords('قل يا أيها الكافرون'),
        ),
        isTrue,
      );
    });
  });

  group('rankSimilarVerses', () {
    final candidates = <MutashabihCandidate>[
      MutashabihCandidate(reference: '112:2', text: 'الله الصمد'),
      MutashabihCandidate(reference: '112:1', text: 'قل هو الله أحد'),
      MutashabihCandidate(reference: '109:1', text: 'قل يا أيها الكافرون'),
      MutashabihCandidate(reference: '1:1', text: 'بسم الله الرحمن الرحيم'),
    ];

    test('orders the most similar verse first', () {
      final ranked = rankSimilarVerses(
        'قل هو الله أحد',
        candidates,
        threshold: 0.2,
      );
      expect(ranked.first.candidate.reference, '112:1');
      expect(ranked.first.score, 1);
      expect(ranked.map((hit) => hit.candidate.reference), <String>[
        '112:1',
        '109:1',
      ]);
    });

    test('honours the threshold', () {
      final ranked = rankSimilarVerses(
        'قل هو الله أحد',
        candidates,
        threshold: 0.9,
      );
      expect(ranked, hasLength(1));
      expect(ranked.single.candidate.reference, '112:1');
    });

    test('honours the limit', () {
      final ranked = rankSimilarVerses(
        'قل هو الله أحد',
        candidates,
        threshold: 0.2,
        limit: 1,
      );
      expect(ranked, hasLength(1));
    });

    test('skips the prefiltered length mismatch even with threshold 0', () {
      final ranked = rankSimilarVerses('قل هو الله أحد', <MutashabihCandidate>[
        MutashabihCandidate(reference: 'x:1', text: 'قل'),
      ], threshold: 0);
      expect(ranked, isEmpty);
    });

    test('returns nothing for an empty target', () {
      expect(rankSimilarVerses('   ', candidates), isEmpty);
    });
  });

  group('MutashabihMatch', () {
    const a = MutashabihMatch(
      reference: '2:255',
      otherReference: '2:256',
      otherArabic: 'الله لا إله إلا هو الحي القيوم',
      score: 0.8,
    );
    const b = MutashabihMatch(
      reference: '2:256',
      otherReference: '2:255',
      otherArabic: 'الله لا إله إلا هو الحي القيوم',
      score: 0.8,
    );

    test('pair key is order independent', () {
      expect(a.pairKey, b.pairKey);
    });

    test('preview keeps short verses and truncates long ones', () {
      expect(a.preview, 'الله لا إله إلا هو الحي القيوم');
      const long = MutashabihMatch(
        reference: '1:1',
        otherReference: '1:2',
        otherArabic: 'one two three four five six seven eight nine ten',
        score: 0.7,
      );
      expect(long.preview.endsWith('…'), isTrue);
      expect(long.preview.split(' ').length, 9);
    });
  });
}
