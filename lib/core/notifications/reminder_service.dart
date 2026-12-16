import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../prayer/prayer_times.dart';

const int reminderNotificationId = 1001;
const String reminderChannelId = 'noor_revision';
const String reminderChannelName = 'Revision reminders';
const String reminderChannelDescription = 'Daily Hifz revision reminders';

/// Base of the per-plan reminder ids (3000..102999). Kept clear of the daily
/// reminder (1001) and the prayer ids (2000..2069).
const int planReminderBaseId = 3000;

/// Dedicated channel for prayer time (Adhan) notifications.
///
/// The channel plays the bundled Adhan recording
/// (`android/app/src/main/res/raw/adhan.ogg`): "Muslim calling to prayer" by
/// Aishatu98, from Wikimedia Commons, dedicated to the public domain under
/// CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/).
const String adhanChannelId = 'noor_adhan';
const String adhanChannelName = 'Adhan';
const String adhanChannelDescription = 'Adhan sound at each prayer time';
const String adhanRawResource = 'adhan';
const int prayerNotificationBaseId = 2000;

/// Morning and evening Azkar reminders. Above the plan range
/// (3000..102999) so they can never replace a Hifz plan reminder, and clear
/// of the daily reminder (1001) and the prayer ids (2000..2069).
const int azkarNotificationBaseId = 110000;
const int azkarMorningNotificationId = azkarNotificationBaseId;
const int azkarEveningNotificationId = azkarNotificationBaseId + 1;
const String azkarChannelId = 'noor_azkar';
const String azkarChannelName = 'Azkar';
const String azkarChannelDescription = 'Morning and evening adhkar reminders';

/// Islamic event reminders (Ayyam al-Beed, Ashura, Arafah). Above every
/// other range so they can never replace another notification.
const int islamicEventNotificationBaseId = 120000;
const String islamicEventChannelId = 'noor_islamic_events';
const String islamicEventChannelName = 'Islamic events';
const String islamicEventChannelDescription =
    'Reminders for Ayyam al-Beed, Ashura and Arafah';

/// Per-prayer Adhan offsets, in minutes, stored under their own
/// SharedPreferences keys (`noor_adhan_offset_<prayer>`).
///
/// They are deliberately kept outside [PrayerSettings] so the shared worship
/// model stays untouched; [schedulePrayerNotifications] reads them when it
/// schedules each notification.
const String adhanOffsetKeyPrefix = 'noor_adhan_offset_';
const int adhanOffsetMinMinutes = -30;
const int adhanOffsetMaxMinutes = 60;
const int adhanOffsetStepMinutes = 5;

/// Clamps an offset to the range offered by the settings UI.
int clampAdhanOffset(int minutes) =>
    minutes.clamp(adhanOffsetMinMinutes, adhanOffsetMaxMinutes);

/// Reads every saved per-prayer offset. Missing entries are `0`.
///
/// Never throws: without the plugin (unit tests, unsupported platforms) all
/// offsets are treated as zero.
Future<Map<String, int>> loadAdhanOffsets() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return <String, int>{
      for (final prayer in Prayer.values)
        prayer.name: prefs.getInt('$adhanOffsetKeyPrefix${prayer.name}') ?? 0,
    };
  } catch (_) {
    return <String, int>{};
  }
}

/// Persists one prayer's offset. Returns the clamped value that was stored.
Future<int> saveAdhanOffset(String prayerName, int minutes) async {
  final value = clampAdhanOffset(minutes);
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('$adhanOffsetKeyPrefix$prayerName', value);
  } catch (_) {
    // Offsets are a nicety; a storage failure keeps the default schedule.
  }
  return value;
}

/// One Adhan notification to schedule.
class PrayerNotification {
  const PrayerNotification({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
  });

  final int id;
  final DateTime at;
  final String title;
  final String body;
}

/// Stable id for a prayer on a day: 10 slots per day keep each prayer distinct.
int prayerNotificationId({required int dayOffset, required int prayerIndex}) =>
    prayerNotificationBaseId + dayOffset * 10 + prayerIndex;

/// Every id the prayer scheduler can use, so toggles can cancel them all.
Iterable<int> prayerNotificationIds({int days = 10}) sync* {
  for (var day = 0; day < days; day++) {
    for (var prayer = 0; prayer < 7; prayer++) {
      yield prayerNotificationId(dayOffset: day, prayerIndex: prayer);
    }
  }
}

/// SharedPreferences key holding the UI language code (`en` or `ur`).
///
/// Kept in sync with `PreferencesStore.languageKey`; duplicated here so the
/// notification layer does not depend on the storage wrapper.
const String uiLanguageKey = 'noor_ui_language';

/// True when the saved UI language is Urdu.
///
/// Never throws: when the plugin is unavailable (unit tests, unsupported
/// platforms) the app keeps the English wording.
Future<bool> urduUiEnabled() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(uiLanguageKey) == 'ur';
  } catch (_) {
    return false;
  }
}

/// Title of the daily revision reminder. English is unchanged from before.
String reminderTitle({bool urdu = false}) =>
    urdu ? 'دہرائی کی یاد دہانی' : 'Revision reminder';

/// Body of the daily revision reminder, in English or Urdu.
String reminderBody(int dueCount, {bool urdu = false}) {
  if (urdu) {
    if (dueCount <= 0) return 'چند آیات دہرائی کے لیے باقی ہیں';
    return dueCount == 1 ? '1 آیت دہرائی کے لیے باقی ہے' : '$dueCount آیات دہرائی کے لیے باقی ہیں';
  }
  if (dueCount <= 0) return 'A few verses are waiting for revision';
  return dueCount == 1 ? '1 verse is due for revision' : '$dueCount verses are due for revision';
}

/// One Hifz plan's reminder, scheduled at the same time as the daily one.
class PlanReminder {
  const PlanReminder({
    required this.planId,
    required this.planTitle,
    required this.dueCount,
  });

  final String planId;
  final String planTitle;
  final int dueCount;
}

/// Stable notification id for a plan: a deterministic FNV-1a hash of its id
/// keeps the same plan on the same slot across launches (unlike [hashCode]).
int planReminderNotificationId(String planId) {
  var hash = 0x811c9dc5;
  for (final unit in planId.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0x7fffffff;
  }
  return planReminderBaseId + (hash % 100000);
}

/// Title of a per-plan reminder.
String planReminderTitle({bool urdu = false}) =>
    urdu ? 'Noor AI · حفظ دہرائی' : 'Noor AI · Hifz revision';

/// Body of a per-plan reminder: the plan title followed by its due count.
String planReminderBody({
  required String planTitle,
  required int dueCount,
  bool urdu = false,
}) {
  if (urdu) {
    if (dueCount <= 0) return '$planTitle · آج کچھ باقی نہیں';
    return dueCount == 1
        ? '$planTitle · 1 آیت باقی'
        : '$planTitle · $dueCount آیات باقی';
  }
  if (dueCount <= 0) return '$planTitle · nothing due today';
  return dueCount == 1
      ? '$planTitle · 1 verse due'
      : '$planTitle · $dueCount verses due';
}

/// Urdu label for a prayer's English name; unknown names pass through.
String urduPrayerName(String name) => switch (name) {
      'Fajr' => 'فجر',
      'Sunrise' => 'طلوعِ آفتاب',
      'Dhuhr' => 'ظہر',
      'Asr' => 'عصر',
      'Maghrib' => 'مغرب',
      'Isha' => 'عشاء',
      _ => name,
    };

/// Title of an Adhan notification. The brand stays in Latin script.
String prayerTitle(String name, {bool urdu = false}) =>
    urdu ? 'Noor AI · ${urduPrayerName(name)}' : 'Noor AI · $name';

/// Body of an Adhan notification, in English or Urdu.
String prayerBody(String name, {bool urdu = false}) {
  if (!urdu) return 'It is time for $name prayer.';
  return 'نمازِ ${urduPrayerName(name)} کا وقت ہو گیا ہے۔';
}

DateTime nextReminderTime(DateTime now, int hour, int minute) {
  final today = DateTime(now.year, now.month, now.day, hour, minute);
  if (today.isAfter(now)) return today;
  return DateTime(now.year, now.month, now.day + 1, hour, minute);
}

class ReminderService {
  ReminderService({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    if (kIsWeb) return;
    try {
      tz.initializeTimeZones();
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (_) {
      // Keep the default time zone when the platform cannot report it.
      tz.setLocalLocation(tz.UTC);
    }
    if (defaultTargetPlatform != TargetPlatform.android && defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      await _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(
            const AndroidNotificationChannel(
              reminderChannelId,
              reminderChannelName,
              description: reminderChannelDescription,
            ),
          );
    } catch (_) {
      // Notifications are unavailable on this platform or configuration.
      return;
    }
  }

  Future<bool> requestPermissions() async {
    if (kIsWeb) return false;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
        return await android?.requestNotificationsPermission() ?? false;
      }
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
        return await ios?.requestPermissions(alert: true, badge: true, sound: true) ?? false;
      }
    } catch (_) {
      // Permission APIs are only available on Android and iOS.
      return false;
    }
    return false;
  }

  Future<void> scheduleDailyReminder({required TimeOfDay time, required int dueCount}) async {
    if (kIsWeb) return;
    try {
      await _plugin.cancel(id: reminderNotificationId);
      final urdu = await urduUiEnabled();
      final next = nextReminderTime(_clock(), time.hour, time.minute);
      final scheduled = tz.TZDateTime(tz.local, next.year, next.month, next.day, time.hour, time.minute);
      await _plugin.zonedSchedule(
        id: reminderNotificationId,
        title: reminderTitle(urdu: urdu),
        body: reminderBody(dueCount, urdu: urdu),
        scheduledDate: scheduled,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            reminderChannelId,
            reminderChannelName,
            channelDescription: reminderChannelDescription,
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (_) {
      // Scheduling is unsupported here or permissions were not granted.
      return;
    }
  }

  /// Schedules (or replaces) one reminder per Hifz plan, at [time].
  ///
  /// Each plan keeps a stable id ([planReminderNotificationId]), so
  /// re-scheduling only replaces that plan's notification. The daily reminder
  /// is untouched.
  Future<void> schedulePlanReminders({
    required List<PlanReminder> reminders,
    required TimeOfDay time,
  }) async {
    for (final reminder in reminders) {
      await schedulePlanReminder(
        planId: reminder.planId,
        planTitle: reminder.planTitle,
        dueCount: reminder.dueCount,
        time: time,
      );
    }
  }

  /// Schedules (or replaces) the reminder for one Hifz plan.
  Future<void> schedulePlanReminder({
    required String planId,
    required String planTitle,
    required int dueCount,
    required TimeOfDay time,
  }) async {
    if (kIsWeb) return;
    try {
      final urdu = await urduUiEnabled();
      final next = nextReminderTime(_clock(), time.hour, time.minute);
      final scheduled = tz.TZDateTime(
        tz.local,
        next.year,
        next.month,
        next.day,
        time.hour,
        time.minute,
      );
      final id = planReminderNotificationId(planId);
      await _plugin.cancel(id: id);
      await _plugin.zonedSchedule(
        id: id,
        title: planReminderTitle(urdu: urdu),
        body: planReminderBody(
          planTitle: planTitle,
          dueCount: dueCount,
          urdu: urdu,
        ),
        scheduledDate: scheduled,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            reminderChannelId,
            reminderChannelName,
            channelDescription: reminderChannelDescription,
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (_) {
      // Scheduling is unsupported here or permissions were not granted.
      return;
    }
  }

  /// Cancels the reminder of a deleted or muted plan.
  Future<void> cancelPlanReminder(String planId) async {
    if (kIsWeb) return;
    try {
      await _plugin.cancel(id: planReminderNotificationId(planId));
    } catch (_) {
      // Nothing to cancel when the plugin is unavailable.
      return;
    }
  }

  /// Cancels several plans' reminders at once.
  Future<void> cancelPlanReminders(Iterable<String> planIds) async {
    for (final planId in planIds) {
      await cancelPlanReminder(planId);
    }
  }

  Future<void> cancelAll() async {
    if (kIsWeb) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {
      // Nothing to cancel when the plugin is unavailable.
      return;
    }
  }

  // ── Adhan (prayer time) notifications ─────────────────────────────────────

  /// Creates the `noor_adhan` channel with the bundled Adhan sound. Safe to
  /// call repeatedly; the plugin must already be initialised by [init].
  Future<void> ensurePrayerChannel() async {
    if (kIsWeb) return;
    if (defaultTargetPlatform != TargetPlatform.android && defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(
            const AndroidNotificationChannel(
              adhanChannelId,
              adhanChannelName,
              description: adhanChannelDescription,
              importance: Importance.high,
              playSound: true,
              sound: RawResourceAndroidNotificationSound(adhanRawResource),
            ),
          );
    } catch (_) {
      // Channel creation is unsupported here; scheduled notifications simply
      // use the plugin's default channel.
    }
  }

  /// Replaces any previously scheduled Adhan notifications with [notifications].
  ///
  /// Past times are skipped, so a stale schedule never fires immediately. Each
  /// notification is shifted by its prayer's saved offset (see
  /// [adhanOffsetKeyPrefix]); the prayer is recovered from the id scheme in
  /// [prayerNotificationId].
  Future<void> schedulePrayerNotifications(List<PrayerNotification> notifications) async {
    if (kIsWeb) return;
    await cancelPrayerNotifications();
    final offsets = await loadAdhanOffsets();
    try {
      for (final notification in notifications) {
        final prayer = _prayerForNotificationId(notification.id);
        final offset = prayer == null ? 0 : offsets[prayer.name] ?? 0;
        final local = notification.at.add(Duration(minutes: offset)).toLocal();
        final scheduled = tz.TZDateTime(
          tz.local,
          local.year,
          local.month,
          local.day,
          local.hour,
          local.minute,
        );
        if (!scheduled.isAfter(tz.TZDateTime.now(tz.local))) continue;
        await _plugin.zonedSchedule(
          id: notification.id,
          title: notification.title,
          body: notification.body,
          scheduledDate: scheduled,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              adhanChannelId,
              adhanChannelName,
              channelDescription: adhanChannelDescription,
              importance: Importance.high,
              priority: Priority.high,
              playSound: true,
              sound: RawResourceAndroidNotificationSound(adhanRawResource),
            ),
            // iOS plays the default notification sound. A custom Adhan needs
            // the audio file added to the Runner target in Xcode and must be
            // shorter than 30 seconds for notification sounds.
            iOS: DarwinNotificationDetails(presentSound: true),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (_) {
      // Scheduling is unsupported here or permissions were not granted.
      return;
    }
  }

  /// The prayer encoded in a notification id, or null for a foreign id.
  static Prayer? _prayerForNotificationId(int id) {
    final index = id % 10;
    if (index < 0 || index >= Prayer.values.length) return null;
    return Prayer.values[index];
  }

  /// Cancels every Adhan notification id used by the scheduler.
  Future<void> cancelPrayerNotifications() async {
    if (kIsWeb) return;
    try {
      for (final id in prayerNotificationIds()) {
        await _plugin.cancel(id: id);
      }
    } catch (_) {
      // Nothing to cancel when the plugin is unavailable.
      return;
    }
  }

  // ── Azkar (morning and evening) notifications ────────────────────────────

  /// Schedules (or replaces) one Azkar reminder at [time].
  ///
  /// [title] and [body] come from the UI layer, so the notification follows
  /// the same localisation as the screen. [id] must be one of
  /// [azkarMorningNotificationId] or [azkarEveningNotificationId]; each keeps
  /// its own slot and never touches other notifications.
  Future<void> scheduleAzkarReminder({
    required int id,
    required TimeOfDay time,
    required String title,
    required String body,
  }) async {
    if (kIsWeb) return;
    if (id != azkarMorningNotificationId && id != azkarEveningNotificationId) return;
    try {
      final next = nextReminderTime(_clock(), time.hour, time.minute);
      final scheduled = tz.TZDateTime(
        tz.local,
        next.year,
        next.month,
        next.day,
        time.hour,
        time.minute,
      );
      await _plugin.cancel(id: id);
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduled,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            azkarChannelId,
            azkarChannelName,
            channelDescription: azkarChannelDescription,
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (_) {
      // Scheduling is unsupported here or permissions were not granted.
      return;
    }
  }

  /// Cancels one Azkar reminder.
  Future<void> cancelAzkarReminder(int id) async {
    if (kIsWeb) return;
    try {
      await _plugin.cancel(id: id);
    } catch (_) {
      // Nothing to cancel when the plugin is unavailable.
      return;
    }
  }

  // ── Islamic event notifications ──────────────────────────────────────────

  /// Schedules a one-off reminder at [at]'s date and time.
  ///
  /// Used by the Hijri event screen; it does not repeat and never touches the
  /// recurring reminder ids.
  Future<void> scheduleDateReminder({
    required int id,
    required DateTime at,
    required String title,
    required String body,
  }) async {
    if (kIsWeb) return;
    try {
      final local = at.toLocal();
      final scheduled = tz.TZDateTime(
        tz.local,
        local.year,
        local.month,
        local.day,
        local.hour,
        local.minute,
      );
      if (!scheduled.isAfter(tz.TZDateTime.now(tz.local))) return;
      await _plugin.cancel(id: id);
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduled,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            islamicEventChannelId,
            islamicEventChannelName,
            channelDescription: islamicEventChannelDescription,
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (_) {
      // Scheduling is unsupported here or permissions were not granted.
      return;
    }
  }

  /// Cancels one event reminder.
  Future<void> cancelDateReminder(int id) async {
    if (kIsWeb) return;
    try {
      await _plugin.cancel(id: id);
    } catch (_) {
      // Nothing to cancel when the plugin is unavailable.
      return;
    }
  }
}
