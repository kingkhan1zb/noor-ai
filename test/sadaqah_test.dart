import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/prayer/sadaqah.dart';

SadaqahEntry entry(
  String id,
  double amount,
  DateTime date, {
  String currency = 'USD',
  SadaqahKind kind = SadaqahKind.sadaqah,
}) =>
    SadaqahEntry(id: id, amount: amount, date: date, currency: currency, kind: kind);

void main() {
  group('SadaqahLog', () {
    final january = DateTime(2026, 1, 10);
    final february = DateTime(2026, 2, 2);
    final log = const SadaqahLog()
        .add(entry('a', 10, january))
        .add(entry('b', 5, january, currency: 'PKR'))
        .add(entry('c', 20, february));

    test('adds newest first and removes by id', () {
      expect(log.entries.first.id, 'c');
      expect(log.remove('c').entries.map((item) => item.id), <String>['b', 'a']);
      expect(log.remove('missing').entries, hasLength(3));
    });

    test('never sums different currencies', () {
      expect(log.totalsByCurrency(), <String, double>{'USD': 30, 'PKR': 5});
    });

    test('filters by date range, month and year', () {
      expect(
        log.totalsByCurrency(from: DateTime(2026, 2), to: DateTime(2026, 3)),
        <String, double>{'USD': 20},
      );
      expect(log.totalsThisMonth(DateTime(2026, 1, 31)), <String, double>{'USD': 10, 'PKR': 5});
      expect(log.totalsThisYear(DateTime(2026, 6, 1)), <String, double>{'USD': 30, 'PKR': 5});
      expect(log.totalsThisYear(DateTime(2027, 1, 1)), isEmpty);
    });

    test('round-trips through JSON and drops invalid entries', () {
      final restored = SadaqahLog.fromJson(log.toJson());
      expect(restored.entries, hasLength(3));
      expect(restored.totalsByCurrency(), log.totalsByCurrency());
      final junk = SadaqahLog.fromJson(<String, dynamic>{
        'entries': <dynamic>[
          <String, dynamic>{'id': '', 'amount': 4, 'date': '2026-01-01'},
          <String, dynamic>{'id': 'x', 'amount': -1, 'date': '2026-01-01'},
          <String, dynamic>{'id': 'y', 'amount': 4, 'date': 'not-a-date'},
          <String, dynamic>{'id': 'z', 'amount': 4, 'date': '2026-01-01', 'currency': ''},
          'junk',
        ],
      });
      expect(junk.entries, hasLength(1));
      expect(junk.entries.single.currency, 'USD');
      expect(SadaqahLog.fromJson(<String, dynamic>{'entries': 5}).entries, isEmpty);
    });

    test('kind parsing falls back to sadaqah', () {
      expect(sadaqahKindFrom('zakat'), SadaqahKind.zakat);
      expect(sadaqahKindFrom('waqf'), SadaqahKind.waqf);
      expect(sadaqahKindFrom('other'), SadaqahKind.other);
      expect(sadaqahKindFrom('weird'), SadaqahKind.sadaqah);
    });

    test('formats the amount with its currency', () {
      expect(entry('a', 12.5, january).formattedAmount, 'USD 12.50');
    });
  });
}
