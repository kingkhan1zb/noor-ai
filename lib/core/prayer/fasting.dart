/// Pure logic for the Sunnah fasting tracker.
///
/// A Gregorian day is mapped to the Hijri date with [HijriCalendar] and then
/// checked against the well-known recommended fasts:
///
/// * Mondays and Thursdays (Jami' at-Tirmidhi 747, 745)
/// * the "white days" (Ayyam al-Beed), 13–15 of each Hijri month
///   (Sunan an-Nasa'i 2423)
/// * Ashura, 10 Muharram (Sahih Muslim 1162)
/// * Arafah, 9 Dhu al-Hijjah (Sahih Muslim 1162)
/// * Ramadan, whose fast is obligatory (Qur'an 2:183–185)
///
/// Fasting is prohibited on Eid al-Fitr, Eid al-Adha and the days of Tashriq
/// (11–13 Dhu al-Hijjah), so those days are never recommended here.
///
/// This file has no Flutter or plugin imports so it can be unit tested on the
/// Dart VM. The completed-day log is serialisable; the screen persists it in
/// SharedPreferences under its own key.
library;

import 'hijri_calendar.dart';

/// Kinds of recommended fasts the tracker recognises.
enum RecommendedFastKind {
  /// Monday or Thursday.
  mondayThursday,

  /// 13–15 of the Hijri month ("white days").
  ayyamAlBeed,

  /// 10 Muharram.
  ashura,

  /// 9 Dhu al-Hijjah.
  arafah,

  /// Any day of Ramadan.
  ramadan,
}

/// A day that carries at least one recommended fast.
class RecommendedFast {
  const RecommendedFast({required this.date, required this.kinds});

  /// Local midnight of the day.
  final DateTime date;
  final Set<RecommendedFastKind> kinds;

  bool has(RecommendedFastKind kind) => kinds.contains(kind);

  @override
  String toString() => 'RecommendedFast($date, ${kinds.map((kind) => kind.name).join('+')})';
}

/// Normalises [date] to local midnight so two times of the same day compare
/// equal as map keys.
DateTime fastingDay(DateTime date) => DateTime(date.year, date.month, date.day);

/// Stable `yyyy-MM-dd` key used by the persisted log.
String fastingDateKey(DateTime date) {
  final day = fastingDay(date);
  final month = day.month.toString().padLeft(2, '0');
  final dayOfMonth = day.day.toString().padLeft(2, '0');
  return '${day.year.toString().padLeft(4, '0')}-$month-$dayOfMonth';
}

/// Parses a [fastingDateKey] back to local midnight, or null when malformed.
DateTime? fastingDateFromKey(String key) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(key);
  if (match == null) return null;
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  final parsed = DateTime(year, month, day);
  if (parsed.year != year || parsed.month != month || parsed.day != day) return null;
  return parsed;
}

/// True on the two Eids and the days of Tashriq, when fasting is prohibited.
bool isFastingProhibited(DateTime day) {
  final hijri = HijriCalendar.fromGregorian(day);
  if (hijri.month == 10 && hijri.day == 1) return true; // Eid al-Fitr.
  if (hijri.month == 12 && hijri.day >= 10 && hijri.day <= 13) return true; // Eid al-Adha + Tashriq.
  return false;
}

/// Everything that makes [day] a recommended fast, empty when none applies.
Set<RecommendedFastKind> recommendedFastKinds(DateTime day) {
  final date = fastingDay(day);
  if (isFastingProhibited(date)) return const <RecommendedFastKind>{};
  final hijri = HijriCalendar.fromGregorian(date);
  final kinds = <RecommendedFastKind>{};
  if (date.weekday == DateTime.monday || date.weekday == DateTime.thursday) {
    kinds.add(RecommendedFastKind.mondayThursday);
  }
  if (hijri.day >= 13 && hijri.day <= 15) {
    kinds.add(RecommendedFastKind.ayyamAlBeed);
  }
  if (hijri.month == 1 && hijri.day == 10) {
    kinds.add(RecommendedFastKind.ashura);
  }
  if (hijri.month == 12 && hijri.day == 9) {
    kinds.add(RecommendedFastKind.arafah);
  }
  if (hijri.month == 9) {
    kinds.add(RecommendedFastKind.ramadan);
  }
  return kinds;
}

/// True when [day] carries at least one recommended fast.
bool isRecommendedFastDay(DateTime day) => recommendedFastKinds(day).isNotEmpty;

/// The first recommended fast on or after [from] (400 days covers a Hijri
/// year, so a result is always found).
RecommendedFast? nextRecommendedFast(DateTime from, {int lookAheadDays = 400}) {
  final start = fastingDay(from);
  for (var offset = 0; offset <= lookAheadDays; offset++) {
    final date = DateTime(start.year, start.month, start.day + offset);
    final kinds = recommendedFastKinds(date);
    if (kinds.isNotEmpty) return RecommendedFast(date: date, kinds: kinds);
  }
  return null;
}

/// Every recommended fast in a Gregorian month, in date order.
List<RecommendedFast> recommendedFastsInMonth(int year, int month) {
  final days = DateTime(year, month + 1, 0).day;
  return <RecommendedFast>[
    for (var day = 1; day <= days; day++)
      if (recommendedFastKinds(DateTime(year, month, day)).isNotEmpty)
        RecommendedFast(
          date: DateTime(year, month, day),
          kinds: recommendedFastKinds(DateTime(year, month, day)),
        ),
  ];
}

/// Monday as the first day of the week.
DateTime startOfWeek(DateTime day) {
  final date = fastingDay(day);
  return DateTime(date.year, date.month, date.day - (date.weekday - 1));
}

/// The completed-day log: a set of `yyyy-MM-dd` keys.
class FastingLog {
  const FastingLog([this._days = const <String, bool>{}]);

  final Map<String, bool> _days;

  bool isCompleted(DateTime day) => _days[fastingDateKey(day)] ?? false;

  int get completedCount => _days.values.where((completed) => completed).length;

  Set<String> get completedKeys => <String>{
        for (final entry in _days.entries)
          if (entry.value) entry.key,
      };

  /// A copy with [day] marked completed or cleared.
  FastingLog withDay(DateTime day, bool completed) {
    final next = Map<String, bool>.of(_days);
    final key = fastingDateKey(day);
    if (completed) {
      next[key] = true;
    } else {
      next.remove(key);
    }
    return FastingLog(next);
  }

  /// Completed days inside a Gregorian month.
  int completedInMonth(int year, int month) {
    var count = 0;
    for (final key in completedKeys) {
      final date = fastingDateFromKey(key);
      if (date != null && date.year == year && date.month == month) count++;
    }
    return count;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        for (final entry in _days.entries)
          if (entry.value) entry.key: true,
      };

  factory FastingLog.fromJson(Object? json) {
    if (json is! Map) return const FastingLog();
    final days = <String, bool>{};
    for (final entry in json.entries) {
      final key = entry.key;
      final value = entry.value;
      if (key is String && value == true && fastingDateFromKey(key) != null) {
        days[key] = true;
      }
    }
    return FastingLog(days);
  }
}

/// Consecutive recommended fast days completed, counting backwards from
/// [today].
///
/// Only recommended days count, so the Monday → Thursday sequence is not
/// broken by the days in between. When today is recommended but not yet
/// marked, the streak is measured from the previous recommended day so it is
/// not lost before the day ends.
int currentFastStreak(FastingLog log, DateTime today, {int maxLookBackDays = 3660}) {
  var cursor = fastingDay(today);
  if (isRecommendedFastDay(cursor) && !log.isCompleted(cursor)) {
    cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
  }
  var streak = 0;
  var checked = 0;
  while (checked < maxLookBackDays) {
    checked++;
    if (isRecommendedFastDay(cursor)) {
      if (!log.isCompleted(cursor)) break;
      streak++;
    }
    cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
  }
  return streak;
}
