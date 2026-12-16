import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/presentation/screens/hifz/revision_intervals.dart';

void main() {
  group('RevisionIntervals', () {
    test('accepts only strictly ascending non-empty lists', () {
      expect(RevisionIntervals.isAscending(const <int>[1, 3, 7]), isTrue);
      expect(RevisionIntervals.isAscending(const <int>[1, 1, 7]), isFalse);
      expect(RevisionIntervals.isAscending(const <int>[7, 3, 1]), isFalse);
      expect(RevisionIntervals.isAscending(const <int>[]), isFalse);
    });

    test('adds positive values in ascending order and ignores duplicates', () {
      expect(RevisionIntervals.add(const <int>[1, 7], 3), <int>[1, 3, 7]);
      expect(RevisionIntervals.add(const <int>[1, 3], 3), <int>[1, 3]);
      expect(RevisionIntervals.add(const <int>[1, 3], 0), <int>[1, 3]);
      expect(RevisionIntervals.add(const <int>[1, 3], -2), <int>[1, 3]);
    });

    test('removes out-of-range indices safely', () {
      expect(RevisionIntervals.removeAt(const <int>[1, 3, 7], 1), <int>[1, 7]);
      expect(RevisionIntervals.removeAt(const <int>[1, 3], 5), <int>[1, 3]);
    });

    test('moves entries one step without touching the bounds', () {
      expect(RevisionIntervals.moveUp(const <int>[1, 3, 7], 2), <int>[1, 7, 3]);
      expect(RevisionIntervals.moveDown(const <int>[1, 3, 7], 0), <int>[3, 1, 7]);
      expect(RevisionIntervals.moveUp(const <int>[1, 3], 0), <int>[1, 3]);
      expect(RevisionIntervals.moveDown(const <int>[1, 3], 1), <int>[1, 3]);
    });
  });
}
