import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/notifications/reminder_service.dart';

void main() {
  group('planReminderNotificationId', () {
    test('is stable for the same plan id', () {
      expect(
        planReminderNotificationId('plan-42'),
        planReminderNotificationId('plan-42'),
      );
    });

    test('differs between plan ids', () {
      expect(
        planReminderNotificationId('plan-42'),
        isNot(planReminderNotificationId('plan-43')),
      );
    });

    test('stays in the per-plan id range', () {
      for (final planId in <String>['', 'a', 'plan-1', 'a much longer plan id']) {
        final id = planReminderNotificationId(planId);
        expect(id, greaterThanOrEqualTo(planReminderBaseId));
        expect(id, lessThan(planReminderBaseId + 100000));
      }
    });
  });

  group('planReminderBody', () {
    test('includes the plan title and due count', () {
      expect(
        planReminderBody(planTitle: 'Al-Ikhlas · 1–4', dueCount: 3),
        'Al-Ikhlas · 1–4 · 3 verses due',
      );
      expect(
        planReminderBody(planTitle: 'Al-Ikhlas · 1–4', dueCount: 1),
        'Al-Ikhlas · 1–4 · 1 verse due',
      );
    });

    test('handles nothing due', () {
      expect(
        planReminderBody(planTitle: 'Al-Ikhlas · 1–4', dueCount: 0),
        'Al-Ikhlas · 1–4 · nothing due today',
      );
    });

    test('has Urdu wording', () {
      expect(
        planReminderBody(planTitle: 'الاخلاص', dueCount: 2, urdu: true),
        'الاخلاص · 2 آیات باقی',
      );
      expect(
        planReminderBody(planTitle: 'الاخلاص', dueCount: 1, urdu: true),
        'الاخلاص · 1 آیت باقی',
      );
    });
  });
}
