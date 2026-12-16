/// Pure logic for the morning and evening Azkar.
///
/// The Arabic text is never authored here: the Azkar are the Hisn al-Muslim
/// chapter 27 entries (`hisn-27-*`) already bundled in
/// `assets/seed/duas.json`, each with its source. This file only selects them,
/// tracks the per-period counters and stores the reminder settings.
///
/// No Flutter imports, so it can be unit tested on the Dart VM. The screen
/// persists the counters in SharedPreferences under `noor_azkar_counts` and
/// the reminders under `noor_azkar_<period>_<field>`.
library;

import 'duas.dart';

/// Which set of adhkar is being shown.
enum AzkarPeriod { morning, evening }

extension AzkarPeriodInfo on AzkarPeriod {
  /// Localisation key for the period label.
  String get labelKey => 'worship.azkar.period.$name';
}

/// Hisn al-Muslim chapter 27 is "Words of remembrance for morning and
/// evening". The bundled duas keep the original ids.
const String azkarIdPrefix = 'hisn-27-';

/// True for a sourced morning/evening zikr with Arabic text.
bool isMorningEveningZikr(Dua dua) =>
    dua.id.startsWith(azkarIdPrefix) && dua.arabic.trim().isNotEmpty;

/// The morning and evening Azkar, in the order of the source.
List<Dua> morningEveningAzkar(List<Dua> duas) =>
    <Dua>[for (final dua in duas) if (isMorningEveningZikr(dua)) dua];

/// One counter per period and zikr id.
class AzkarCounts {
  const AzkarCounts([this.counts = const <String, int>{}]);

  final Map<String, int> counts;

  /// Stable key: `morning:hisn-27-1`.
  static String key(AzkarPeriod period, String duaId) => '${period.name}:$duaId';

  int count(AzkarPeriod period, String duaId) => counts[key(period, duaId)] ?? 0;

  AzkarCounts _with(AzkarPeriod period, String duaId, int value) {
    final next = Map<String, int>.from(counts);
    final key = AzkarCounts.key(period, duaId);
    if (value <= 0) {
      next.remove(key);
    } else {
      next[key] = value;
    }
    return AzkarCounts(next);
  }

  AzkarCounts increment(AzkarPeriod period, String duaId) =>
      _with(period, duaId, count(period, duaId) + 1);

  AzkarCounts reset(AzkarPeriod period, String duaId) => _with(period, duaId, 0);

  /// Clears every counter of one period.
  AzkarCounts resetPeriod(AzkarPeriod period) => AzkarCounts(<String, int>{
        for (final entry in counts.entries)
          if (!entry.key.startsWith('${period.name}:')) entry.key: entry.value,
      });

  /// How many of [duaIds] have been counted at least once.
  int completed(AzkarPeriod period, Iterable<String> duaIds) =>
      duaIds.where((id) => count(period, id) > 0).length;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'version': 1,
        'counts': counts,
      };

  /// Tolerant parser: negative and non-integer values are dropped.
  factory AzkarCounts.fromJson(Map<String, dynamic> json) {
    final raw = json['counts'];
    if (raw is! Map) return const AzkarCounts();
    final counts = <String, int>{};
    for (final entry in raw.entries) {
      final key = entry.key is String ? entry.key as String : '';
      final value = entry.value;
      if (key.isEmpty || value is! int || value <= 0) continue;
      counts[key] = value;
    }
    return AzkarCounts(counts);
  }
}

/// Reminder settings for one period.
class AzkarReminder {
  const AzkarReminder({this.enabled = false, this.hour = 6, this.minute = 30});

  final bool enabled;
  final int hour;
  final int minute;

  AzkarReminder copyWith({bool? enabled, int? hour, int? minute}) => AzkarReminder(
        enabled: enabled ?? this.enabled,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'enabled': enabled,
        'hour': hour,
        'minute': minute,
      };

  factory AzkarReminder.fromJson(Map<String, dynamic> json) => AzkarReminder(
        enabled: json['enabled'] as bool? ?? false,
        hour: _clamp(json['hour'], 6, 0, 23),
        minute: _clamp(json['minute'], 30, 0, 59),
      );

  static int _clamp(Object? value, int fallback, int min, int max) {
    if (value is! int) return fallback;
    if (value < min) return min;
    if (value > max) return max;
    return value;
  }
}
