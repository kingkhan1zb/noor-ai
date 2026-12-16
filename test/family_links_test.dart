import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/l10n/profile_strings.dart';
import 'package:noor_ai/presentation/screens/security/family_screen.dart';

Map<String, dynamic> _row(
  String collection,
  Map<String, dynamic> data, {
  String docId = 'doc',
  String? updatedAt,
}) =>
    <String, dynamic>{
      'collection': collection,
      'doc_id': docId,
      'data': data,
      'updated_at': updatedAt ?? '2026-12-16T09:00:00Z',
    };

void main() {
  final now = DateTime(2026, 12, 16, 12);

  group('StudentProgress', () {
    test('sums verses read and collects active days', () {
      final progress = StudentProgress.fromRows(
        <Map<String, dynamic>>[
          _row('readingLog', <String, dynamic>{'date': '2026-12-14', 'verses': 3}),
          _row('readingLog', <String, dynamic>{'date': '2026-12-15', 'verses': 4}),
          _row('readingLog', <String, dynamic>{'date': '2026-12-16', 'verses': 5}),
        ],
        now: now,
      );

      expect(progress.versesRead, 12);
      expect(progress.readingStreak, 3);
    });

    test('counts hifz documents and keeps the newest activity date', () {
      final progress = StudentProgress.fromRows(
        <Map<String, dynamic>>[
          _row('memorizedVerses', <String, dynamic>{'globalNumber': 1},
              updatedAt: '2026-12-01T08:00:00Z'),
          _row('memorizedVerses', <String, dynamic>{'globalNumber': 2},
              updatedAt: '2026-12-02T08:00:00Z'),
          _row('hifzPlans', <String, dynamic>{'active': true},
              updatedAt: '2026-12-03T08:00:00Z'),
          _row('hifzPlans', <String, dynamic>{'active': false},
              updatedAt: '2026-12-04T08:00:00Z'),
          _row(
            'readingProgress',
            <String, dynamic>{'updatedAt': '2026-12-15T20:00:00Z'},
            updatedAt: '2026-12-10T08:00:00Z',
          ),
        ],
        now: now,
      );

      expect(progress.memorizedVerses, 2);
      expect(progress.hifzPlans, 1);
      expect(progress.lastActive, DateTime.utc(2026, 12, 15, 20));
    });

    test('empty input is empty progress', () {
      final progress = StudentProgress.fromRows(const <Map<String, dynamic>>[]);

      expect(progress.isEmpty, isTrue);
      expect(progress.versesRead, 0);
      expect(progress.readingStreak, 0);
    });
  });

  group('reading streak', () {
    test('counts consecutive days ending today', () {
      expect(
        StudentProgress.readingStreakFor(
          <String>{'2026-12-16', '2026-12-15', '2026-12-14'},
          now,
        ),
        3,
      );
    });

    test('a streak that ended yesterday still counts', () {
      expect(
        StudentProgress.readingStreakFor(<String>{'2026-12-15', '2026-12-14'}, now),
        2,
      );
    });

    test('a gap stops the streak', () {
      expect(
        StudentProgress.readingStreakFor(
          <String>{'2026-12-16', '2026-12-14'},
          now,
        ),
        1,
      );
    });
  });

  test('profile strings are translated in both languages', () {
    expect(profileStringsEn.keys.toSet(), profileStringsUr.keys.toSet());
  });
}
