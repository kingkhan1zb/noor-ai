/// Islamic event dates (Ayyam al-Beed, Ashura, Arafah) derived from the
/// existing arithmetic Hijri calendar, plus the local reminder settings.
///
/// The calendar is an estimate: the real month start depends on local moon
/// sighting, so the UI labels the date as approximate.
///
/// No Flutter imports, so it runs on the Dart VM in unit tests.
library;

import 'hijri_calendar.dart';

/// Events offered by the reminder screen.
enum IslamicEvent { ayyamAlBeed, ashura, arafah }

/// One upcoming occurrence of an event.
class IslamicEventOccurrence {
  const IslamicEventOccurrence({
    required this.event,
    required this.hijri,
    required this.gregorian,
  });

  final IslamicEvent event;
  final HijriDate hijri;

  /// Local midnight.
  final DateTime gregorian;
}

/// The Hijri day an event falls on. [hijriMonth] only matters for the
/// monthly Ayyam al-Beed.
HijriDate islamicEventHijriDate(
  IslamicEvent event, {
  required int hijriYear,
  required int hijriMonth,
}) =>
    switch (event) {
      IslamicEvent.ayyamAlBeed => HijriDate(hijriYear, hijriMonth, 13),
      IslamicEvent.ashura => HijriDate(hijriYear, 1, 10),
      IslamicEvent.arafah => HijriDate(hijriYear, 12, 9),
    };

/// The next occurrence of [event] on or after the start of [from]'s day.
IslamicEventOccurrence nextIslamicEvent(IslamicEvent event, DateTime from) {
  final today = DateTime(from.year, from.month, from.day);
  final hijri = HijriCalendar.fromGregorian(today);
  var year = hijri.year;
  var month = hijri.month;
  if (event == IslamicEvent.ayyamAlBeed) {
    var candidate = HijriCalendar.toGregorian(HijriDate(year, month, 13));
    if (candidate.isBefore(today)) {
      month++;
      if (month > 12) {
        month = 1;
        year++;
      }
      candidate = HijriCalendar.toGregorian(HijriDate(year, month, 13));
    }
    return IslamicEventOccurrence(
      event: event,
      hijri: HijriDate(year, month, 13),
      gregorian: candidate,
    );
  }
  final monthOfEvent = event == IslamicEvent.ashura ? 1 : 12;
  final dayOfEvent = event == IslamicEvent.ashura ? 10 : 9;
  var candidate = HijriCalendar.toGregorian(HijriDate(year, monthOfEvent, dayOfEvent));
  if (candidate.isBefore(today)) {
    year++;
    candidate = HijriCalendar.toGregorian(HijriDate(year, monthOfEvent, dayOfEvent));
  }
  return IslamicEventOccurrence(
    event: event,
    hijri: HijriDate(year, monthOfEvent, dayOfEvent),
    gregorian: candidate,
  );
}

/// Which event reminders are switched on. Persisted by the screen under
/// `noor_event_reminders`.
class EventReminderSettings {
  const EventReminderSettings([this.enabled = const <IslamicEvent>{}]);

  final Set<IslamicEvent> enabled;

  bool isEnabled(IslamicEvent event) => enabled.contains(event);

  EventReminderSettings toggle(IslamicEvent event) {
    final next = Set<IslamicEvent>.from(enabled);
    if (!next.remove(event)) next.add(event);
    return EventReminderSettings(next);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'version': 1,
        'enabled': enabled.map((event) => event.name).toList()..sort(),
      };

  factory EventReminderSettings.fromJson(Map<String, dynamic> json) {
    final enabled = <IslamicEvent>{};
    for (final item in (json['enabled'] as List<dynamic>? ?? const <dynamic>[])) {
      for (final event in IslamicEvent.values) {
        if (event.name == item) enabled.add(event);
      }
    }
    return EventReminderSettings(enabled);
  }
}
