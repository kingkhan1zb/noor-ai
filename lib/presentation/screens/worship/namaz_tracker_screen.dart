import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/l10n/worship_strings.dart';
import '../../../core/prayer/namaz_tracker.dart';
import '../../../core/prayer/prayer_times.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../widgets/noor_ornaments.dart';
import 'worship_widgets.dart';

/// Namaz tracker: the five daily prayers, the current and best streak and a
/// rolling seven-day report.
///
/// The log lives under its own SharedPreferences key
/// (`noor_worship_namaz_log`), next to the fasting log and never inside the
/// shared worship settings, so existing stored state is untouched.
class NamazTrackerScreen extends StatefulWidget {
  const NamazTrackerScreen({super.key});

  @override
  State<NamazTrackerScreen> createState() => _NamazTrackerScreenState();
}

class _NamazTrackerScreenState extends State<NamazTrackerScreen> {
  static const String logKey = 'noor_worship_namaz_log';

  SharedPreferences? _prefs;
  NamazLog _log = const NamazLog();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(logKey);
      final decoded = raw == null ? null : jsonDecode(raw);
      final log = decoded is Map
          ? NamazLog.fromJson(Map<String, dynamic>.from(decoded))
          : const NamazLog();
      if (!mounted) return;
      setState(() {
        _prefs = prefs;
        _log = log;
        _loading = false;
      });
    } catch (_) {
      // Without storage the tracker still works for the current session.
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _set(Prayer prayer, NamazStatus? status) async {
    final next = _log.withStatus(DateTime.now(), prayer, status);
    setState(() => _log = next);
    try {
      await _prefs?.setString(logKey, jsonEncode(next.toJson()));
    } catch (_) {
      // Keep the in-memory log when the write fails.
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final day = _log.day(today);
    return Scaffold(
      appBar: AppBar(title: Text(context.worship('worship.namaz.title'))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : NoorPage(
              scrollable: true,
              maxWidth: 720,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _StreakCard(
                    streak: namazStreak(_log, today),
                    best: bestNamazStreak(_log),
                    day: day,
                  ),
                  const SizedBox(height: 16),
                  _TodayCard(day: day, onSet: _set),
                  const SizedBox(height: 16),
                  _WeekCard(report: namazWeekReport(_log, today), log: _log),
                  const SizedBox(height: 12),
                  Text(
                    context.worship('worship.namaz.note'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
    );
  }
}

class _StreakCard extends StatelessWidget {
  const _StreakCard({required this.streak, required this.best, required this.day});

  final int streak;
  final int best;
  final NamazDay day;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: noor.heroGradient,
      ),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: noor.gold.withValues(alpha: 0.16),
                ),
                child: NoorIcon(NoorGlyph.crescent, size: 23, color: noor.goldInk),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(context.worship('worship.namaz.streak'), style: theme.textTheme.labelSmall),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: <Widget>[
                        Text(
                          '$streak',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontFamily: NoorFonts.heading,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(context.worship('worship.namaz.days'), style: theme.textTheme.labelSmall),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(context.worship('worship.namaz.bestStreak'), style: theme.textTheme.labelSmall),
                  Text('$best', style: theme.textTheme.titleLarge),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(NoorRadii.small + 4),
            ),
            child: Row(
              children: <Widget>[
                Icon(Icons.today_rounded, size: 17, color: noor.goldInk),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.worship('worship.namaz.todayProgress', <String, String>{
                      'done': '${day.offeredCount}',
                      'total': '${namazPrayers.length}',
                    }),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                for (final prayer in namazPrayers)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Icon(
                      day.statusOf(prayer) == null
                          ? Icons.circle_outlined
                          : day.statusOf(prayer) == NamazStatus.missed
                              ? Icons.close_rounded
                              : Icons.check_circle_rounded,
                      size: 15,
                      color: day.statusOf(prayer) == null
                          ? theme.colorScheme.outlineVariant
                          : day.statusOf(prayer) == NamazStatus.missed
                              ? theme.colorScheme.error
                              : noor.goldInk,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.day, required this.onSet});

  final NamazDay day;
  final void Function(Prayer prayer, NamazStatus? status) onSet;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SectionHeader(
            title: context.worship('worship.namaz.today'),
            subtitle: context.worship('worship.namaz.tapHint'),
          ),
          const SizedBox(height: 4),
          for (var index = 0; index < namazPrayers.length; index++) ...<Widget>[
            _PrayerRow(
              prayer: namazPrayers[index],
              status: day.statusOf(namazPrayers[index]),
              onSet: onSet,
            ),
            if (index != namazPrayers.length - 1) const Divider(height: 1),
          ],
        ],
      ),
    );
  }
}

class _PrayerRow extends StatelessWidget {
  const _PrayerRow({required this.prayer, required this.status, required this.onSet});

  final Prayer prayer;
  final NamazStatus? status;
  final void Function(Prayer prayer, NamazStatus? status) onSet;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          Icon(prayerIcon(prayer), size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              prayerLabel(context, prayer),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall,
            ),
          ),
          for (final option in NamazStatus.values)
            _StatusButton(
              status: option,
              current: status,
              onTap: () => onSet(prayer, status == option ? null : option),
            ),
        ],
      ),
    );
  }
}

class _StatusButton extends StatelessWidget {
  const _StatusButton({required this.status, required this.current, required this.onTap});

  final NamazStatus status;
  final NamazStatus? current;
  final VoidCallback onTap;

  IconData get _icon => switch (status) {
        NamazStatus.prayed => Icons.check_rounded,
        NamazStatus.jamaat => Icons.groups_rounded,
        NamazStatus.missed => Icons.close_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final selected = current == status;
    final color = switch (status) {
      NamazStatus.prayed => theme.colorScheme.primary,
      NamazStatus.jamaat => noor.goldInk,
      NamazStatus.missed => theme.colorScheme.error,
    };
    final label = context.worship('worship.namaz.status.${status.name}');
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: IconButton(
        onPressed: onTap,
        isSelected: selected,
        tooltip: selected ? context.worship('worship.namaz.clear') : label,
        visualDensity: VisualDensity.compact,
        style: IconButton.styleFrom(
          backgroundColor: selected ? color.withValues(alpha: 0.16) : null,
          foregroundColor: selected ? color : theme.colorScheme.outline,
          side: BorderSide(
            color: selected ? color.withValues(alpha: 0.5) : theme.colorScheme.outlineVariant,
          ),
          minimumSize: const Size(36, 36),
          padding: EdgeInsets.zero,
        ),
        icon: Icon(_icon, size: 18),
      ),
    );
  }
}

class _WeekCard extends StatelessWidget {
  const _WeekCard({required this.report, required this.log});

  final NamazWeekReport report;
  final NamazLog log;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SectionHeader(
            title: context.worship('worship.namaz.week'),
            subtitle: context.worship('worship.namaz.weekSummary', <String, String>{
              'offered': '${report.offeredTotal}',
              'slots': '${report.totalSlots}',
            }),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              for (final date in report.days)
                Expanded(child: _WeekDayChip(date: date, day: log.day(date))),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: _SummaryPill(
                  icon: Icons.groups_rounded,
                  label: context.worship('worship.namaz.jamaatCount', <String, String>{
                    'count': '${report.jamaatTotal}',
                  }),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SummaryPill(
                  icon: Icons.verified_rounded,
                  label: context.worship('worship.namaz.completeDays', <String, String>{
                    'count': '${report.completeDays}',
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final prayer in namazPrayers)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 72,
                    child: Text(
                      prayerLabel(context, prayer),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: report.offeredFor(prayer) / report.days.length,
                        minHeight: 6,
                        backgroundColor: theme.colorScheme.surfaceContainerHighest,
                        color: noor.accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 20,
                    child: Text(
                      '${report.offeredFor(prayer)}',
                      textAlign: TextAlign.end,
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _WeekDayChip extends StatelessWidget {
  const _WeekDayChip({required this.date, required this.day});

  final DateTime date;
  final NamazDay day;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final today = DateTime.now();
    final isToday = date.year == today.year && date.month == today.month && date.day == today.day;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: day.isComplete
              ? noor.gold.withValues(alpha: 0.2)
              : isToday
                  ? theme.colorScheme.primaryContainer.withValues(alpha: 0.45)
                  : null,
          border: Border.all(
            color: isToday
                ? noor.goldInk
                : day.isComplete
                    ? noor.gold.withValues(alpha: 0.45)
                    : Colors.transparent,
          ),
          borderRadius: BorderRadius.circular(NoorRadii.small + 2),
        ),
        child: Column(
          children: <Widget>[
            Text(
              context.worship('worship.hijri.weekday.${date.weekday}'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall,
            ),
            const SizedBox(height: 3),
            Text('${date.day}', style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              '${day.offeredCount}/${namazPrayers.length}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: day.isComplete ? noor.goldInk : theme.colorScheme.outline,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryPill extends StatelessWidget {
  const _SummaryPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(NoorRadii.small + 4),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 15, color: theme.colorScheme.primary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              maxLines: 2,
              style: theme.textTheme.labelSmall,
            ),
          ),
        ],
      ),
    );
  }
}
