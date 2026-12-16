import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/prayer/namaz_tracker.dart';
import 'package:noor_ai/core/prayer/prayer_times.dart';

/// A log with every prayer of [date] marked [status].
NamazLog completeDay(
  NamazLog log,
  DateTime date, [
  NamazStatus status = NamazStatus.prayed,
]) {
  var next = log;
  for (final prayer in namazPrayers) {
    next = next.withStatus(date, prayer, status);
  }
  return next;
}

void main() {
  group('date keys', () {
    test('round-trip through yyyy-MM-dd', () {
      final key = namazDateKey(DateTime(2026, 12, 16, 21, 30));
      expect(key, '2026-12-16');
      expect(namazDateFromKey(key), DateTime(2026, 12, 16));
    });

    test('reject malformed keys', () {
      expect(namazDateFromKey('2026-13-01'), isNull);
      expect(namazDateFromKey('2026-02-30'), isNull);
      expect(namazDateFromKey('not-a-date'), isNull);
      expect(namazDateFromKey('2026-1-1'), isNull);
    });
  });

  group('NamazDay', () {
    test('the five obligatory prayers exclude sunrise', () {
      expect(namazPrayers, hasLength(5));
      expect(namazPrayers, isNot(contains(Prayer.sunrise)));
    });

    test('counts offered, jamaat and missed separately', () {
      final day = const NamazDay()
          .withStatus(Prayer.fajr, NamazStatus.prayed)
          .withStatus(Prayer.dhuhr, NamazStatus.jamaat)
          .withStatus(Prayer.asr, NamazStatus.missed);
      expect(day.offeredCount, 2);
      expect(day.jamaatCount, 1);
      expect(day.missedCount, 1);
      expect(day.isComplete, isFalse);
    });

    test('is complete only when all five are offered', () {
      var day = const NamazDay();
      for (final prayer in namazPrayers) {
        expect(day.isComplete, isFalse);
        day = day.withStatus(prayer, NamazStatus.prayed);
      }
      expect(day.isComplete, isTrue);
      expect(day.offeredCount, 5);
    });

    test('clearing a status with null removes it', () {
      final day = const NamazDay()
          .withStatus(Prayer.isha, NamazStatus.jamaat)
          .withStatus(Prayer.isha, null);
      expect(day.statuses, isEmpty);
    });
  });

  group('NamazLog', () {
    test('empty days are dropped from the log', () {
      var log = completeDay(const NamazLog(), DateTime(2026, 12, 16));
      expect(log.isEmpty, isFalse);
      for (final prayer in namazPrayers) {
        log = log.withStatus(DateTime(2026, 12, 16), prayer, null);
      }
      expect(log.isEmpty, isTrue);
    });

    test('round-trips through JSON', () {
      final log = completeDay(const NamazLog(), DateTime(2026, 12, 16), NamazStatus.jamaat)
          .withStatus(DateTime(2026, 12, 15), Prayer.fajr, NamazStatus.missed);
      final restored = NamazLog.fromJson(log.toJson());
      expect(restored.days, hasLength(2));
      expect(
        restored.statusOf(DateTime(2026, 12, 16), Prayer.fajr),
        NamazStatus.jamaat,
      );
      expect(
        restored.statusOf(DateTime(2026, 12, 15), Prayer.fajr),
        NamazStatus.missed,
      );
      expect(restored.offeredTotal, log.offeredTotal);
      expect(restored.jamaatTotal, 5);
    });

    test('tolerates corrupt JSON', () {
      final restored = NamazLog.fromJson(<String, dynamic>{
        'days': <String, dynamic>{
          '2026-12-16': <String, dynamic>{
            'fajr': 'prayed',
            'sunrise': 'prayed',
            'bogus': 'prayed',
            'dhuhr': 'nope',
          },
          'bad-key': <String, dynamic>{'fajr': 'prayed'},
          '2026-12-15': 'not-a-map',
        },
      });
      expect(restored.days, hasLength(1));
      expect(restored.days['2026-12-16']!.statuses, hasLength(1));
      expect(restored.statusOf(DateTime(2026, 12, 16), Prayer.fajr), NamazStatus.prayed);
      expect(NamazLog.fromJson(<String, dynamic>{'days': 42}).isEmpty, isTrue);
    });
  });

  group('streaks', () {
    final today = DateTime(2026, 12, 16);

    test('empty log has no streak', () {
      expect(namazStreak(const NamazLog(), today), 0);
      expect(bestNamazStreak(const NamazLog()), 0);
    });

    test('a complete today counts and continues backwards', () {
      final log = completeDay(
        completeDay(const NamazLog(), today),
        DateTime(2026, 12, 15),
      );
      expect(namazStreak(log, today), 2);
    });

    test('an incomplete today falls back to yesterday', () {
      final log = completeDay(
        completeDay(const NamazLog(), DateTime(2026, 12, 15)),
        DateTime(2026, 12, 14),
      );
      expect(namazStreak(log, today), 2);
    });

    test('a gap resets the streak', () {
      final log = completeDay(
        completeDay(const NamazLog(), today),
        DateTime(2026, 12, 13),
      );
      expect(namazStreak(log, today), 1);
    });

    test('best streak is the longest run, not the current one', () {
      var log = const NamazLog();
      for (final day in <int>[1, 2, 3, 5, 6]) {
        log = completeDay(log, DateTime(2026, 12, day));
      }
      expect(bestNamazStreak(log), 3);
      expect(namazStreak(log, DateTime(2026, 12, 6)), 2);
    });
  });

  group('weekly report', () {
    final today = DateTime(2026, 12, 16);

    test('covers seven days ending today', () {
      final report = namazWeekReport(const NamazLog(), today);
      expect(report.days, hasLength(7));
      expect(report.days.first, DateTime(2026, 12, 10));
      expect(report.days.last, DateTime(2026, 12, 16));
      expect(report.offeredTotal, 0);
      expect(report.percent, 0);
    });

    test('summarises offered, jamaat, missed and complete days', () {
      var log = completeDay(const NamazLog(), today);
      log = log
          .withStatus(DateTime(2026, 12, 13), Prayer.fajr, NamazStatus.prayed)
          .withStatus(DateTime(2026, 12, 13), Prayer.dhuhr, NamazStatus.jamaat)
          .withStatus(DateTime(2026, 12, 13), Prayer.asr, NamazStatus.missed);
      final report = namazWeekReport(log, today);
      expect(report.offeredTotal, 7);
      expect(report.jamaatTotal, 1);
      expect(report.missed, 1);
      expect(report.completeDays, 1);
      expect(report.percent, closeTo(7 / 35, 1e-9));
      expect(report.offeredFor(Prayer.fajr), 2);
      expect(report.jamaatFor(Prayer.dhuhr), 1);
      expect(report.offeredFor(Prayer.asr), 1);
    });

    test('ignores days outside the window', () {
      final log = completeDay(const NamazLog(), DateTime(2026, 12, 9));
      expect(namazWeekReport(log, today).offeredTotal, 0);
    });
  });
}
