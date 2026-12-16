import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/notifications/reminder_service.dart';

void main() {
  group('reminderBody', () {
    test('reports the number of due verses', () {
      expect(reminderBody(5), '5 verses are due for revision');
    });

    test('uses singular wording for one verse', () {
      expect(reminderBody(1), '1 verse is due for revision');
    });

    test('falls back when nothing is due', () {
      expect(reminderBody(0), 'A few verses are waiting for revision');
      expect(reminderBody(-2), 'A few verses are waiting for revision');
    });
  });

  group('nextReminderTime', () {
    test('uses today when the time is still ahead', () {
      final now = DateTime(2026, 12, 15, 8, 30);
      expect(nextReminderTime(now, 9, 0), DateTime(2026, 12, 15, 9, 0));
    });

    test('rolls to tomorrow when the time has passed', () {
      final now = DateTime(2026, 12, 15, 21, 30);
      expect(nextReminderTime(now, 20, 0), DateTime(2026, 12, 16, 20, 0));
    });

    test('rolls to tomorrow when the time is now', () {
      final now = DateTime(2026, 12, 15, 20, 0);
      expect(nextReminderTime(now, 20, 0), DateTime(2026, 12, 16, 20, 0));
    });

    test('handles month boundaries', () {
      final now = DateTime(2026, 12, 31, 22, 0);
      expect(nextReminderTime(now, 8, 0), DateTime(2027, 1, 1, 8, 0));
    });
  });
}
