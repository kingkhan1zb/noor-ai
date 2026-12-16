/// Qaza (make-up) counters for the five prayers and missed fasts.
///
/// Purely local: the screen persists this in SharedPreferences under
/// `noor_qaza_counts`. Whether and how a missed prayer must be made up differs
/// between situations and schools, so the UI only counts and points to a
/// scholar; it does not rule.
///
/// No Flutter imports, so it runs on the Dart VM in unit tests.
library;

/// The five obligatory prayers, in order.
const List<String> qazaPrayerKeys = <String>[
  'fajr',
  'dhuhr',
  'asr',
  'maghrib',
  'isha',
];

/// Upper bound per counter so a held button can never overflow.
const int qazaMaxCount = 999999;

class QazaCounts {
  const QazaCounts({this.prayers = const <String, int>{}, this.fasts = 0});

  /// Prayer name to outstanding count; zero entries are not stored.
  final Map<String, int> prayers;

  /// Outstanding missed fasts.
  final int fasts;

  int of(String prayer) => prayers[prayer] ?? 0;

  int get prayerTotal => prayers.values.fold(0, (sum, count) => sum + count);

  int get total => prayerTotal + fasts;

  bool get isEmpty => total == 0;

  QazaCounts add(String prayer, int delta) {
    if (!qazaPrayerKeys.contains(prayer)) return this;
    final next = _clamp(of(prayer) + delta);
    final map = Map<String, int>.from(prayers);
    if (next == 0) {
      map.remove(prayer);
    } else {
      map[prayer] = next;
    }
    return QazaCounts(prayers: map, fasts: fasts);
  }

  QazaCounts addFasts(int delta) =>
      QazaCounts(prayers: prayers, fasts: _clamp(fasts + delta));

  static int _clamp(int value) {
    if (value < 0) return 0;
    if (value > qazaMaxCount) return qazaMaxCount;
    return value;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'version': 1,
        'prayers': prayers,
        'fasts': fasts,
      };

  /// Tolerant parser: unknown prayers and bad numbers are dropped.
  factory QazaCounts.fromJson(Map<String, dynamic> json) {
    final prayers = <String, int>{};
    final raw = json['prayers'];
    if (raw is Map) {
      for (final entry in raw.entries) {
        final key = entry.key is String ? entry.key as String : '';
        final rawValue = entry.value;
        final value = rawValue is num ? rawValue.toInt() : null;
        if (!qazaPrayerKeys.contains(key) || value == null || value <= 0) continue;
        prayers[key] = _clamp(value);
      }
    }
    final rawFasts = json['fasts'];
    final fasts = rawFasts is num ? rawFasts.toInt() : 0;
    return QazaCounts(prayers: prayers, fasts: _clamp(fasts));
  }
}
