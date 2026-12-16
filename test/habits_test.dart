import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/prayer/habits.dart';

void main() {
  // 14 December 2026 is a Monday.
  final monday = DateTime(2026, 12, 14);
  final tuesday = DateTime(2026, 12, 15);
  final wednesday = DateTime(2026, 12, 16);
  const habit = Habit(id: 'h1', name: 'Quran', goalPerWeek: 3);

  group('days and weeks', () {
    test('date keys and week start', () {
      expect(habitDateKey(DateTime(2026, 1, 2)), '2026-01-02');
      expect(habitWeekStart(wednesday), monday);
      expect(habitWeekStart(DateTime(2026, 12, 20)), monday, reason: 'Sunday belongs to the same week');
    });
  });

  group('HabitsState', () {
    test('toggles a day and counts the week', () {
      var state = const HabitsState().add(habit);
      expect(state.isDone('h1', monday), isFalse);
      state = state.toggle('h1', monday);
      expect(state.isDone('h1', monday), isTrue);
      expect(state.weekCount('h1', monday), 1);
      expect(state.goalMet(habit, monday), isFalse);

      state = state.toggle('h1', tuesday).toggle('h1', wednesday);
      expect(state.weekCount('h1', wednesday), 3);
      expect(state.goalMet(habit, wednesday), isTrue);

      state = state.toggle('h1', monday);
      expect(state.isDone('h1', monday), isFalse);
      expect(state.weekCount('h1', monday), 2);
    });

    test('streak counts back from today or yesterday', () {
      final state = const HabitsState()
          .add(habit)
          .toggle('h1', monday)
          .toggle('h1', tuesday)
          .toggle('h1', wednesday);
      expect(state.streak('h1', wednesday), 3);
      expect(state.streak('h1', DateTime(2026, 12, 17)), 3, reason: 'today not kept yet');
      expect(state.streak('h1', DateTime(2026, 12, 18)), 0, reason: 'gap');
    });

    test('a gap ends the streak', () {
      final state = const HabitsState()
          .add(habit)
          .toggle('h1', monday)
          .toggle('h1', wednesday);
      expect(state.streak('h1', wednesday), 1);
    });

    test('removing a habit removes its checks', () {
      final state = const HabitsState().add(habit).toggle('h1', monday).remove('h1');
      expect(state.habits, isEmpty);
      expect(state.checks, isEmpty);
    });

    test('round-trips through JSON and drops junk', () {
      final state = const HabitsState().add(habit).toggle('h1', monday);
      final restored = HabitsState.fromJson(state.toJson());
      expect(restored.habits, hasLength(1));
      expect(restored.isDone('h1', monday), isTrue);

      final junk = HabitsState.fromJson(<String, dynamic>{
        'habits': <dynamic>[
          <String, dynamic>{'id': '', 'name': 'x'},
          <String, dynamic>{'id': 'ok', 'name': 'Valid', 'goalPerWeek': 99},
        ],
        'checks': <String, dynamic>{
          'ok': <dynamic>['2026-12-14', 'bad', 5],
          'missing': <dynamic>['2026-12-14'],
        },
      });
      expect(junk.habits, hasLength(1));
      expect(junk.habits.single.goalPerWeek, 7);
      expect(junk.checks.keys, <String>['ok']);
      expect(junk.checksFor('ok'), <String>{'2026-12-14'});
    });
  });
}
