import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/notifications/reminder_service.dart';
import 'package:noor_ai/core/prayer/azkar.dart';
import 'package:noor_ai/core/prayer/duas.dart';

Dua sampleDua(String id, {String arabic = 'سُبْحَانَ اللَّهِ'}) => Dua(
      id: id,
      category: DuaCategory.remembrance,
      titleEn: 'Title',
      titleUr: 'عنوان',
      arabic: arabic,
      transliteration: '',
      translationEn: 'Glory be to Allah',
      translationUr: 'اللہ پاک ہے',
      source: 'Hisn al-Muslim',
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('selecting the Azkar', () {
    test('only Hisn al-Muslim chapter 27 with Arabic is kept', () {
      expect(isMorningEveningZikr(sampleDua('hisn-27-1')), isTrue);
      expect(isMorningEveningZikr(sampleDua('hisn-28-1')), isFalse);
      expect(isMorningEveningZikr(sampleDua('quran-2-201')), isFalse);
      expect(isMorningEveningZikr(sampleDua('hisn-27-1', arabic: '  ')), isFalse);
    });

    test('keeps the source order', () {
      final selected = morningEveningAzkar(<Dua>[
        sampleDua('hisn-27-3'),
        sampleDua('hisn-28-1'),
        sampleDua('hisn-27-1'),
      ]);
      expect(selected.map((dua) => dua.id), <String>['hisn-27-3', 'hisn-27-1']);
    });

    test('the bundled library carries sourced morning and evening Azkar', () async {
      final azkar = morningEveningAzkar(await DuaLibrary().load());
      expect(azkar, isNotEmpty);
      for (final dua in azkar) {
        expect(dua.id, startsWith(azkarIdPrefix));
        expect(dua.arabic, isNotEmpty, reason: 'Arabic for ${dua.id}');
        expect(dua.source, isNotEmpty, reason: 'Source for ${dua.id}');
      }
    });
  });

  group('AzkarCounts', () {
    test('increments are immutable and per period', () {
      const empty = AzkarCounts();
      final one = empty.increment(AzkarPeriod.morning, 'hisn-27-1');
      final two = one.increment(AzkarPeriod.morning, 'hisn-27-1');
      expect(empty.count(AzkarPeriod.morning, 'hisn-27-1'), 0);
      expect(one.count(AzkarPeriod.morning, 'hisn-27-1'), 1);
      expect(two.count(AzkarPeriod.morning, 'hisn-27-1'), 2);
      expect(two.count(AzkarPeriod.evening, 'hisn-27-1'), 0);
    });

    test('reset clears one zikr or a whole period', () {
      final counts = const AzkarCounts()
          .increment(AzkarPeriod.morning, 'a')
          .increment(AzkarPeriod.morning, 'b')
          .increment(AzkarPeriod.evening, 'a');
      expect(counts.reset(AzkarPeriod.morning, 'a').count(AzkarPeriod.morning, 'a'), 0);
      final morningReset = counts.resetPeriod(AzkarPeriod.morning);
      expect(morningReset.count(AzkarPeriod.morning, 'b'), 0);
      expect(morningReset.count(AzkarPeriod.evening, 'a'), 1);
    });

    test('completed counts only the given ids', () {
      final counts = const AzkarCounts()
          .increment(AzkarPeriod.morning, 'a')
          .increment(AzkarPeriod.morning, 'c');
      expect(counts.completed(AzkarPeriod.morning, <String>['a', 'b']), 1);
    });

    test('round-trips through JSON and tolerates bad values', () {
      final counts = const AzkarCounts().increment(AzkarPeriod.evening, 'hisn-27-2');
      expect(AzkarCounts.fromJson(counts.toJson()).count(AzkarPeriod.evening, 'hisn-27-2'), 1);
      final restored = AzkarCounts.fromJson(<String, dynamic>{
        'counts': <String, dynamic>{'morning:a': -2, 'morning:b': 'x', 'morning:c': 3},
      });
      expect(restored.counts, <String, int>{'morning:c': 3});
      expect(AzkarCounts.fromJson(<String, dynamic>{'counts': 5}).counts, isEmpty);
    });
  });

  group('AzkarReminder', () {
    test('defaults and copyWith keep the untouched fields', () {
      const reminder = AzkarReminder();
      expect(reminder.enabled, isFalse);
      expect(reminder.hour, 6);
      expect(reminder.minute, 30);
      final changed = reminder.copyWith(enabled: true, hour: 5);
      expect(changed.enabled, isTrue);
      expect(changed.hour, 5);
      expect(changed.minute, 30);
    });

    test('round-trips and clamps out-of-range times', () {
      const reminder = AzkarReminder(enabled: true, hour: 18, minute: 45);
      final restored = AzkarReminder.fromJson(reminder.toJson());
      expect(restored.enabled, isTrue);
      expect(restored.hour, 18);
      expect(restored.minute, 45);
      final clamped = AzkarReminder.fromJson(<String, dynamic>{'hour': 99, 'minute': -5});
      expect(clamped.hour, 23);
      expect(clamped.minute, 0);
      expect(AzkarReminder.fromJson(<String, dynamic>{'hour': 'x'}).hour, 6);
    });
  });

  group('notification ids', () {
    test('sit above the Hifz plan range and stay distinct', () {
      expect(azkarMorningNotificationId, greaterThan(planReminderBaseId + 99999));
      expect(azkarEveningNotificationId, greaterThan(planReminderBaseId + 99999));
      expect(azkarMorningNotificationId, isNot(azkarEveningNotificationId));
    });
  });
}
