/// Suhoor (before Fajr) and Iftar (at Maghrib) reminders for Ramadan.
///
/// The scheduling lives in the Worship feature on purpose: the shared
/// `ReminderService` (owned by the notifications layer) stays untouched. Every
/// notification call is guarded, so the app still works on the web, on
/// desktop or when notification permission was denied.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../../core/date_utils.dart';
import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/worship_strings.dart';
import '../../../core/prayer/worship_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../widgets/noor_ornaments.dart';
import 'prayer_times_screen.dart';

/// SharedPreferences keys for the reminder toggles.
const String ramadanSuhoorEnabledKey = 'noor_ramadan_suhoor_reminder';
const String ramadanIftarEnabledKey = 'noor_ramadan_iftar_reminder';
const String ramadanSuhoorMinutesKey = 'noor_ramadan_suhoor_minutes';

/// Per-day fast log: `noor_ramadan_fast_2026-03-01`.
const String ramadanFastKeyPrefix = 'noor_ramadan_fast_';

/// Notification ids start here; each day uses two slots (suhoor, iftar).
const int ramadanNotificationBaseId = 3200;
const int ramadanNotificationHorizonDays = 10;

const String ramadanChannelId = 'noor_ramadan';
const String ramadanChannelName = 'Suhoor & Iftar';
const String ramadanChannelDescription = 'Suhoor and Iftar reminders';

/// Suhoor lead times offered in the UI, in minutes before Fajr.
const List<int> ramadanSuhoorMinuteOptions = <int>[15, 30, 45, 60];

/// Whether local notifications can be scheduled here. Mirrors the guard in
/// `ReminderService`: Android and iOS only, never on the web.
bool get ramadanRemindersSupported =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

/// Persisted Suhoor/Iftar reminder choices.
class RamadanReminderSettings {
  const RamadanReminderSettings({
    this.suhoorEnabled = false,
    this.iftarEnabled = false,
    this.suhoorMinutesBefore = 30,
  });

  final bool suhoorEnabled;
  final bool iftarEnabled;
  final int suhoorMinutesBefore;

  RamadanReminderSettings copyWith({
    bool? suhoorEnabled,
    bool? iftarEnabled,
    int? suhoorMinutesBefore,
  }) =>
      RamadanReminderSettings(
        suhoorEnabled: suhoorEnabled ?? this.suhoorEnabled,
        iftarEnabled: iftarEnabled ?? this.iftarEnabled,
        suhoorMinutesBefore: suhoorMinutesBefore ?? this.suhoorMinutesBefore,
      );
}

/// Reads the saved reminder toggles. Never throws.
Future<RamadanReminderSettings> loadRamadanReminderSettings() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final minutes = prefs.getInt(ramadanSuhoorMinutesKey) ?? 30;
    return RamadanReminderSettings(
      suhoorEnabled: prefs.getBool(ramadanSuhoorEnabledKey) ?? false,
      iftarEnabled: prefs.getBool(ramadanIftarEnabledKey) ?? false,
      suhoorMinutesBefore:
          ramadanSuhoorMinuteOptions.contains(minutes) ? minutes : 30,
    );
  } on Object {
    return const RamadanReminderSettings();
  }
}

/// Persists the reminder toggles. Storage failures are ignored.
Future<void> saveRamadanReminderSettings(RamadanReminderSettings settings) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(ramadanSuhoorEnabledKey, settings.suhoorEnabled);
    await prefs.setBool(ramadanIftarEnabledKey, settings.iftarEnabled);
    await prefs.setInt(ramadanSuhoorMinutesKey, settings.suhoorMinutesBefore);
  } on Object {
    // The toggles are a nicety; keep the defaults on a storage failure.
  }
}

/// Whether [day]'s fast is marked as kept.
Future<bool> loadRamadanFastMark(DateTime day) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('$ramadanFastKeyPrefix${dayKey(day)}') ?? false;
  } on Object {
    return false;
  }
}

/// Stores [day]'s fast mark.
Future<void> saveRamadanFastMark(DateTime day, bool value) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final key = '$ramadanFastKeyPrefix${dayKey(day)}';
    if (value) {
      await prefs.setBool(key, true);
    } else {
      await prefs.remove(key);
    }
  } on Object {
    // The mark is local bookkeeping only.
  }
}

/// English title of a Suhoor reminder.
String ramadanSuhoorTitle({bool urdu = false}) =>
    urdu ? 'Noor AI · سحری' : 'Noor AI · Suhoor';

/// English/Urdu body of a Suhoor reminder.
String ramadanSuhoorBody(DateTime fajr, int minutes, {bool urdu = false}) {
  final time = _clock(time: fajr, urdu: urdu);
  return urdu
      ? 'فجر $time پر ہے · سحری کے لیے $minutes منٹ باقی'
      : 'Fajr at $time · $minutes minutes left for suhoor';
}

/// English title of an Iftar reminder.
String ramadanIftarTitle({bool urdu = false}) =>
    urdu ? 'Noor AI · افطار' : 'Noor AI · Iftar';

/// English/Urdu body of an Iftar reminder.
String ramadanIftarBody(DateTime maghrib, {bool urdu = false}) {
  final time = _clock(time: maghrib, urdu: urdu);
  return urdu
      ? 'مغرب $time پر · افطار کا وقت ہو گیا'
      : 'Maghrib at $time · time to break the fast';
}

String _clock({required DateTime time, bool urdu = false}) {
  final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
  final minute = time.minute.toString().padLeft(2, '0');
  final suffix = time.hour < 12 ? (urdu ? 'صبح' : 'AM') : (urdu ? 'شام' : 'PM');
  return '$hour:$minute $suffix';
}

/// Schedules the Suhoor and Iftar local notifications.
class RamadanReminders {
  RamadanReminders();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  bool _initFailed = false;

  /// Stable id for one reminder: two slots per day keep the ids distinct.
  static int notificationId({required int dayOffset, required bool iftar}) =>
      ramadanNotificationBaseId + dayOffset * 2 + (iftar ? 1 : 0);

  Future<void> _ensureInitialized() async {
    if (_initialized || _initFailed) return;
    if (!ramadanRemindersSupported) {
      _initFailed = true;
      return;
    }
    try {
      tz.initializeTimeZones();
      try {
        final zone = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(zone.identifier));
      } on Object {
        // Keep the default time zone when the platform cannot report it.
      }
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
              ramadanChannelId,
              ramadanChannelName,
              description: ramadanChannelDescription,
              importance: Importance.high,
            ),
          );
      _initialized = true;
    } on Object {
      _initFailed = true;
    }
  }

  /// Asks for the notification permission. False when unavailable.
  Future<bool> requestPermissions() async {
    if (!ramadanRemindersSupported) return false;
    await _ensureInitialized();
    if (!_initialized) return false;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final android =
            _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
        return await android?.requestNotificationsPermission() ?? false;
      }
      final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      return await ios?.requestPermissions(alert: true, badge: true, sound: true) ?? false;
    } on Object {
      return false;
    }
  }

  /// Cancels every Suhoor and Iftar notification this scheduler can create.
  Future<void> cancel() async {
    if (!ramadanRemindersSupported) return;
    try {
      for (var day = 0; day < ramadanNotificationHorizonDays; day++) {
        await _plugin.cancel(id: notificationId(dayOffset: day, iftar: false));
        await _plugin.cancel(id: notificationId(dayOffset: day, iftar: true));
      }
    } on Object {
      // Nothing to cancel when the plugin is unavailable.
    }
  }

  /// Replaces the scheduled reminders with the next
  /// [ramadanNotificationHorizonDays] days computed from [controller].
  ///
  /// Past times are skipped, so a stale schedule never fires immediately.
  /// Called again whenever prayer settings or the location change.
  Future<void> schedule({
    required WorshipController controller,
    required RamadanReminderSettings settings,
    bool urdu = false,
  }) async {
    if (!settings.suhoorEnabled && !settings.iftarEnabled) {
      await cancel();
      return;
    }
    if (!ramadanRemindersSupported) return;
    final location = controller.location;
    final now = DateTime.now();
    if (location == null) {
      await cancel();
      return;
    }
    await _ensureInitialized();
    if (!_initialized) return;
    await cancel();
    try {
      for (var day = 0; day < ramadanNotificationHorizonDays; day++) {
        final date = DateTime(now.year, now.month, now.day + day);
        final times = controller.calculator.compute(
          date: date,
          latitude: location.latitude,
          longitude: location.longitude,
        );
        if (settings.suhoorEnabled) {
          final at = times.fajr.subtract(Duration(minutes: settings.suhoorMinutesBefore));
          if (at.isAfter(now)) {
            await _scheduleOne(
              id: notificationId(dayOffset: day, iftar: false),
              at: at,
              title: ramadanSuhoorTitle(urdu: urdu),
              body: ramadanSuhoorBody(times.fajr, settings.suhoorMinutesBefore, urdu: urdu),
            );
          }
        }
        if (settings.iftarEnabled) {
          final at = times.maghrib;
          if (at.isAfter(now)) {
            await _scheduleOne(
              id: notificationId(dayOffset: day, iftar: true),
              at: at,
              title: ramadanIftarTitle(urdu: urdu),
              body: ramadanIftarBody(at, urdu: urdu),
            );
          }
        }
      }
    } on Object {
      // Scheduling is unsupported here or permissions were not granted.
    }
  }

  Future<void> _scheduleOne({
    required int id,
    required DateTime at,
    required String title,
    required String body,
  }) async {
    final scheduled = tz.TZDateTime(
      tz.local,
      at.year,
      at.month,
      at.day,
      at.hour,
      at.minute,
    );
    if (!scheduled.isAfter(tz.TZDateTime.now(tz.local))) return;
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: scheduled,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          ramadanChannelId,
          ramadanChannelName,
          channelDescription: ramadanChannelDescription,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(presentSound: true),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }
}

/// Suhoor and Iftar reminder toggles, persisted in SharedPreferences and
/// rescheduled whenever the prayer settings or location change.
class RamadanRemindersCard extends StatefulWidget {
  const RamadanRemindersCard({super.key, required this.controller});

  final WorshipController controller;

  @override
  State<RamadanRemindersCard> createState() => _RamadanRemindersCardState();
}

class _RamadanRemindersCardState extends State<RamadanRemindersCard> {
  final RamadanReminders _reminders = RamadanReminders();
  RamadanReminderSettings _settings = const RamadanReminderSettings();
  bool _loaded = false;
  String? _signature;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    _load();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  Future<void> _load() async {
    final settings = await loadRamadanReminderSettings();
    if (!mounted) return;
    setState(() {
      _settings = settings;
      _loaded = true;
    });
    _signature = _currentSignature();
    await _reschedule();
  }

  /// Changes whenever a recomputed reminder would differ: location, the
  /// calculation settings, or today's Fajr/Maghrib.
  String? _currentSignature() {
    final location = widget.controller.location;
    if (location == null) return null;
    final settings = widget.controller.settings;
    final today = widget.controller.today;
    return '${location.latitude},${location.longitude}'
        '|${settings.method.name}|${settings.madhab.name}|${settings.highLatitudeRule.name}'
        '|${today?.fajr}|${today?.maghrib}';
  }

  void _onControllerChanged() {
    final signature = _currentSignature();
    if (signature == _signature) return;
    _signature = signature;
    _reschedule();
  }

  Future<void> _reschedule() async {
    if (!mounted) return;
    final urdu = context.strings.isUrdu;
    try {
      await _reminders.schedule(
        controller: widget.controller,
        settings: _settings,
        urdu: urdu,
      );
    } on Object {
      // Notifications are best effort; never break the Ramadan screen.
    }
  }

  Future<void> _persist() async {
    await saveRamadanReminderSettings(_settings);
    await _reschedule();
  }

  Future<void> _setSuhoor(bool value) async {
    final accepted = await _enable(value);
    if (accepted == null || !mounted) return;
    setState(() => _settings = _settings.copyWith(suhoorEnabled: accepted));
    await _persist();
  }

  Future<void> _setIftar(bool value) async {
    final accepted = await _enable(value);
    if (accepted == null || !mounted) return;
    setState(() => _settings = _settings.copyWith(iftarEnabled: accepted));
    await _persist();
  }

  /// Requests the permission when turning a reminder on. Returns the value to
  /// store, or null when the toggle must not change.
  Future<bool?> _enable(bool value) async {
    if (!value) return false;
    if (!ramadanRemindersSupported) {
      _snack(context.worship('worship.ramadan.reminders.unavailable'));
      return null;
    }
    final granted = await _reminders.requestPermissions();
    if (!mounted) return true;
    if (!granted) {
      _snack(context.worship('worship.ramadan.reminders.permissionDenied'));
    }
    return true;
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _setMinutes(int minutes) async {
    setState(() => _settings = _settings.copyWith(suhoorMinutesBefore: minutes));
    await _persist();
  }

  void _openPrayerTimes() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PrayerTimesScreen(controller: widget.controller),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final hasLocation = widget.controller.location != null;
    final editable = _loaded && ramadanRemindersSupported;
    return SoftCard(
      padding: const EdgeInsetsDirectional.fromSTEB(18, 16, 18, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              NoorIcon(NoorGlyph.lantern, size: 20, color: noor.goldInk),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.worship('worship.ramadan.reminders.title'),
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            context.worship('worship.ramadan.reminders.subtitle'),
            style: theme.textTheme.bodySmall,
          ),
          if (!hasLocation) ...<Widget>[
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Icon(Icons.place_outlined, size: 16, color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    context.worship('worship.ramadan.reminders.needLocation'),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                TextButton(
                  onPressed: _openPrayerTimes,
                  child: Text(context.worship('worship.ramadan.openPrayerTimes')),
                ),
              ],
            ),
          ],
          const SizedBox(height: 6),
          _ReminderToggle(
            icon: Icons.nights_stay_rounded,
            title: context.worship('worship.ramadan.reminders.suhoor'),
            subtitle: context.worship('worship.ramadan.reminders.suhoorBody'),
            value: _settings.suhoorEnabled,
            onChanged: editable ? _setSuhoor : null,
          ),
          if (_settings.suhoorEnabled) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              context.worship('worship.ramadan.reminders.minutesBefore'),
              style: theme.textTheme.labelSmall,
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                for (final minutes in ramadanSuhoorMinuteOptions)
                  ChoiceChip(
                    label: Text(
                      context.worship(
                        'worship.ramadan.reminders.minutesOption',
                        <String, String>{'minutes': '$minutes'},
                      ),
                    ),
                    selected: _settings.suhoorMinutesBefore == minutes,
                    visualDensity: VisualDensity.compact,
                    onSelected: editable ? (_) => _setMinutes(minutes) : null,
                  ),
              ],
            ),
          ],
          _ReminderToggle(
            icon: Icons.wb_twilight_rounded,
            title: context.worship('worship.ramadan.reminders.iftar'),
            subtitle: context.worship('worship.ramadan.reminders.iftarBody'),
            value: _settings.iftarEnabled,
            onChanged: editable ? _setIftar : null,
          ),
          if (!ramadanRemindersSupported)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                context.worship('worship.ramadan.reminders.unavailable'),
                style: theme.textTheme.labelSmall,
              ),
            ),
        ],
      ),
    );
  }
}

class _ReminderToggle extends StatelessWidget {
  const _ReminderToggle({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return Row(
      children: <Widget>[
        Icon(icon, size: 20, color: value ? noor.goldInk : theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: theme.textTheme.titleSmall),
              Text(subtitle, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
        Switch(value: value, onChanged: onChanged),
      ],
    );
  }
}

String? _lastSyncedSignature;

/// Reschedules the saved Suhoor/Iftar reminders for [controller] when any are
/// enabled, skipping work when nothing relevant changed.
///
/// Called by the Worship hub so a change in prayer settings or location
/// updates the notifications even when the Ramadan screen is closed.
Future<void> syncRamadanReminders(WorshipController controller, {bool urdu = false}) async {
  final settings = await loadRamadanReminderSettings();
  if (!settings.suhoorEnabled && !settings.iftarEnabled) return;
  final location = controller.location;
  final today = controller.today;
  if (location == null || today == null) return;
  final signature = '${location.latitude},${location.longitude}'
      '|${controller.settings.method.name}|${controller.settings.madhab.name}'
      '|${controller.settings.highLatitudeRule.name}'
      '|${today.fajr}|${today.maghrib}'
      '|${settings.suhoorEnabled}|${settings.iftarEnabled}|${settings.suhoorMinutesBefore}';
  if (signature == _lastSyncedSignature) return;
  _lastSyncedSignature = signature;
  try {
    await RamadanReminders().schedule(
      controller: controller,
      settings: settings,
      urdu: urdu,
    );
  } on Object {
    // Notifications are best effort.
  }
}
