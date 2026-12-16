import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/presentation/screens/community/halaqah_models.dart';

void main() {
  group('invite codes', () {
    test('generated codes use the unambiguous alphabet and the right length', () {
      final code = generateInviteCode(random: Random(7));
      expect(code, hasLength(8));
      for (final char in code.split('')) {
        expect(inviteCodeAlphabet, contains(char));
      }
    });

    test('generation is deterministic for a seeded random', () {
      expect(
        generateInviteCode(random: Random(42)),
        generateInviteCode(random: Random(42)),
      );
    });

    test('normalize trims, uppercases and strips separators', () {
      expect(normalizeInviteCode(' ab-cd 12 '), 'ABCD12');
      expect(normalizeInviteCode('k7qm_a2xp'), 'K7QMA2XP');
    });
  });

  group('goal progress', () {
    test('is the clamped fraction of the goal', () {
      expect(halaqahGoalProgress(0, 100), 0);
      expect(halaqahGoalProgress(50, 100), 0.5);
      expect(halaqahGoalProgress(200, 100), 1);
    });

    test('no goal (or negative readings) means no progress', () {
      expect(halaqahGoalProgress(40, 0), 0);
      expect(halaqahGoalProgress(-5, 100), 0);
    });
  });

  group('rows', () {
    test('Halaqah parses PostgREST dates and numbers', () {
      final circle = Halaqah.fromRow(<String, dynamic>{
        'id': 'h1',
        'name': 'Fajr circle',
        'owner_id': 'u1',
        'invite_code': 'ABCD2345',
        'goal_verses': 500,
        'start_date': '2026-12-01',
        'end_date': null,
        'created_at': '2026-12-01T08:00:00Z',
      });

      expect(circle.name, 'Fajr circle');
      expect(circle.goalVerses, 500);
      expect(circle.startDate, DateTime(2026, 12, 1));
      expect(circle.endDate, isNull);
      expect(circle.isOwner('u1'), isTrue);
      expect(circle.isOwner('u2'), isFalse);
    });

    test('HalaqahProgress tolerates missing aggregates', () {
      final progress = HalaqahProgress.fromRow(<String, dynamic>{'user_id': 'u1'});
      expect(progress.userId, 'u1');
      expect(progress.versesRead, 0);
      expect(progress.lastActive, isNull);
    });

    test('HalaqahMember knows the owner role', () {
      final owner = HalaqahMember.fromRow(<String, dynamic>{
        'halaqah_id': 'h1',
        'user_id': 'u1',
        'role': 'owner',
      });
      expect(owner.isOwner, isTrue);
    });
  });

  test('short user id keeps ids short and readable', () {
    expect(shortUserId('abcdefgh-1234'), 'abcdefgh');
    expect(shortUserId('abc'), 'abc');
  });
}
