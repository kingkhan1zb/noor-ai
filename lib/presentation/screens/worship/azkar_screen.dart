import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/worship_strings.dart';
import '../../../core/notifications/reminder_service.dart';
import '../../../core/prayer/azkar.dart';
import '../../../core/prayer/duas.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../widgets/noor_ornaments.dart';

/// Morning and evening Azkar with a per-zikr counter and two daily reminders.
///
/// The Arabic text comes from the bundled, sourced duas library (Hisn
/// al-Muslim chapter 27); nothing is generated here. Counters live under
/// `noor_azkar_counts` and reminders under `noor_azkar_<period>_<field>`, so no
/// existing key is touched.
class AzkarScreen extends StatefulWidget {
  const AzkarScreen({super.key});

  @override
  State<AzkarScreen> createState() => _AzkarScreenState();
}

class _AzkarScreenState extends State<AzkarScreen> {
  static const String countsKey = 'noor_azkar_counts';

  static String _reminderKey(AzkarPeriod period, String field) =>
      'noor_azkar_${period.name}_$field';

  final DuaLibrary _library = DuaLibrary();
  late Future<List<Dua>> _future;
  SharedPreferences? _prefs;
  AzkarCounts _counts = const AzkarCounts();
  AzkarPeriod _period = AzkarPeriod.morning;
  final Map<AzkarPeriod, AzkarReminder> _reminders = <AzkarPeriod, AzkarReminder>{
    AzkarPeriod.morning: const AzkarReminder(hour: 6, minute: 30),
    AzkarPeriod.evening: const AzkarReminder(hour: 18, minute: 30),
  };
  bool _settingsLoaded = false;

  @override
  void initState() {
    super.initState();
    _future = _library.load();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(countsKey);
      final decoded = raw == null ? null : jsonDecode(raw);
      final counts = decoded is Map
          ? AzkarCounts.fromJson(Map<String, dynamic>.from(decoded))
          : const AzkarCounts();
      final reminders = <AzkarPeriod, AzkarReminder>{
        for (final period in AzkarPeriod.values)
          period: AzkarReminder(
            enabled: prefs.getBool(_reminderKey(period, 'enabled')) ?? false,
            hour: prefs.getInt(_reminderKey(period, 'hour')) ??
                (period == AzkarPeriod.morning ? 6 : 18),
            minute: prefs.getInt(_reminderKey(period, 'minute')) ?? 30,
          ),
      };
      if (!mounted) return;
      setState(() {
        _prefs = prefs;
        _counts = counts;
        _reminders
          ..clear()
          ..addAll(reminders);
        _settingsLoaded = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _settingsLoaded = true);
    }
  }

  Future<void> _saveCounts(AzkarCounts next) async {
    setState(() => _counts = next);
    try {
      await _prefs?.setString(countsKey, jsonEncode(next.toJson()));
    } catch (_) {
      // Keep the in-memory counters when the write fails.
    }
  }

  ReminderService? _remindersOf(BuildContext context) {
    try {
      return context.read<ReminderService>();
    } on Object {
      return null;
    }
  }

  Future<void> _updateReminder(AzkarPeriod period, AzkarReminder next) async {
    final title = context.worship('worship.azkar.notification.title.${period.name}');
    final body = context.worship('worship.azkar.notification.body');
    final service = _remindersOf(context);
    setState(() => _reminders[period] = next);
    await _prefs?.setBool(_reminderKey(period, 'enabled'), next.enabled);
    await _prefs?.setInt(_reminderKey(period, 'hour'), next.hour);
    await _prefs?.setInt(_reminderKey(period, 'minute'), next.minute);
    if (service == null) return;
    final id = period == AzkarPeriod.morning
        ? azkarMorningNotificationId
        : azkarEveningNotificationId;
    if (next.enabled) {
      await service.scheduleAzkarReminder(
        id: id,
        time: TimeOfDay(hour: next.hour, minute: next.minute),
        title: title,
        body: body,
      );
    } else {
      await service.cancelAzkarReminder(id);
    }
  }

  Future<void> _pickTime(AzkarPeriod period) async {
    final current = _reminders[period] ?? const AzkarReminder();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current.hour, minute: current.minute),
    );
    if (picked == null || !mounted) return;
    await _updateReminder(
      period,
      current.copyWith(hour: picked.hour, minute: picked.minute),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.worship('worship.azkar.title'))),
      body: NoorPage(
        scrollable: true,
        maxWidth: 720,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _PeriodCard(
              period: _period,
              onChanged: (period) => setState(() => _period = period),
            ),
            const SizedBox(height: 12),
            if (_settingsLoaded)
              _ReminderCard(
                reminders: _reminders,
                onToggle: (period, enabled) => _updateReminder(
                  period,
                  (_reminders[period] ?? const AzkarReminder()).copyWith(enabled: enabled),
                ),
                onPickTime: _pickTime,
              ),
            const SizedBox(height: 12),
            FutureBuilder<List<Dua>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return SoftCard(
                    child: TextButton.icon(
                      onPressed: () => setState(() => _future = _library.load()),
                      icon: const Icon(Icons.refresh_rounded),
                      label: Text(context.worship('worship.retry')),
                    ),
                  );
                }
                final duas = snapshot.data;
                if (duas == null) return const Center(child: CircularProgressIndicator());
                final azkar = morningEveningAzkar(duas);
                if (azkar.isEmpty) {
                  return Text(
                    context.worship('worship.azkar.empty'),
                    textAlign: TextAlign.center,
                  );
                }
                final done = _counts.completed(_period, azkar.map((dua) => dua.id));
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            context.worship('worship.azkar.progress', <String, String>{
                              'done': '$done',
                              'total': '${azkar.length}',
                            }),
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        IconButton(
                          tooltip: context.worship('worship.azkar.resetPeriod'),
                          onPressed: done == 0
                              ? null
                              : () => _saveCounts(_counts.resetPeriod(_period)),
                          icon: const Icon(Icons.restart_alt_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    for (var index = 0; index < azkar.length; index++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _AzkarTile(
                          key: ValueKey<String>('${_period.name}:${azkar[index].id}'),
                          dua: azkar[index],
                          index: index,
                          count: _counts.count(_period, azkar[index].id),
                          onAdd: () => _saveCounts(
                            _counts.increment(_period, azkar[index].id),
                          ),
                          onReset: () => _saveCounts(
                            _counts.reset(_period, azkar[index].id),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _PeriodCard extends StatelessWidget {
  const _PeriodCard({required this.period, required this.onChanged});

  final AzkarPeriod period;
  final ValueChanged<AzkarPeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(Icons.verified_outlined, size: 19, color: noor.goldInk),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      context.worship('worship.azkar.sourceNote'),
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context.worship('worship.azkar.eveningNote'),
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              for (final value in AzkarPeriod.values)
                ChoiceChip(
                  label: Text(context.worship(value.labelKey)),
                  selected: value == period,
                  onSelected: (_) => onChanged(value),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReminderCard extends StatelessWidget {
  const _ReminderCard({
    required this.reminders,
    required this.onToggle,
    required this.onPickTime,
  });

  final Map<AzkarPeriod, AzkarReminder> reminders;
  final void Function(AzkarPeriod period, bool enabled) onToggle;
  final ValueChanged<AzkarPeriod> onPickTime;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SectionHeader(
            title: context.worship('worship.azkar.reminders'),
            subtitle: null,
          ),
          for (final period in AzkarPeriod.values)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      context.worship('worship.azkar.reminder.${period.name}'),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  TextButton(
                    onPressed: () => onPickTime(period),
                    child: Text(
                      MaterialLocalizations.of(context).formatTimeOfDay(
                        TimeOfDay(
                          hour: reminders[period]?.hour ?? 6,
                          minute: reminders[period]?.minute ?? 30,
                        ),
                        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
                      ),
                    ),
                  ),
                  Switch(
                    value: reminders[period]?.enabled ?? false,
                    onChanged: (enabled) => onToggle(period, enabled),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _AzkarTile extends StatelessWidget {
  const _AzkarTile({
    super.key,
    required this.dua,
    required this.index,
    required this.count,
    required this.onAdd,
    required this.onReset,
  });

  final Dua dua;
  final int index;
  final int count;
  final VoidCallback onAdd;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final strings = context.strings;
    final translation = dua.translation(urdu: strings.isUrdu);
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  dua.title(urdu: strings.isUrdu),
                  style: theme.textTheme.titleSmall,
                ),
              ),
              NoorBadge(
                label: '${index + 1}',
                glyph: NoorGlyph.star8,
                tint: count > 0 ? noor.goldInk : theme.colorScheme.outline,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Directionality(
            textDirection: TextDirection.rtl,
            child: Text(
              dua.arabic,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontFamily: NoorFonts.quran,
                fontFamilyFallback: const <String>[NoorFonts.quranFallback],
                fontSize: 20,
                height: 1.9,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          if (translation.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(translation, style: theme.textTheme.bodySmall),
          ],
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Icon(Icons.menu_book_outlined, size: 14, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  dua.source,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall,
                ),
              ),
              if (count > 0)
                IconButton(
                  tooltip: context.worship('worship.azkar.resetOne'),
                  visualDensity: VisualDensity.compact,
                  onPressed: onReset,
                  icon: const Icon(Icons.restart_alt_rounded, size: 19),
                ),
              const SizedBox(width: 4),
              FilledButton.tonalIcon(
                onPressed: onAdd,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text('$count'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
