/// State for the Worship tab: prayer settings, location, computed times,
/// Adhan reminders and the Taraweeh log.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../notifications/reminder_service.dart';
import 'hijri_calendar.dart';
import 'location_service.dart';
import 'prayer_times.dart';
import 'ramadan.dart';
import 'worship_store.dart';

/// A prayer and the moment it starts.
typedef UpcomingPrayer = ({Prayer prayer, DateTime at});

class WorshipController extends ChangeNotifier {
  WorshipController({
    required this.store,
    DateTime Function()? clock,
    this.locationService = const PrayerLocationService(),
  }) : _clock = clock ?? DateTime.now {
    _settings = store.loadSettings();
    _location = store.loadLocation();
    _taraweeh = store.loadTaraweeh();
    _refresh(notify: false);
  }

  /// How many days of Adhan notifications are scheduled ahead.
  static const int adhanHorizonDays = 7;

  /// SharedPreferences keys the "Next prayer" home-screen widget reads.
  ///
  /// The shared_preferences plugin prefixes keys with `flutter.` on Android,
  /// which is why the widget reads `flutter.noor_next_prayer_name` from the
  /// `FlutterSharedPreferences` file.
  static const String nextPrayerNameKey = 'noor_next_prayer_name';
  static const String nextPrayerTimeKey = 'noor_next_prayer_time';
  static const String nextPrayerDateKey = 'noor_next_prayer_date';
  static const String hijriDateKey = 'noor_hijri_date';

  final WorshipStore store;
  final DateTime Function() _clock;
  final PrayerLocationService locationService;

  ReminderService? _reminders;
  SharedPreferences? _prefs;
  late PrayerSettings _settings;
  PrayerLocation? _location;
  Map<int, TaraweehLog> _taraweeh = <int, TaraweehLog>{};
  PrayerTimes? _today;
  PrayerTimes? _tomorrow;
  DateTime? _computedFor;
  bool _locating = false;
  LocationStatus? _lastLocationStatus;

  PrayerSettings get settings => _settings;
  PrayerLocation? get location => _location;
  PrayerTimes? get today => _today;
  PrayerTimes? get tomorrow => _tomorrow;
  bool get locating => _locating;
  LocationStatus? get lastLocationStatus => _lastLocationStatus;

  DateTime get now => _clock();

  PrayerTimeCalculator get calculator => PrayerTimeCalculator(
        method: _settings.method,
        madhab: _settings.madhab,
        highLatitudeRule: _settings.highLatitudeRule,
      );

  bool get hasLocation => _location != null;

  /// The next prayer (sunrise excluded) from [at], rolling into tomorrow.
  UpcomingPrayer? nextPrayerAt(DateTime at) {
    final today = _today;
    final tomorrow = _tomorrow;
    if (today == null || tomorrow == null) return null;
    for (final prayer in Prayer.values) {
      if (!prayer.isPrayer) continue;
      final time = today.timeOf(prayer);
      if (time.isAfter(at)) return (prayer: prayer, at: time);
    }
    return (prayer: Prayer.fajr, at: tomorrow.fajr);
  }

  UpcomingPrayer? get nextPrayer => nextPrayerAt(_clock());

  /// Recomputes at midnight so a long-lived tab never shows yesterday's times.
  void refreshIfStale() {
    final computed = _computedFor;
    final at = _clock();
    if (computed == null ||
        computed.year != at.year ||
        computed.month != at.month ||
        computed.day != at.day) {
      _refresh();
    }
  }

  void refresh() => _refresh();

  /// The full month for the monthly table (empty without a location).
  List<PrayerTimes> monthTimes({required int year, required int month}) {
    final loc = _location;
    if (loc == null) return const <PrayerTimes>[];
    return calculator.computeMonth(
      year: year,
      month: month,
      latitude: loc.latitude,
      longitude: loc.longitude,
    );
  }

  // ── Location ──────────────────────────────────────────────────────────────

  /// Asks the device for a position. Returns the outcome for the UI message.
  Future<LocationStatus> locate({required String label}) async {
    _locating = true;
    _lastLocationStatus = null;
    notifyListeners();
    final result = await locationService.currentLocation(label: label);
    _locating = false;
    _lastLocationStatus = result.status;
    final found = result.location;
    if (found != null && found.isValid) {
      _location = found;
      await store.saveLocation(found);
      _refresh(notify: false);
      await syncAdhan();
    }
    notifyListeners();
    return result.status;
  }

  Future<void> setManualLocation({
    required double latitude,
    required double longitude,
    required String label,
  }) async {
    final loc = PrayerLocation(
      latitude: latitude.clamp(-90.0, 90.0).toDouble(),
      longitude: longitude.clamp(-180.0, 180.0).toDouble(),
      label: label.trim().isEmpty ? 'Custom location' : label.trim(),
      manual: true,
    );
    _location = loc;
    _lastLocationStatus = null;
    await store.saveLocation(loc);
    _refresh(notify: false);
    await syncAdhan();
    notifyListeners();
  }

  Future<bool> openLocationSettings() => locationService.openSettings();

  // ── Settings ──────────────────────────────────────────────────────────────

  Future<void> setMethod(PrayerCalculationMethod method) =>
      _updateSettings(_settings.copyWith(method: method));

  Future<void> setMadhab(AsrMadhab madhab) => _updateSettings(_settings.copyWith(madhab: madhab));

  Future<void> setHighLatitudeRule(HighLatitudeRule rule) =>
      _updateSettings(_settings.copyWith(highLatitudeRule: rule));

  Future<void> toggleAdhan(Prayer prayer) async {
    if (!prayer.isPrayer) return;
    final enabled = Set<Prayer>.of(_settings.adhanEnabled);
    final turningOn = !enabled.remove(prayer);
    if (turningOn) {
      enabled.add(prayer);
      // Ask for the notification permission the first time Adhan is enabled.
      await _reminders?.requestPermissions();
    }
    await _updateSettings(_settings.copyWith(adhanEnabled: enabled));
  }

  Future<void> _updateSettings(PrayerSettings next) async {
    _settings = next;
    await store.saveSettings(next);
    _refresh(notify: false);
    await syncAdhan();
    notifyListeners();
  }

  // ── Adhan notifications ───────────────────────────────────────────────────

  void attachReminders(ReminderService service) => _reminders = service;

  /// Reschedules the next [adhanHorizonDays] days of Adhan notifications, or
  /// cancels them when no prayer is enabled.
  Future<void> syncAdhan({DateTime? at}) async {
    final service = _reminders;
    if (service == null) return;
    final loc = _location;
    if (loc == null || _settings.adhanEnabled.isEmpty) {
      await service.cancelPrayerNotifications();
      return;
    }
    await service.ensurePrayerChannel();
    final start = at ?? _clock();
    final urdu = await urduUiEnabled();
    final notifications = <PrayerNotification>[];
    for (var day = 0; day < adhanHorizonDays; day++) {
      // Calendar-day arithmetic keeps the schedule correct across DST changes.
      final date = DateTime(start.year, start.month, start.day + day);
      final times = calculator.compute(
        date: date,
        latitude: loc.latitude,
        longitude: loc.longitude,
      );
      for (final prayer in _settings.adhanEnabled) {
        final when = times.timeOf(prayer);
        if (!when.isAfter(start)) continue;
        notifications.add(
          PrayerNotification(
            id: prayerNotificationId(dayOffset: day, prayerIndex: prayer.index),
            at: when,
            title: prayerTitle(prayer.label, urdu: urdu),
            body: prayerBody(prayer.label, urdu: urdu),
          ),
        );
      }
    }
    await service.schedulePrayerNotifications(notifications);
  }

  // ── Taraweeh ──────────────────────────────────────────────────────────────

  TaraweehLog taraweehFor(int hijriYear) => _taraweeh[hijriYear] ?? const TaraweehLog();

  /// Rakahs prayed on [night] of Ramadan [hijriYear]; 0 removes the entry.
  Future<void> setTaraweeh({
    required int hijriYear,
    required int night,
    required int rakahs,
  }) async {
    final log = taraweehFor(hijriYear).withNight(night, rakahs);
    _taraweeh = <int, TaraweehLog>{..._taraweeh, hijriYear: log};
    await store.saveTaraweeh(_taraweeh);
    notifyListeners();
  }

  // ── Internals ─────────────────────────────────────────────────────────────

  Future<SharedPreferences?> _preferences() async {
    try {
      return _prefs ??= await SharedPreferences.getInstance();
    } catch (_) {
      // Without the plugin (tests, unsupported platforms) the widget simply
      // keeps showing its placeholder.
      return null;
    }
  }

  /// Publishes the next prayer for the home-screen widget. Best effort: a
  /// storage failure must never break prayer times or the Worship tab.
  Future<void> _publishNextPrayer() async {
    final prefs = await _preferences();
    if (prefs == null) return;
    final next = nextPrayer;
    try {
      final hijri = HijriCalendar.fromGregorian(DateTime.now());
      await prefs.setString(
        hijriDateKey,
        '${hijri.day} ${hijri.monthNameEnglish} ${hijri.year}',
      );
      if (next == null) {
        await prefs.remove(nextPrayerNameKey);
        await prefs.remove(nextPrayerTimeKey);
        await prefs.remove(nextPrayerDateKey);
        return;
      }
      final at = next.at;
      await prefs.setString(nextPrayerNameKey, next.prayer.label);
      await prefs.setString(
        nextPrayerTimeKey,
        '${_twoDigits(at.hour)}:${_twoDigits(at.minute)}',
      );
      await prefs.setString(
        nextPrayerDateKey,
        '${at.year.toString().padLeft(4, '0')}-${_twoDigits(at.month)}-${_twoDigits(at.day)}',
      );
    } catch (_) {
      // The widget is optional; ignore storage errors.
    }
  }

  static String _twoDigits(int value) => value.toString().padLeft(2, '0');

  void _refresh({bool notify = true}) {
    final at = _clock();
    final loc = _location;
    _computedFor = at;
    if (loc == null || !loc.isValid) {
      _today = null;
      _tomorrow = null;
    } else {
      final calc = calculator;
      _today = calc.compute(date: at, latitude: loc.latitude, longitude: loc.longitude);
      _tomorrow = calc.compute(
        date: DateTime(at.year, at.month, at.day + 1),
        latitude: loc.latitude,
        longitude: loc.longitude,
      );
    }
    unawaited(_publishNextPrayer());
    if (notify) notifyListeners();
  }
}
