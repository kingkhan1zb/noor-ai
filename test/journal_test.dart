import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/prayer/journal.dart';

void main() {
  final morning = DateTime(2026, 12, 16, 8);
  final evening = DateTime(2026, 12, 16, 20);

  group('JournalLog', () {
    test('saves newest first and replaces by id', () {
      final log = const JournalLog()
          .save(JournalEntry(id: 'a', date: morning, text: 'First'))
          .save(JournalEntry(id: 'b', date: evening, text: 'Second'));
      expect(log.entries.map((entry) => entry.id), <String>['b', 'a']);
      final edited = log.save(JournalEntry(id: 'a', date: morning, text: 'Edited'));
      expect(edited.entries.map((entry) => entry.id), <String>['a', 'b']);
      expect(edited.byId('a')?.text, 'Edited');
      expect(edited.entries, hasLength(2));
    });

    test('removes and looks up entries', () {
      final log = const JournalLog().save(JournalEntry(id: 'a', date: morning, text: 'First'));
      expect(log.remove('a').entries, isEmpty);
      expect(log.remove('missing').entries, hasLength(1));
      expect(log.byId('missing'), isNull);
    });

    test('round-trips through JSON and drops junk', () {
      final log = const JournalLog().save(
        JournalEntry(id: 'a', date: morning, text: 'Grateful', mood: JournalMood.hopeful),
      );
      final restored = JournalLog.fromJson(log.toJson());
      expect(restored.entries.single.mood, JournalMood.hopeful);
      expect(restored.entries.single.text, 'Grateful');

      final junk = JournalLog.fromJson(<String, dynamic>{
        'entries': <dynamic>[
          <String, dynamic>{'id': '', 'date': '2026-12-16', 'text': 'x'},
          <String, dynamic>{'id': 'b', 'date': '2026-12-16', 'text': '   '},
          <String, dynamic>{'id': 'c', 'date': 'bad', 'text': 'x'},
          <String, dynamic>{'id': 'd', 'date': '2026-12-16', 'text': 'kept', 'mood': 'weird'},
          'junk',
        ],
      });
      expect(junk.entries, hasLength(1));
      expect(junk.entries.single.id, 'd');
      expect(junk.entries.single.mood, JournalMood.grateful);
      expect(JournalLog.fromJson(<String, dynamic>{'entries': 5}).entries, isEmpty);
    });

    test('mood parsing maps every known value and falls back', () {
      for (final mood in JournalMood.values) {
        expect(journalMoodFrom(mood.name), mood);
      }
      expect(journalMoodFrom(null), JournalMood.grateful);
    });
  });
}
