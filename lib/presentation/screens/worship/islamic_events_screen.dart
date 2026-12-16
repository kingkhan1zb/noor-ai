import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/phase3_strings.dart';
import '../../../core/notifications/reminder_service.dart';
import '../../../core/prayer/islamic_events.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../widgets/noor_ornaments.dart';

/// Reminders for Ayyam al-Beed, Ashura and Arafah.
///
/// Dates come from the existing Hijri calendar (an estimate). Notifications
/// use their own id range and channel, so prayer, Hifz, Azkar and Ramadan
/// reminders are untouched.
class IslamicEventsScreen extends StatefulWidget {
  const IslamicEventsScreen({super.key});

  @override
  State<IslamicEventsScreen> createState() => _IslamicEventsScreenState();
}

class _IslamicEventsScreenState extends State<IslamicEventsScreen> {
  static const String settingsKey = 'noor_event_reminders';

  SharedPreferences? _prefs;
  EventReminderSettings _settings = const EventReminderSettings();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(settingsKey);
      final decoded = raw == null ? null : jsonDecode(raw);
      final settings = decoded is Map
          ? EventReminderSettings.fromJson(Map<String, dynamic>.from(decoded))
          : const EventReminderSettings();
      if (!mounted) return;
      setState(() {
        _prefs = prefs;
        _settings = settings;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  ReminderService? _remindersOf(BuildContext context) {
    try {
      return context.read<ReminderService>();
    } on Object {
      return null;
    }
  }

  Future<void> _toggle(IslamicEvent event) async {
    final next = _settings.toggle(event);
    final service = _remindersOf(context);
    final title = context.p3('events.notification.title');
    final body = context.p3('events.notification.body.${event.name}');
    setState(() => _settings = next);
    try {
      await _prefs?.setString(settingsKey, jsonEncode(next.toJson()));
    } catch (_) {
      // Keep the in-memory setting when the write fails.
    }
    if (service == null) return;
    final id = islamicEventNotificationBaseId + event.index;
    if (next.isEnabled(event)) {
      final occurrence = nextIslamicEvent(event, DateTime.now());
      final at = DateTime(
        occurrence.gregorian.year,
        occurrence.gregorian.month,
        occurrence.gregorian.day,
        8,
      );
      await service.scheduleDateReminder(id: id, at: at, title: title, body: body);
    } else {
      await service.cancelDateReminder(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final urdu = context.strings.isUrdu;
    return Scaffold(
      appBar: AppBar(title: Text(context.p3('events.title'))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : NoorPage(
              scrollable: true,
              maxWidth: 720,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SoftCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(Icons.info_outline_rounded, size: 18, color: NoorTheme.of(context).goldInk),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            context.p3('events.approximate'),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final event in IslamicEvent.values) ...<Widget>[
                    _EventCard(
                      event: event,
                      enabled: _settings.isEnabled(event),
                      occurrence: nextIslamicEvent(event, now),
                      urdu: urdu,
                      onChanged: () => _toggle(event),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
            ),
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({
    required this.event,
    required this.enabled,
    required this.occurrence,
    required this.urdu,
    required this.onChanged,
  });

  final IslamicEvent event;
  final bool enabled;
  final IslamicEventOccurrence occurrence;
  final bool urdu;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final hijri = occurrence.hijri;
    final hijriLabel =
        '${hijri.day} ${urdu ? hijri.monthNameArabic : hijri.monthNameEnglish} ${hijri.year}';
    final gregorian = occurrence.gregorian;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      child: Row(
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.colorScheme.primaryContainer.withValues(alpha: 0.6),
            ),
            child: NoorIcon(NoorGlyph.crescent, size: 21, color: noor.goldInk),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(context.p3('events.${event.name}'), style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(context.p3('events.${event.name}.note'), style: theme.textTheme.bodySmall),
                const SizedBox(height: 4),
                Text(
                  context.p3('events.next', <String, String>{
                    'date': '$hijriLabel · ${gregorian.day}/${gregorian.month}/${gregorian.year}',
                  }),
                  style: theme.textTheme.labelSmall?.copyWith(color: noor.goldInk),
                ),
              ],
            ),
          ),
          Switch(value: enabled, onChanged: (_) => onChanged()),
        ],
      ),
    );
  }
}
