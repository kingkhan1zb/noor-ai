/// Pure logic for the Namaz tracker.
///
/// The five obligatory prayers are logged per day as offered (individually or
/// in jamaat) or missed. From that log this file derives the current and best
/// streaks and a rolling seven-day report.
///
/// This file has no Flutter or plugin imports so it can be unit tested on the
/// Dart VM. The log is serialisable; the screen persists it in
/// SharedPreferences under its own key (`noor_worship_namaz_log`), next to the
/// fasting log and never inside the shared worship settings.
library;

import 'prayer_times.dart';

/// How one prayer of a day was performed.
enum NamazStatus {
  /// Prayed alone.
  prayed,

  /// Prayed in congregation.
  jamaat,

  /// The time passed without praying.
  missed,
}

extension NamazStatusInfo on NamazStatus {
  /// True for [NamazStatus.prayed] and [NamazStatus.jamaat].
  bool get isOffered => this != NamazStatus.missed;
}

/// The five obligatory prayers, sunrise excluded, in their daily order.
final List<Prayer> namazPrayers =
    Prayer.values.where((prayer) => prayer.isPrayer).toList(growable: false);

/// Normalises [date] to local midnight so two times of the same day compare
/// equal as map keys.
DateTime namazDay(DateTime date) => DateTime(date.year, date.month, date.day);

/// Stable `yyyy-MM-dd` key used by the persisted log.
String namazDateKey(DateTime date) {
  final day = namazDay(date);
  final month = day.month.toString().padLeft(2, '0');
  final dayOfMonth = day.day.toString().padLeft(2, '0');
  return '${day.year.toString().padLeft(4, '0')}-$month-$dayOfMonth';
}

/// Parses a [namazDateKey] back to local midnight, or null when malformed.
DateTime? namazDateFromKey(String key) {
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

/// One day of the log: a status per prayer, empty when nothing was marked.
class NamazDay {
  const NamazDay([this.statuses = const <Prayer, NamazStatus>{}]);

  final Map<Prayer, NamazStatus> statuses;

  NamazStatus? statusOf(Prayer prayer) => statuses[prayer];

  /// True when every obligatory prayer was offered (alone or in jamaat).
  bool get isComplete =>
      namazPrayers.every((prayer) => statuses[prayer]?.isOffered ?? false);

  int get offeredCount =>
      namazPrayers.where((prayer) => statuses[prayer]?.isOffered ?? false).length;

  int get jamaatCount =>
      namazPrayers.where((prayer) => statuses[prayer] == NamazStatus.jamaat).length;

  int get missedCount =>
      namazPrayers.where((prayer) => statuses[prayer] == NamazStatus.missed).length;

  /// A copy with [prayer] set to [status]; null clears it.
  NamazDay withStatus(Prayer prayer, NamazStatus? status) {
    final next = Map<Prayer, NamazStatus>.from(statuses);
    if (status == null) {
      next.remove(prayer);
    } else {
      next[prayer] = status;
    }
    return NamazDay(next);
  }

  Map<String, String> toJson() => <String, String>{
        for (final entry in statuses.entries) entry.key.name: entry.value.name,
      };

  /// Tolerant parser: unknown prayers and statuses are skipped.
  factory NamazDay.fromJson(Map<String, dynamic> json) {
    final statuses = <Prayer, NamazStatus>{};
    for (final entry in json.entries) {
      Prayer? prayer;
      for (final item in namazPrayers) {
        if (item.name == entry.key) prayer = item;
      }
      if (prayer == null) continue;
      NamazStatus? status;
      for (final item in NamazStatus.values) {
        if (item.name == entry.value) status = item;
      }
      if (status == null) continue;
      statuses[prayer] = status;
    }
    return NamazDay(statuses);
  }
}

/// The whole tracker log, keyed by [namazDateKey].
class NamazLog {
  const NamazLog([this.days = const <String, NamazDay>{}]);

  final Map<String, NamazDay> days;

  bool get isEmpty => days.isEmpty;

  /// Every offered prayer ever logged.
  int get offeredTotal =>
      days.values.fold(0, (sum, day) => sum + day.offeredCount);

  int get jamaatTotal => days.values.fold(0, (sum, day) => sum + day.jamaatCount);

  NamazDay day(DateTime date) => days[namazDateKey(date)] ?? const NamazDay();

  NamazStatus? statusOf(DateTime date, Prayer prayer) => day(date).statusOf(prayer);

  /// A copy with one prayer set (or cleared with null). Empty days are dropped
  /// so the stored JSON stays small.
  NamazLog withStatus(DateTime date, Prayer prayer, NamazStatus? status) {
    final key = namazDateKey(date);
    final next = day(date).withStatus(prayer, status);
    final map = Map<String, NamazDay>.from(days);
    if (next.statuses.isEmpty) {
      map.remove(key);
    } else {
      map[key] = next;
    }
    return NamazLog(map);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'version': 1,
        'days': <String, dynamic>{
          for (final entry in days.entries) entry.key: entry.value.toJson(),
        },
      };

  /// Tolerant parser for older or partially corrupt payloads.
  factory NamazLog.fromJson(Map<String, dynamic> json) {
    final rawDays = json['days'];
    if (rawDays is! Map) return const NamazLog();
    final days = <String, NamazDay>{};
    for (final entry in rawDays.entries) {
      final key = entry.key is String ? entry.key as String : '';
      if (namazDateFromKey(key) == null) continue;
      final value = entry.value;
      if (value is! Map) continue;
      final day = NamazDay.fromJson(Map<String, dynamic>.from(value));
      if (day.statuses.isNotEmpty) days[key] = day;
    }
    return NamazLog(days);
  }
}

/// Consecutive complete days ending today, or yesterday when today is not
/// complete yet (so a mid-day streak is not shown as zero).
int namazStreak(NamazLog log, DateTime today) {
  var cursor = namazDay(today);
  if (!log.day(cursor).isComplete) {
    cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
  }
  var streak = 0;
  while (log.day(cursor).isComplete) {
    streak++;
    cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
  }
  return streak;
}

/// Longest run of consecutive complete days in the whole log.
int bestNamazStreak(NamazLog log) {
  final dates = <DateTime>[
    for (final key in log.days.keys)
      if (namazDateFromKey(key) case final date? when log.days[key]!.isComplete) date,
  ]..sort();
  var best = 0;
  var run = 0;
  DateTime? previous;
  for (final date in dates) {
    final prior = previous;
    final consecutive =
        prior != null && namazDay(date).difference(namazDay(prior)).inDays == 1;
    run = consecutive ? run + 1 : 1;
    if (run > best) best = run;
    previous = date;
  }
  return best;
}

/// Rolling seven-day summary ending today.
class NamazWeekReport {
  const NamazWeekReport({
    required this.days,
    required this.offered,
    required this.jamaat,
    required this.missed,
    required this.completeDays,
  });

  /// Seven dates, oldest first, ending today.
  final List<DateTime> days;

  /// Offered prayers (alone or jamaat) per prayer over the week.
  final Map<Prayer, int> offered;

  /// Jamaat prayers per prayer over the week.
  final Map<Prayer, int> jamaat;

  /// Prayers explicitly marked missed over the week.
  final int missed;

  /// Days on which all five prayers were offered.
  final int completeDays;

  int get totalSlots => days.length * namazPrayers.length;

  int get offeredTotal => offered.values.fold(0, (sum, count) => sum + count);

  int get jamaatTotal => jamaat.values.fold(0, (sum, count) => sum + count);

  double get percent => totalSlots == 0 ? 0 : offeredTotal / totalSlots;

  int offeredFor(Prayer prayer) => offered[prayer] ?? 0;

  int jamaatFor(Prayer prayer) => jamaat[prayer] ?? 0;
}

/// Builds the [NamazWeekReport] for the seven days ending on [today].
NamazWeekReport namazWeekReport(NamazLog log, DateTime today) {
  final end = namazDay(today);
  final days = <DateTime>[
    for (var offset = 6; offset >= 0; offset--)
      DateTime(end.year, end.month, end.day - offset),
  ];
  final offered = <Prayer, int>{for (final prayer in namazPrayers) prayer: 0};
  final jamaat = <Prayer, int>{for (final prayer in namazPrayers) prayer: 0};
  var missed = 0;
  var completeDays = 0;
  for (final date in days) {
    final day = log.day(date);
    if (day.isComplete) completeDays++;
    missed += day.missedCount;
    for (final prayer in namazPrayers) {
      final status = day.statusOf(prayer);
      if (status == null) continue;
      if (status.isOffered) offered[prayer] = offered[prayer]! + 1;
      if (status == NamazStatus.jamaat) jamaat[prayer] = jamaat[prayer]! + 1;
    }
  }
  return NamazWeekReport(
    days: days,
    offered: offered,
    jamaat: jamaat,
    missed: missed,
    completeDays: completeDays,
  );
}
