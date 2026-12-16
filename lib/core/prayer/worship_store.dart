/// Persisted Worship settings: prayer calculation preferences, the saved
/// location and the Taraweeh log.
///
/// Uses its own SharedPreferences keys (prefixed `noor_worship_`) so it does
/// not collide with the app's other stored state.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'prayer_times.dart';
import 'ramadan.dart';

/// Preferences that drive the prayer time calculation and Adhan reminders.
class PrayerSettings {
  const PrayerSettings({
    this.method = PrayerCalculationMethod.muslimWorldLeague,
    this.madhab = AsrMadhab.shafi,
    this.highLatitudeRule = HighLatitudeRule.angleBased,
    this.adhanEnabled = const <Prayer>{},
  });

  final PrayerCalculationMethod method;
  final AsrMadhab madhab;
  final HighLatitudeRule highLatitudeRule;

  /// Prayers with an Adhan notification. Sunrise is never included.
  final Set<Prayer> adhanEnabled;

  bool adhanFor(Prayer prayer) => adhanEnabled.contains(prayer);

  PrayerSettings copyWith({
    PrayerCalculationMethod? method,
    AsrMadhab? madhab,
    HighLatitudeRule? highLatitudeRule,
    Set<Prayer>? adhanEnabled,
  }) {
    return PrayerSettings(
      method: method ?? this.method,
      madhab: madhab ?? this.madhab,
      highLatitudeRule: highLatitudeRule ?? this.highLatitudeRule,
      adhanEnabled: adhanEnabled ?? this.adhanEnabled,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'method': method.name,
        'madhab': madhab.name,
        'highLatitudeRule': highLatitudeRule.name,
        'adhanEnabled': <String>[for (final prayer in adhanEnabled) prayer.name],
      };

  factory PrayerSettings.fromJson(Map<String, dynamic> json) {
    return PrayerSettings(
      method: _byName(PrayerCalculationMethod.values, json['method'], PrayerCalculationMethod.muslimWorldLeague),
      madhab: _byName(AsrMadhab.values, json['madhab'], AsrMadhab.shafi),
      highLatitudeRule:
          _byName(HighLatitudeRule.values, json['highLatitudeRule'], HighLatitudeRule.angleBased),
      adhanEnabled: <Prayer>{
        for (final item in (json['adhanEnabled'] as List<dynamic>? ?? const <dynamic>[]))
          for (final prayer in Prayer.values)
            if (prayer.name == item && prayer.isPrayer) prayer,
      },
    );
  }
}

/// A saved location for prayer times and Qibla.
class PrayerLocation {
  const PrayerLocation({
    required this.latitude,
    required this.longitude,
    required this.label,
    this.manual = false,
  });

  final double latitude;
  final double longitude;
  final String label;

  /// True when the user typed the coordinates instead of using the device.
  final bool manual;

  bool get isValid => latitude >= -90 && latitude <= 90 && longitude >= -180 && longitude <= 180;

  String get coordinates =>
      '${latitude.abs().toStringAsFixed(3)}° ${latitude >= 0 ? 'N' : 'S'}, '
      '${longitude.abs().toStringAsFixed(3)}° ${longitude >= 0 ? 'E' : 'W'}';

  Map<String, dynamic> toJson() => <String, dynamic>{
        'latitude': latitude,
        'longitude': longitude,
        'label': label,
        'manual': manual,
      };

  factory PrayerLocation.fromJson(Map<String, dynamic> json) {
    return PrayerLocation(
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
      label: json['label'] as String? ?? '',
      manual: json['manual'] as bool? ?? false,
    );
  }
}

/// SharedPreferences-backed store for the Worship tab.
class WorshipStore {
  WorshipStore(this._prefs);

  static const String settingsKey = 'noor_worship_prayer_settings';
  static const String locationKey = 'noor_worship_location';
  static const String taraweehKey = 'noor_worship_taraweeh';

  final SharedPreferences _prefs;

  static Future<WorshipStore> open() async => WorshipStore(await SharedPreferences.getInstance());

  PrayerSettings loadSettings() {
    final raw = _prefs.getString(settingsKey);
    if (raw == null) return const PrayerSettings();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return PrayerSettings.fromJson(decoded);
    } on FormatException {
      // Corrupt entry: fall back to defaults.
    }
    return const PrayerSettings();
  }

  Future<void> saveSettings(PrayerSettings settings) =>
      _prefs.setString(settingsKey, jsonEncode(settings.toJson()));

  PrayerLocation? loadLocation() {
    final raw = _prefs.getString(locationKey);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final location = PrayerLocation.fromJson(decoded);
        return location.isValid ? location : null;
      }
    } on FormatException {
      // Corrupt entry: no saved location.
    }
    return null;
  }

  Future<void> saveLocation(PrayerLocation location) =>
      _prefs.setString(locationKey, jsonEncode(location.toJson()));

  Future<void> clearLocation() => _prefs.remove(locationKey);

  /// Taraweeh logs keyed by Hijri year.
  Map<int, TaraweehLog> loadTaraweeh() {
    final raw = _prefs.getString(taraweehKey);
    if (raw == null) return <int, TaraweehLog>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final logs = <int, TaraweehLog>{};
        for (final entry in decoded.entries) {
          final year = int.tryParse(entry.key);
          final value = entry.value;
          if (year != null && value is Map<String, dynamic>) {
            logs[year] = TaraweehLog.fromJson(value);
          }
        }
        return logs;
      }
    } on FormatException {
      // Corrupt entry: start fresh.
    }
    return <int, TaraweehLog>{};
  }

  Future<void> saveTaraweeh(Map<int, TaraweehLog> logs) => _prefs.setString(
        taraweehKey,
        jsonEncode(<String, dynamic>{
          for (final entry in logs.entries) '${entry.key}': entry.value.toJson(),
        }),
      );
}

T _byName<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final value in values) {
    if (value.name == name) return value;
  }
  return fallback;
}
