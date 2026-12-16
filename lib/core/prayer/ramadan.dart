/// Ramadan helpers: approximate start dates, a Khatm plan and a Taraweeh log.
///
/// The 1 Ramadan dates are arithmetic estimates: the Islamic calendar is
/// lunar and the actual start depends on the local moon sighting, so they can
/// shift by a day or two. The UI always labels them as approximate.
library;

/// Approximate start of a Ramadan.
class RamadanStart {
  const RamadanStart({required this.hijriYear, required this.start});

  final int hijriYear;

  /// Estimated 1 Ramadan (local midnight).
  final DateTime start;

  /// Ramadan lasts 29 or 30 days; the plan uses 30.
  DateTime get approximateEnd => start.add(const Duration(days: 30));
}

/// Small lookup table of 1 Ramadan dates, 2026-2030.
///
/// Two Ramadans fall in calendar year 2030 because the lunar year is shorter
/// than the solar year.
class RamadanCalendar {
  const RamadanCalendar._();

  static final List<RamadanStart> starts = <RamadanStart>[
    RamadanStart(hijriYear: 1447, start: DateTime(2026, 2, 18)),
    RamadanStart(hijriYear: 1448, start: DateTime(2027, 2, 8)),
    RamadanStart(hijriYear: 1449, start: DateTime(2028, 1, 28)),
    RamadanStart(hijriYear: 1450, start: DateTime(2029, 1, 16)),
    RamadanStart(hijriYear: 1451, start: DateTime(2030, 1, 6)),
    RamadanStart(hijriYear: 1452, start: DateTime(2030, 12, 26)),
  ];

  /// The Ramadan containing [date], if any.
  static RamadanStart? containing(DateTime date) {
    final day = _day(date);
    for (final entry in starts) {
      if (!day.isBefore(entry.start) && day.isBefore(entry.approximateEnd)) return entry;
    }
    return null;
  }

  /// The next Ramadan that starts after [date] (or null past the table).
  static RamadanStart? next(DateTime date) {
    final day = _day(date);
    for (final entry in starts) {
      if (entry.start.isAfter(day)) return entry;
    }
    return null;
  }

  /// Whole days until the next Ramadan, or null past the table.
  static int? daysUntil(DateTime date) {
    final nextStart = next(date);
    if (nextStart == null) return null;
    return nextStart.start.difference(_day(date)).inDays;
  }

  /// 1-based day of Ramadan, or null outside Ramadan.
  static int? dayOfRamadan(DateTime date) {
    final current = containing(date);
    if (current == null) return null;
    return _day(date).difference(current.start).inDays + 1;
  }

  static DateTime _day(DateTime date) => DateTime(date.year, date.month, date.day);
}

/// Verses per day needed to finish a Khatm in the remaining Ramadan days.
int khatmVersesPerDay({required int remainingVerses, required int daysLeft}) {
  if (remainingVerses <= 0) return 0;
  if (daysLeft <= 0) return remainingVerses;
  final perDay = (remainingVerses / daysLeft).ceil();
  return perDay < 1 ? 1 : perDay;
}

/// Verses read per day when planning the whole Qur'an over [daysLeft] days.
int khatmVersesPerDayForQuran({required int daysLeft, int totalVerses = 6236}) =>
    khatmVersesPerDay(remainingVerses: totalVerses, daysLeft: daysLeft);

/// Persisted Taraweeh record: rakahs prayed per Ramadan night (1-based).
class TaraweehLog {
  const TaraweehLog({this.rakahsByNight = const <int, int>{}});

  final Map<int, int> rakahsByNight;

  int get nights => rakahsByNight.length;

  int get totalRakahs => rakahsByNight.values.fold<int>(0, (sum, rakahs) => sum + rakahs);

  int rakahsOn(int night) => rakahsByNight[night] ?? 0;

  TaraweehLog withNight(int night, int rakahs) {
    final next = Map<int, int>.of(rakahsByNight);
    if (rakahs <= 0 || night < 1) {
      next.remove(night);
    } else {
      next[night] = rakahs;
    }
    return TaraweehLog(rakahsByNight: next);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'rakahsByNight': <String, int>{
          for (final entry in rakahsByNight.entries) '${entry.key}': entry.value,
        },
      };

  factory TaraweehLog.fromJson(Map<String, dynamic> json) {
    final raw = json['rakahsByNight'];
    if (raw is! Map) return const TaraweehLog();
    final parsed = <int, int>{};
    raw.forEach((key, value) {
      final night = int.tryParse('$key');
      final rakahs = value is num ? value.toInt() : int.tryParse('$value');
      if (night != null && rakahs != null && night > 0 && rakahs > 0) {
        parsed[night] = rakahs;
      }
    });
    return TaraweehLog(rakahsByNight: parsed);
  }
}
