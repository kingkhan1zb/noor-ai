/// Islamic habits and weekly goals.
///
/// Purely local: the screen persists this in SharedPreferences under
/// `noor_habits_v1`. A habit is a user-named practice with a weekly goal; each
/// day is either kept or not. Streaks count consecutive kept days.
///
/// No Flutter imports, so it runs on the Dart VM in unit tests.
library;

/// `yyyy-MM-dd` key for a day.
String habitDateKey(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year.toString().padLeft(4, '0')}-$month-$day';
}

/// Local midnight for [date].
DateTime habitDay(DateTime date) => DateTime(date.year, date.month, date.day);

/// Monday of the week containing [date].
DateTime habitWeekStart(DateTime date) {
  final day = habitDay(date);
  return DateTime(day.year, day.month, day.day - (day.weekday - 1));
}

/// One user-defined habit.
class Habit {
  const Habit({
    required this.id,
    required this.name,
    this.goalPerWeek = 7,
    this.createdAt,
  });

  final String id;
  final String name;

  /// Days per week the user aims for (1..7).
  final int goalPerWeek;
  final DateTime? createdAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'goalPerWeek': goalPerWeek,
        'createdAt': createdAt?.toIso8601String(),
      };

  static Habit? fromJson(Object? value) {
    if (value is! Map) return null;
    final id = value['id'] as String?;
    final name = (value['name'] as String? ?? '').trim();
    if (id == null || id.isEmpty || name.isEmpty) return null;
    final goal = value['goalPerWeek'] is num
        ? (value['goalPerWeek'] as num).toInt()
        : 7;
    return Habit(
      id: id,
      name: name,
      goalPerWeek: goal < 1 ? 1 : (goal > 7 ? 7 : goal),
      createdAt: DateTime.tryParse(value['createdAt'] as String? ?? ''),
    );
  }
}

/// All habits plus the days each one was kept.
class HabitsState {
  const HabitsState({
    this.habits = const <Habit>[],
    this.checks = const <String, Set<String>>{},
  });

  final List<Habit> habits;

  /// Habit id to kept day keys.
  final Map<String, Set<String>> checks;

  bool get isEmpty => habits.isEmpty;

  Set<String> checksFor(String habitId) => checks[habitId] ?? const <String>{};

  bool isDone(String habitId, DateTime day) =>
      checksFor(habitId).contains(habitDateKey(day));

  HabitsState toggle(String habitId, DateTime day) {
    final key = habitDateKey(day);
    final days = Set<String>.from(checksFor(habitId));
    if (!days.remove(key)) days.add(key);
    final next = <String, Set<String>>{...checks};
    if (days.isEmpty) {
      next.remove(habitId);
    } else {
      next[habitId] = days;
    }
    return HabitsState(habits: habits, checks: next);
  }

  HabitsState add(Habit habit) => HabitsState(habits: <Habit>[...habits, habit], checks: checks);

  HabitsState remove(String habitId) => HabitsState(
        habits: <Habit>[for (final habit in habits) if (habit.id != habitId) habit],
        checks: <String, Set<String>>{
          for (final entry in checks.entries)
            if (entry.key != habitId) entry.key: entry.value,
        },
      );

  /// Days kept in the week containing [day].
  int weekCount(String habitId, DateTime day) {
    final start = habitWeekStart(day);
    var count = 0;
    for (var offset = 0; offset < 7; offset++) {
      if (isDone(habitId, DateTime(start.year, start.month, start.day + offset))) count++;
    }
    return count;
  }

  bool goalMet(Habit habit, DateTime day) => weekCount(habit.id, day) >= habit.goalPerWeek;

  /// Consecutive kept days ending today, or yesterday when today is not kept
  /// yet (so a streak is not shown as zero mid-day).
  int streak(String habitId, DateTime today) {
    var cursor = habitDay(today);
    if (!isDone(habitId, cursor)) {
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    var streak = 0;
    while (isDone(habitId, cursor)) {
      streak++;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    return streak;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'version': 1,
        'habits': <Map<String, dynamic>>[for (final habit in habits) habit.toJson()],
        'checks': <String, dynamic>{
          for (final entry in checks.entries) entry.key: entry.value.toList()..sort(),
        },
      };

  factory HabitsState.fromJson(Map<String, dynamic> json) {
    final habits = <Habit>[
      for (final item in (json['habits'] as List<dynamic>? ?? const <dynamic>[]))
        ?Habit.fromJson(item),
    ];
    final ids = habits.map((habit) => habit.id).toSet();
    final checks = <String, Set<String>>{};
    final raw = json['checks'];
    if (raw is Map) {
      for (final entry in raw.entries) {
        final habitId = entry.key is String ? entry.key as String : '';
        if (!ids.contains(habitId)) continue;
        final value = entry.value;
        if (value is! List) continue;
        final days = <String>{
          for (final item in value)
            if (item is String && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(item)) item,
        };
        if (days.isNotEmpty) checks[habitId] = days;
      }
    }
    return HabitsState(habits: habits, checks: checks);
  }
}
