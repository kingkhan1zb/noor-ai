import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/prayer/duas.dart';
import 'package:noor_ai/core/prayer/prayer_times.dart';
import 'package:noor_ai/core/prayer/qibla.dart';
import 'package:noor_ai/core/prayer/ramadan.dart';

/// Asserts two clock times are within [minutes] of each other.
void expectWithinMinutes(DateTime actual, DateTime expected, int minutes) {
  final difference = actual.difference(expected).inSeconds.abs() / 60;
  expect(
    difference,
    lessThanOrEqualTo(minutes),
    reason: 'expected ~$expected, got $actual (${difference.toStringAsFixed(1)} min off)',
  );
}

void main() {
  group('prayer times · Makkah reference', () {
    // Reference: Aladhan.com Umm al-Qura timings for 21.4225 N, 39.8262 E
    // (Asia/Riyadh, UTC+3) on 15 January 2026: Fajr 05:41 · Sunrise 07:01 ·
    // Dhuhr 12:30 · Asr 15:37 · Maghrib 17:59 · Isha 19:29.
    final times = const PrayerTimeCalculator(method: PrayerCalculationMethod.ummAlQura).compute(
      date: DateTime(2026, 1, 15),
      latitude: 21.4225,
      longitude: 39.8262,
      utcOffset: const Duration(hours: 3),
    );

    test('matches published Umm al-Qura times within a few minutes', () {
      expectWithinMinutes(times.fajr, DateTime(2026, 1, 15, 5, 41), 4);
      expectWithinMinutes(times.sunrise, DateTime(2026, 1, 15, 7, 1), 4);
      expectWithinMinutes(times.dhuhr, DateTime(2026, 1, 15, 12, 30), 4);
      expectWithinMinutes(times.asr, DateTime(2026, 1, 15, 15, 37), 4);
      expectWithinMinutes(times.maghrib, DateTime(2026, 1, 15, 17, 59), 4);
      expectWithinMinutes(times.isha, DateTime(2026, 1, 15, 19, 29), 4);
    });

    test('keeps the prayers in order', () {
      final ordered = times.ordered.map((entry) => entry.value).toList();
      for (var i = 1; i < ordered.length; i++) {
        expect(ordered[i].isAfter(ordered[i - 1]), isTrue);
      }
    });

    test('the Hanafi Asr is later than the Shafi Asr', () {
      final hanafi = const PrayerTimeCalculator(
        method: PrayerCalculationMethod.ummAlQura,
        madhab: AsrMadhab.hanafi,
      ).compute(
        date: DateTime(2026, 1, 15),
        latitude: 21.4225,
        longitude: 39.8262,
        utcOffset: const Duration(hours: 3),
      );
      expect(hanafi.asr.isAfter(times.asr), isTrue);
    });
  });

  group('prayer times · conventions', () {
    final date = DateTime(2026, 6, 21);
    const latitude = 51.5074;
    const longitude = -0.1278;
    const offset = Duration(hours: 1);

    PrayerTimes computeWith(HighLatitudeRule rule) => const PrayerTimeCalculator(
          highLatitudeRule: HighLatitudeRule.angleBased,
        ).compute(
          date: date,
          latitude: latitude,
          longitude: longitude,
          utcOffset: offset,
          highLatitudeOverride: rule,
        );

    test('high latitude adjustment pulls Fajr and Isha into the night', () {
      final none = computeWith(HighLatitudeRule.none);
      final middle = computeWith(HighLatitudeRule.middleOfNight);
      final seventh = computeWith(HighLatitudeRule.seventhOfNight);
      // London in June never reaches the 18° twilight angle, so the raw
      // calculation falls back to an angle-based portion of the night.
      expect(middle.fajr.isBefore(none.fajr), isTrue);
      expect(middle.isha.isBefore(none.isha), isTrue);
      // The middle-of-night rule puts both prayers at the midpoint.
      expect(middle.fajr.difference(middle.isha).inMinutes.abs(), lessThanOrEqualTo(2));
      // One seventh of the night is shorter than half of it.
      expect(seventh.fajr.isAfter(middle.fajr), isTrue);
      expect(seventh.isha.isAfter(middle.isha), isTrue);
      // ... and shorter than the angle-based portion used as the fallback.
      expect(seventh.fajr.isAfter(none.fajr), isTrue);
      expect(seventh.isha.isBefore(none.isha), isTrue);
    });

    test('monthly table covers every day of the month', () {
      final month = const PrayerTimeCalculator().computeMonth(
        year: 2026,
        month: 2,
        latitude: 21.4225,
        longitude: 39.8262,
        utcOffset: const Duration(hours: 3),
      );
      expect(month.length, 28);
      expect(month.first.date.day, 1);
      expect(month.last.date.day, 28);
    });

    test('rejects out-of-range coordinates', () {
      expect(
        () => const PrayerTimeCalculator().compute(
          date: DateTime(2026, 1, 1),
          latitude: 120,
          longitude: 0,
        ),
        throwsArgumentError,
      );
    });
  });

  group('qibla', () {
    test('bearing from London points south-east', () {
      expect(qiblaBearing(51.5074, -0.1278), closeTo(118.99, 0.5));
    });

    test('bearing from Cairo', () {
      expect(qiblaBearing(30.0444, 31.2357), closeTo(136.14, 0.5));
    });

    test('bearing is normalised to 0..360', () {
      for (final location in <List<double>>[
        <double>[51.5074, -0.1278],
        <double>[40.7128, -74.006],
        <double>[-6.2088, 106.8456],
        <double>[-33.8688, 151.2093],
      ]) {
        final bearing = qiblaBearing(location[0], location[1]);
        expect(bearing, greaterThanOrEqualTo(0));
        expect(bearing, lessThan(360));
      }
    });

    test('distance to the Kaaba', () {
      expect(distanceToKaabaKm(21.4225, 39.8262), closeTo(0, 0.5));
      expect(distanceToKaabaKm(24.4672, 39.6111), closeTo(339.27, 5));
      expect(distanceToKaabaKm(51.5074, -0.1278), closeTo(4793.78, 20));
    });

    test('bearing difference wraps around north', () {
      expect(bearingDifference(350, 10), closeTo(20, 0.001));
      expect(bearingDifference(10, 350), closeTo(-20, 0.001));
      expect(bearingDifference(90, 90), closeTo(0, 0.001));
    });
  });

  group('ramadan', () {
    test('finds the Ramadan containing a date', () {
      expect(RamadanCalendar.containing(DateTime(2026, 3, 1))?.hijriYear, 1447);
      expect(RamadanCalendar.containing(DateTime(2026, 1, 1)), isNull);
    });

    test('counts down to the next Ramadan', () {
      expect(RamadanCalendar.next(DateTime(2026, 1, 1))?.hijriYear, 1447);
      expect(RamadanCalendar.daysUntil(DateTime(2026, 1, 1)), 48);
      expect(RamadanCalendar.daysUntil(DateTime(2026, 2, 18)), greaterThan(300));
    });

    test('numbers the days of Ramadan', () {
      expect(RamadanCalendar.dayOfRamadan(DateTime(2026, 2, 18)), 1);
      expect(RamadanCalendar.dayOfRamadan(DateTime(2026, 2, 19, 23, 30)), 2);
      expect(RamadanCalendar.dayOfRamadan(DateTime(2026, 1, 1)), isNull);
    });

    test('start dates move earlier every lunar year', () {
      final starts = RamadanCalendar.starts;
      for (var i = 1; i < starts.length; i++) {
        final gap = starts[i].start.difference(starts[i - 1].start).inDays;
        expect(gap, inInclusiveRange(300, 360));
      }
    });
  });

  group('khatm plan', () {
    test('rounds partial verses up', () {
      expect(khatmVersesPerDay(remainingVerses: 600, daysLeft: 30), 20);
      expect(khatmVersesPerDay(remainingVerses: 601, daysLeft: 30), 21);
    });

    test('handles edge cases', () {
      expect(khatmVersesPerDay(remainingVerses: 0, daysLeft: 10), 0);
      expect(khatmVersesPerDay(remainingVerses: 100, daysLeft: 0), 100);
      expect(khatmVersesPerDayForQuran(daysLeft: 29), (6236 / 29).ceil());
    });
  });

  group('taraweeh log', () {
    test('records and totals nights', () {
      final log = const TaraweehLog().withNight(1, 20).withNight(2, 8);
      expect(log.nights, 2);
      expect(log.totalRakahs, 28);
      expect(log.rakahsOn(1), 20);
      expect(log.withNight(2, 0).nights, 1);
    });

    test('round-trips through JSON', () {
      final log = const TaraweehLog().withNight(3, 20);
      final restored = TaraweehLog.fromJson(log.toJson());
      expect(restored.rakahsByNight, log.rakahsByNight);
      expect(TaraweehLog.fromJson(<String, dynamic>{}).nights, 0);
    });
  });

  group('duas library', () {
    test('parses entries and falls back to the first translation', () {
      final duas = parseDuas('''
        {"duas": [
          {"id": "a", "category": "quran", "title": {"en": "One", "ur": "ایک"},
           "arabic": "رَبِّ", "transliteration": "Rabbi",
           "translation": {"en": "My Lord", "ur": "اے میرے رب"}, "source": "Qur'an 1:1"}
        ]}
      ''');
      expect(duas, hasLength(1));
      expect(duas.first.title(urdu: true), 'ایک');
      expect(duas.first.translation(urdu: false), 'My Lord');
      expect(duas.first.matches('lord'), isTrue);
      expect(duas.first.matches('missing'), isFalse);
    });

    test('ignores malformed input', () {
      expect(parseDuas('not json'), isEmpty);
      expect(parseDuas('{"duas": "nope"}'), isEmpty);
    });
  });
}
