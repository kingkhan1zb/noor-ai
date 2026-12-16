import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/prayer/fasting.dart';
import 'package:noor_ai/core/prayer/hijri_calendar.dart';

DateTime previousDay(DateTime day) => DateTime(day.year, day.month, day.day - 1);

/// The [count] most recent recommended fast days at or before [from],
/// newest first.
List<DateTime> recentRecommendedDays(DateTime from, int count) {
  final days = <DateTime>[];
  var cursor = DateTime(from.year, from.month, from.day);
  while (days.length < count) {
    if (isRecommendedFastDay(cursor)) days.add(cursor);
    cursor = previousDay(cursor);
  }
  return days;
}

void main() {
  group('date keys', () {
    test('round-trip through yyyy-MM-dd', () {
      final date = DateTime(2026, 12, 16, 21, 30);
      final key = fastingDateKey(date);
      expect(key, '2026-12-16');
      expect(fastingDateFromKey(key), DateTime(2026, 12, 16));
    });

    test('reject malformed keys', () {
      expect(fastingDateFromKey('2026-13-01'), isNull);
      expect(fastingDateFromKey('2026-02-30'), isNull);
      expect(fastingDateFromKey('not-a-date'), isNull);
      expect(fastingDateFromKey('2026-1-1'), isNull);
    });
  });

  group('recommended fasts', () {
    // 14 December 2026 is a Monday, 17 December a Thursday.
    test('Mondays and Thursdays are recommended', () {
      expect(recommendedFastKinds(DateTime(2026, 12, 14)), contains(RecommendedFastKind.mondayThursday));
      expect(recommendedFastKinds(DateTime(2026, 12, 17)), contains(RecommendedFastKind.mondayThursday));
      expect(
        recommendedFastKinds(DateTime(2026, 12, 16)),
        isNot(contains(RecommendedFastKind.mondayThursday)),
      );
    });

    test('the white days are 13-15 of the Hijri month', () {
      for (final day in <int>[13, 14, 15]) {
        final date = HijriCalendar.toGregorian(HijriDate(1448, 7, day));
        expect(
          recommendedFastKinds(date),
          contains(RecommendedFastKind.ayyamAlBeed),
          reason: '13-15 Rajab 1448, day $day',
        );
      }
      final sixteenth = HijriCalendar.toGregorian(const HijriDate(1448, 7, 16));
      expect(recommendedFastKinds(sixteenth), isNot(contains(RecommendedFastKind.ayyamAlBeed)));
    });

    test('Ashura is 10 Muharram', () {
      final ashura = HijriCalendar.toGregorian(const HijriDate(1448, 1, 10));
      expect(recommendedFastKinds(ashura), contains(RecommendedFastKind.ashura));
      expect(
        recommendedFastKinds(HijriCalendar.toGregorian(const HijriDate(1448, 1, 11))),
        isNot(contains(RecommendedFastKind.ashura)),
      );
    });

    test('Arafah is 9 Dhu al-Hijjah', () {
      final arafah = HijriCalendar.toGregorian(const HijriDate(1448, 12, 9));
      expect(recommendedFastKinds(arafah), contains(RecommendedFastKind.arafah));
    });

    test('every Ramadan day is recommended', () {
      final ramadan = HijriCalendar.toGregorian(const HijriDate(1448, 9, 5));
      expect(recommendedFastKinds(ramadan), contains(RecommendedFastKind.ramadan));
    });

    test('Eids and the days of Tashriq are never recommended', () {
      final prohibited = <HijriDate>[
        const HijriDate(1448, 10, 1), // Eid al-Fitr.
        const HijriDate(1448, 12, 10), // Eid al-Adha.
        const HijriDate(1448, 12, 11), // Tashriq.
        const HijriDate(1448, 12, 12),
        const HijriDate(1448, 12, 13), // Would otherwise be a white day.
      ];
      for (final hijri in prohibited) {
        final date = HijriCalendar.toGregorian(hijri);
        expect(isFastingProhibited(date), isTrue, reason: '$hijri');
        expect(recommendedFastKinds(date), isEmpty, reason: '$hijri');
      }
    });

    test('nextRecommendedFast finds the first upcoming day', () {
      final from = DateTime(2026, 1, 1);
      final next = nextRecommendedFast(from);
      expect(next, isNotNull);
      expect(next!.date.isBefore(from), isFalse);
      for (var day = from; day.isBefore(next.date); day = DateTime(day.year, day.month, day.day + 1)) {
        expect(isRecommendedFastDay(day), isFalse);
      }
      expect(isRecommendedFastDay(next.date), isTrue);
    });

    test('recommendedFastsInMonth matches the day-by-day check', () {
      final fasts = recommendedFastsInMonth(2026, 12);
      final manual = <DateTime>[
        for (var day = 1; day <= 31; day++)
          if (isRecommendedFastDay(DateTime(2026, 12, day))) DateTime(2026, 12, day),
      ];
      expect(fasts.map((fast) => fast.date), manual);
    });

    test('startOfWeek returns Monday', () {
      expect(startOfWeek(DateTime(2026, 12, 16)), DateTime(2026, 12, 14));
      expect(startOfWeek(DateTime(2026, 12, 14)), DateTime(2026, 12, 14));
      expect(startOfWeek(DateTime(2026, 12, 20)), DateTime(2026, 12, 14));
    });
  });

  group('FastingLog', () {
    test('marks and clears days', () {
      final day = DateTime(2026, 12, 17);
      final log = const FastingLog().withDay(day, true);
      expect(log.isCompleted(day), isTrue);
      expect(log.completedCount, 1);
      expect(log.withDay(day, false).isCompleted(day), isFalse);
      expect(log.withDay(day, false).completedCount, 0);
    });

    test('round-trips through JSON and drops junk', () {
      final log = const FastingLog()
          .withDay(DateTime(2026, 12, 14), true)
          .withDay(DateTime(2026, 12, 17), true);
      final restored = FastingLog.fromJson(log.toJson());
      expect(restored.completedKeys, log.completedKeys);

      final junk = FastingLog.fromJson(<String, dynamic>{
        '2026-12-14': true,
        'not-a-date': true,
        '2026-12-15': false,
        '42': true,
      });
      expect(junk.completedKeys, <String>{'2026-12-14'});
      expect(FastingLog.fromJson(null).completedCount, 0);
    });

    test('counts completed days in a month', () {
      final log = const FastingLog()
          .withDay(DateTime(2026, 12, 14), true)
          .withDay(DateTime(2026, 12, 17), true)
          .withDay(DateTime(2027, 1, 4), true);
      expect(log.completedInMonth(2026, 12), 2);
      expect(log.completedInMonth(2027, 1), 1);
    });
  });

  group('streak', () {
    test('counts consecutive completed recommended days', () {
      final days = recentRecommendedDays(DateTime(2026, 12, 17), 3);
      final log = days.fold(const FastingLog(), (log, day) => log.withDay(day, true));
      expect(currentFastStreak(log, days.first), 3);
    });

    test('an unmarked today does not erase yesterday’s streak', () {
      final days = recentRecommendedDays(DateTime(2026, 12, 17), 3);
      final log = days.skip(1).fold(const FastingLog(), (log, day) => log.withDay(day, true));
      expect(currentFastStreak(log, days.first), 2);
    });

    test('a gap ends the streak', () {
      final days = recentRecommendedDays(DateTime(2026, 12, 17), 4);
      final log = const FastingLog()
          .withDay(days[0], true)
          .withDay(days[2], true)
          .withDay(days[3], true);
      expect(currentFastStreak(log, days.first), 1);
    });

    test('an empty log has no streak', () {
      expect(currentFastStreak(const FastingLog(), DateTime(2026, 12, 17)), 0);
    });
  });
}
