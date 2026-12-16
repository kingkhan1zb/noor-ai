import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/prayer/hijri_calendar.dart';

void main() {
  group('Hijri ↔ Gregorian · published dates', () {
    // Widely published Umm al-Qura / Saudi announced conversions that the
    // arithmetic calendar reproduces exactly: 1 Ramadan, 1 Shawwal (Eid
    // al-Fitr), 1 Dhu al-Hijjah and 10 Dhu al-Hijjah (Eid al-Adha).
    final pairs = <List<int>>[
      <int>[2024, 3, 11, 1445, 9, 1],
      <int>[2024, 4, 10, 1445, 10, 1],
      <int>[2025, 3, 1, 1446, 9, 1],
      <int>[2026, 2, 18, 1447, 9, 1],
      <int>[2026, 3, 20, 1447, 10, 1],
      <int>[2026, 5, 27, 1447, 12, 10],
    ];

    for (final pair in pairs) {
      final gregorian = DateTime(pair[0], pair[1], pair[2]);
      final hijri = HijriDate(pair[3], pair[4], pair[5]);
      test('$gregorian is $hijri', () {
        expect(HijriCalendar.fromGregorian(gregorian), hijri);
        expect(HijriCalendar.toGregorian(hijri), gregorian);
      });
    }

    test('the epoch: 1 Muharram 1 AH is 19 July 622 (proleptic Gregorian)', () {
      // 16 July 622 in the Julian calendar, used by the arithmetic algorithm.
      expect(HijriCalendar.toGregorian(const HijriDate(1, 1, 1)), DateTime(622, 7, 19));
      expect(HijriCalendar.fromGregorian(DateTime(622, 7, 19)), const HijriDate(1, 1, 1));
    });

    test('the time of day is ignored', () {
      expect(
        HijriCalendar.fromGregorian(DateTime(2026, 2, 18, 23, 59, 59)),
        const HijriDate(1447, 9, 1),
      );
    });
  });

  group('round trip', () {
    test('every day from 1900 to 2100 survives Gregorian → Hijri → Gregorian', () {
      var date = DateTime.utc(1900);
      final end = DateTime.utc(2100, 12, 31);
      var checked = 0;
      while (!date.isAfter(end)) {
        final hijri = HijriCalendar.fromGregorian(date);
        final back = HijriCalendar.toGregorian(hijri);
        expect(
          back,
          DateTime(date.year, date.month, date.day),
          reason: '$date converted to $hijri and back to $back',
        );
        date = DateTime.utc(date.year, date.month, date.day + 1);
        checked++;
      }
      expect(checked, greaterThan(70000));
    });
  });

  group('month lengths', () {
    test('months are 29 or 30 days and years are 354 or 355', () {
      for (var year = 1400; year <= 1500; year++) {
        var total = 0;
        for (var month = 1; month <= 12; month++) {
          final length = HijriCalendar.monthLength(year, month);
          expect(length, anyOf(29, 30), reason: '$year-$month was $length days');
          total += length;
        }
        expect(total, anyOf(354, 355), reason: 'year $year was $total days');
        expect(total, HijriCalendar.isLeapYear(year) ? 355 : 354);
      }
    });

    test('a 30-year cycle has 11 leap years', () {
      var leaps = 0;
      for (var year = 1401; year <= 1430; year++) {
        if (HijriCalendar.isLeapYear(year)) leaps++;
      }
      expect(leaps, 11);
    });

    test('Ramadan 1447 lasts 30 days', () {
      expect(HijriCalendar.monthLength(1447, 9), 30);
    });
  });

  group('names and helpers', () {
    test('month names in English and Arabic', () {
      expect(HijriCalendar.monthNameEnglish(1), 'Muharram');
      expect(HijriCalendar.monthNameEnglish(9), 'Ramadan');
      expect(HijriCalendar.monthNameArabic(9), 'رمضان');
      expect(HijriCalendar.monthNameArabic(12), 'ذو الحجة');
      expect(HijriCalendar.englishMonths, hasLength(12));
      expect(HijriCalendar.arabicMonths, hasLength(12));
      expect(() => HijriCalendar.monthNameEnglish(13), throwsRangeError);
    });

    test('HijriDate exposes the month, weekday and Gregorian day', () {
      final date = HijriDate.fromGregorian(DateTime(2026, 2, 18));
      expect(date, const HijriDate(1447, 9, 1));
      expect(date.monthLength, 30);
      expect(date.monthNameEnglish, 'Ramadan');
      expect(date.monthNameArabic, 'رمضان');
      expect(date.weekday, DateTime(2026, 2, 18).weekday);
      expect(date.toGregorian(), DateTime(2026, 2, 18));
    });

    test('HijriDate orders chronologically', () {
      expect(const HijriDate(1447, 9, 1).compareTo(const HijriDate(1447, 10, 1)), lessThan(0));
      expect(const HijriDate(1448, 1, 1).compareTo(const HijriDate(1447, 12, 30)), greaterThan(0));
      expect(const HijriDate(1447, 9, 1), const HijriDate(1447, 9, 1));
    });
  });
}
