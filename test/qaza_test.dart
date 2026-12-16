import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/prayer/qaza.dart';

void main() {
  group('QazaCounts', () {
    test('starts empty and adds per prayer', () {
      const empty = QazaCounts();
      expect(empty.isEmpty, isTrue);
      final one = empty.add('fajr', 2);
      expect(one.of('fajr'), 2);
      expect(empty.of('fajr'), 0, reason: 'immutable');
      expect(one.prayerTotal, 2);
      expect(one.total, 2);
    });

    test('never goes below zero and drops zero entries', () {
      final counts = const QazaCounts().add('asr', 1).add('asr', -5);
      expect(counts.of('asr'), 0);
      expect(counts.prayers, isEmpty);
    });

    test('clamps at the maximum', () {
      expect(const QazaCounts().add('isha', qazaMaxCount + 50).of('isha'), qazaMaxCount);
    });

    test('ignores unknown prayer names', () {
      expect(const QazaCounts().add('tahajjud', 3).prayers, isEmpty);
    });

    test('fasts count separately', () {
      final counts = const QazaCounts().addFasts(3).add('fajr', 1);
      expect(counts.fasts, 3);
      expect(counts.prayerTotal, 1);
      expect(counts.total, 4);
      expect(counts.addFasts(-9).fasts, 0);
    });

    test('round-trips through JSON and drops junk', () {
      final counts = const QazaCounts().add('maghrib', 2).addFasts(4);
      final restored = QazaCounts.fromJson(counts.toJson());
      expect(restored.of('maghrib'), 2);
      expect(restored.fasts, 4);

      final junk = QazaCounts.fromJson(<String, dynamic>{
        'prayers': <String, dynamic>{'fajr': 2, 'bogus': 5, 'asr': -1, 'isha': 'x'},
        'fasts': -3,
      });
      expect(junk.prayers, <String, int>{'fajr': 2});
      expect(junk.fasts, 0);
    });
  });
}
