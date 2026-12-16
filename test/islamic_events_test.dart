import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/prayer/hijri_calendar.dart';
import 'package:noor_ai/core/prayer/islamic_events.dart';

void main() {
  group('next occurrence', () {
    test('Ashura is 10 Muharram and rolls to the next Hijri year', () {
      final ashura1448 = HijriCalendar.toGregorian(const HijriDate(1448, 1, 10));
      final onDay = nextIslamicEvent(IslamicEvent.ashura, ashura1448);
      expect(onDay.gregorian, ashura1448);
      expect(onDay.hijri, const HijriDate(1448, 1, 10));

      final nextDay = nextIslamicEvent(
        IslamicEvent.ashura,
        DateTime(ashura1448.year, ashura1448.month, ashura1448.day + 1),
      );
      expect(nextDay.hijri.year, 1449);
      expect(nextDay.hijri.month, 1);
      expect(nextDay.hijri.day, 10);
    });

    test('Arafah is 9 Dhu al-Hijjah', () {
      final arafah = HijriCalendar.toGregorian(const HijriDate(1448, 12, 9));
      final occurrence = nextIslamicEvent(IslamicEvent.arafah, arafah);
      expect(occurrence.hijri, const HijriDate(1448, 12, 9));
      expect(occurrence.gregorian, arafah);
    });

    test('Ayyam al-Beed finds the next 13th, wrapping the Hijri year', () {
      final thirteenth = HijriCalendar.toGregorian(const HijriDate(1448, 5, 13));
      expect(nextIslamicEvent(IslamicEvent.ayyamAlBeed, thirteenth).gregorian, thirteenth);

      final fourteenth = DateTime(thirteenth.year, thirteenth.month, thirteenth.day + 1);
      final next = nextIslamicEvent(IslamicEvent.ayyamAlBeed, fourteenth);
      expect(next.hijri, const HijriDate(1448, 6, 13));

      final lateDhulHijjah = HijriCalendar.toGregorian(const HijriDate(1448, 12, 20));
      final wrapped = nextIslamicEvent(IslamicEvent.ayyamAlBeed, lateDhulHijjah);
      expect(wrapped.hijri, const HijriDate(1449, 1, 13));
    });

    test('the occurrence is never before the requested day', () {
      for (final event in IslamicEvent.values) {
        for (final day in <DateTime>[
          DateTime(2026, 1, 1),
          DateTime(2026, 6, 15),
          DateTime(2026, 12, 17),
        ]) {
          final occurrence = nextIslamicEvent(event, day);
          expect(
            occurrence.gregorian.isBefore(DateTime(day.year, day.month, day.day)),
            isFalse,
            reason: '${event.name} from $day',
          );
        }
      }
    });
  });

  group('EventReminderSettings', () {
    test('toggles and round-trips', () {
      var settings = const EventReminderSettings();
      expect(settings.isEnabled(IslamicEvent.ashura), isFalse);
      settings = settings.toggle(IslamicEvent.ashura);
      expect(settings.isEnabled(IslamicEvent.ashura), isTrue);
      final restored = EventReminderSettings.fromJson(settings.toJson());
      expect(restored.isEnabled(IslamicEvent.ashura), isTrue);
      expect(settings.toggle(IslamicEvent.ashura).isEnabled(IslamicEvent.ashura), isFalse);
    });

    test('drops unknown event names', () {
      final restored = EventReminderSettings.fromJson(<String, dynamic>{
        'enabled': <dynamic>['ashura', 'bogus', 5],
      });
      expect(restored.enabled, <IslamicEvent>{IslamicEvent.ashura});
    });
  });
}
