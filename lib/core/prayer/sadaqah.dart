/// Sadaqah and charity log.
///
/// Purely local: the screen persists this in SharedPreferences under
/// `noor_sadaqah_log`. Amounts of different currencies are never added
/// together; totals are grouped per currency.
///
/// No Flutter imports, so it runs on the Dart VM in unit tests.
library;

/// What kind of giving an entry records.
enum SadaqahKind { sadaqah, zakat, waqf, other }

SadaqahKind sadaqahKindFrom(Object? value) => switch (value) {
      'zakat' => SadaqahKind.zakat,
      'waqf' => SadaqahKind.waqf,
      'other' => SadaqahKind.other,
      _ => SadaqahKind.sadaqah,
    };

/// One recorded gift.
class SadaqahEntry {
  const SadaqahEntry({
    required this.id,
    required this.amount,
    required this.date,
    this.currency = 'USD',
    this.kind = SadaqahKind.sadaqah,
    this.note = '',
  });

  final String id;
  final double amount;
  final DateTime date;
  final String currency;
  final SadaqahKind kind;
  final String note;

  String get formattedAmount => '$currency ${amount.toStringAsFixed(2)}';

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'amount': amount,
        'date': date.toIso8601String(),
        'currency': currency,
        'kind': kind.name,
        'note': note,
      };

  /// Tolerant parser: non-positive amounts and missing ids are rejected.
  static SadaqahEntry? fromJson(Object? value) {
    if (value is! Map) return null;
    final id = value['id'] as String?;
    final rawAmount = value['amount'];
    final amount = rawAmount is num ? rawAmount.toDouble() : null;
    final date = DateTime.tryParse(value['date'] as String? ?? '');
    if (id == null || id.isEmpty || amount == null || amount <= 0 || date == null) {
      return null;
    }
    final currency = (value['currency'] as String? ?? 'USD').trim().toUpperCase();
    return SadaqahEntry(
      id: id,
      amount: amount,
      date: date,
      currency: currency.isEmpty ? 'USD' : currency,
      kind: sadaqahKindFrom(value['kind']),
      note: value['note'] as String? ?? '',
    );
  }
}

/// The whole log, newest entries kept in insertion order.
class SadaqahLog {
  const SadaqahLog([this.entries = const <SadaqahEntry>[]]);

  final List<SadaqahEntry> entries;

  bool get isEmpty => entries.isEmpty;

  SadaqahLog add(SadaqahEntry entry) => SadaqahLog(<SadaqahEntry>[entry, ...entries]);

  SadaqahLog remove(String id) =>
      SadaqahLog(<SadaqahEntry>[for (final entry in entries) if (entry.id != id) entry]);

  /// Sum per currency between [from] (inclusive) and [to] (exclusive).
  Map<String, double> totalsByCurrency({DateTime? from, DateTime? to}) {
    final totals = <String, double>{};
    for (final entry in entries) {
      if (from != null && entry.date.isBefore(from)) continue;
      if (to != null && !entry.date.isBefore(to)) continue;
      totals[entry.currency] = (totals[entry.currency] ?? 0) + entry.amount;
    }
    return totals;
  }

  Map<String, double> totalsThisMonth(DateTime now) => totalsByCurrency(
        from: DateTime(now.year, now.month),
        to: DateTime(now.year, now.month + 1),
      );

  Map<String, double> totalsThisYear(DateTime now) => totalsByCurrency(
        from: DateTime(now.year),
        to: DateTime(now.year + 1),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'version': 1,
        'entries': <Map<String, dynamic>>[for (final entry in entries) entry.toJson()],
      };

  factory SadaqahLog.fromJson(Map<String, dynamic> json) {
    final raw = json['entries'];
    if (raw is! List) return const SadaqahLog();
    return SadaqahLog(<SadaqahEntry>[
      for (final item in raw) ?SadaqahEntry.fromJson(item),
    ]);
  }
}
