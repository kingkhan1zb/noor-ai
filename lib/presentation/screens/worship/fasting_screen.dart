import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/worship_strings.dart';
import '../../../core/prayer/fasting.dart';
import '../../../core/prayer/hijri_calendar.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../widgets/noor_ornaments.dart';
import 'worship_widgets.dart';

/// Sunnah fasting tracker: this week and this month, a completed-day log,
/// the current streak and the next recommended fast.
class FastingScreen extends StatefulWidget {
  const FastingScreen({super.key});

  @override
  State<FastingScreen> createState() => _FastingScreenState();
}

class _FastingScreenState extends State<FastingScreen> {
  /// Own key: the fasting log never touches the shared worship settings.
  static const String logKey = 'noor_worship_fasting_log';

  SharedPreferences? _prefs;
  FastingLog _log = const FastingLog();
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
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
      final log = raw == null ? const FastingLog() : FastingLog.fromJson(jsonDecode(raw));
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

  Future<void> _toggle(DateTime day) async {
    final next = _log.withDay(day, !_log.isCompleted(day));
    setState(() => _log = next);
    try {
      await _prefs?.setString(logKey, jsonEncode(next.toJson()));
    } catch (_) {
      // Keep the in-memory log when the write fails.
    }
  }

  void _shiftMonth(int delta) => setState(() => _month = DateTime(_month.year, _month.month + delta));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.worship('worship.fasting.title'))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : NoorPage(
              scrollable: true,
              maxWidth: 720,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _StreakCard(log: _log),
                  const SizedBox(height: 16),
                  _WeekCard(log: _log, onToggle: _toggle),
                  const SizedBox(height: 16),
                  _MonthCard(
                    log: _log,
                    month: _month,
                    onToggle: _toggle,
                    onShift: _shiftMonth,
                  ),
                  const SizedBox(height: 16),
                  const _InfoSection(),
                  const SizedBox(height: 12),
                  Text(
                    context.worship('worship.fasting.prohibited'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    context.worship('worship.fasting.approximate'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
    );
  }
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _hijriLabel(BuildContext context, DateTime date) {
  final hijri = HijriDate.fromGregorian(date);
  final month = context.strings.isUrdu ? hijri.monthNameArabic : hijri.monthNameEnglish;
  return '${hijri.day} $month ${hijri.year}';
}

String _fastLabel(BuildContext context, RecommendedFast fast) {
  final kind = fast.kinds.first;
  return context.worship('worship.fasting.name.${kind.name}');
}

class _StreakCard extends StatelessWidget {
  const _StreakCard({required this.log});

  final FastingLog log;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final today = DateTime.now();
    final streak = currentFastStreak(log, today);
    final next = nextRecommendedFast(today);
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
                    Text(context.worship('worship.fasting.streak'), style: theme.textTheme.labelSmall),
                    Text(
                      '$streak',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontFamily: NoorFonts.heading,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(context.worship('worship.fasting.total'), style: theme.textTheme.labelSmall),
                  Text('${log.completedCount}', style: theme.textTheme.titleLarge),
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
                Icon(Icons.event_available_rounded, size: 17, color: noor.goldInk),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(context.worship('worship.fasting.next'), style: theme.textTheme.labelSmall),
                      Text(
                        next == null
                            ? context.worship('worship.fasting.noNext')
                            : context.worship(
                                'worship.fasting.nextOn',
                                <String, String>{
                                  'fast': _fastLabel(context, next),
                                  'date': formatWorshipDate(context, next.date),
                                },
                              ),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                if (next != null)
                  Text(
                    _hijriLabel(context, next.date),
                    style: theme.textTheme.labelSmall?.copyWith(color: noor.goldInk),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WeekCard extends StatelessWidget {
  const _WeekCard({required this.log, required this.onToggle});

  final FastingLog log;
  final ValueChanged<DateTime> onToggle;

  @override
  Widget build(BuildContext context) {
    final start = startOfWeek(DateTime.now());
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SectionHeader(
            title: context.worship('worship.fasting.thisWeek'),
            subtitle: context.worship('worship.fasting.tapHint'),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              for (var index = 0; index < 7; index++)
                Expanded(
                  child: _DayChip(
                    date: DateTime(start.year, start.month, start.day + index),
                    log: log,
                    onToggle: onToggle,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({required this.date, required this.log, required this.onToggle});

  final DateTime date;
  final FastingLog log;
  final ValueChanged<DateTime> onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final recommended = isRecommendedFastDay(date);
    final completed = log.isCompleted(date);
    final today = _sameDay(date, DateTime.now());
    final Color? background = completed
        ? noor.gold.withValues(alpha: 0.2)
        : today
            ? theme.colorScheme.primaryContainer.withValues(alpha: 0.45)
            : null;
    final borderColor = today
        ? noor.goldInk
        : recommended
            ? noor.gold.withValues(alpha: 0.45)
            : Colors.transparent;
    return Semantics(
      button: true,
      selected: completed,
      label: '${formatWorshipDate(context, date)} · ${_hijriLabel(context, date)}',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: InkWell(
          onTap: () => onToggle(date),
          borderRadius: BorderRadius.circular(NoorRadii.small + 2),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: background,
              border: Border.all(color: borderColor),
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
                Icon(
                  completed
                      ? Icons.check_circle_rounded
                      : recommended
                          ? Icons.star_rounded
                          : Icons.circle_outlined,
                  size: 13,
                  color: completed
                      ? noor.goldInk
                      : recommended
                          ? noor.accent
                          : theme.colorScheme.outlineVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MonthCard extends StatelessWidget {
  const _MonthCard({
    required this.log,
    required this.month,
    required this.onToggle,
    required this.onShift,
  });

  final FastingLog log;
  final DateTime month;
  final ValueChanged<DateTime> onToggle;
  final ValueChanged<int> onShift;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final days = DateTime(month.year, month.month + 1, 0).day;
    final leading = DateTime(month.year, month.month).weekday - 1;
    final cells = leading + days;
    final weeks = (cells / 7).ceil();
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: context.worship('worship.hijri.previousMonth'),
                icon: const Icon(Icons.chevron_left_rounded),
                onPressed: () => onShift(-1),
              ),
              Expanded(
                child: Column(
                  children: <Widget>[
                    Text(
                      '${monthName(context, month.month)} ${month.year}',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleSmall,
                    ),
                    Text(
                      context.worship('worship.fasting.thisMonth'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: context.worship('worship.hijri.nextMonth'),
                icon: const Icon(Icons.chevron_right_rounded),
                onPressed: () => onShift(1),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              for (var weekday = 1; weekday <= 7; weekday++)
                Expanded(
                  child: Text(
                    context.worship('worship.hijri.weekday.$weekday'),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          for (var week = 0; week < weeks; week++)
            Row(
              children: <Widget>[
                for (var slot = 0; slot < 7; slot++)
                  Expanded(
                    child: _monthCell(context, week * 7 + slot - leading + 1, days),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _monthCell(BuildContext context, int day, int daysInMonth) {
    if (day < 1 || day > daysInMonth) return const SizedBox(height: 38);
    final date = DateTime(month.year, month.month, day);
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final recommended = isRecommendedFastDay(date);
    final completed = log.isCompleted(date);
    final today = _sameDay(date, DateTime.now());
    return Semantics(
      button: true,
      selected: completed,
      label: '${formatWorshipDate(context, date)} · ${_hijriLabel(context, date)}',
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: InkWell(
          onTap: () => onToggle(date),
          borderRadius: BorderRadius.circular(NoorRadii.small),
          child: Container(
            height: 38,
            decoration: BoxDecoration(
              color: completed
                  ? noor.gold.withValues(alpha: 0.2)
                  : recommended
                      ? noor.gold.withValues(alpha: 0.07)
                      : null,
              border: Border.all(
                color: today
                    ? noor.goldInk
                    : recommended
                        ? noor.gold.withValues(alpha: 0.4)
                        : Colors.transparent,
              ),
              borderRadius: BorderRadius.circular(NoorRadii.small),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Text(
                  '$day',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: completed ? noor.goldInk : theme.colorScheme.onSurface,
                    fontWeight: today || completed ? FontWeight.w700 : null,
                  ),
                ),
                if (completed)
                  PositionedDirectional(
                    bottom: 2,
                    end: 2,
                    child: Icon(Icons.check_rounded, size: 11, color: noor.goldInk),
                  )
                else if (recommended)
                  PositionedDirectional(
                    bottom: 3,
                    end: 3,
                    child: Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: noor.accent),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoSection extends StatelessWidget {
  const _InfoSection();

  /// The next occurrence of [kind], or null within the search window.
  DateTime? _nextFor(RecommendedFastKind kind) {
    var cursor = DateTime.now();
    for (var offset = 0; offset < 400; offset++) {
      final date = DateTime(cursor.year, cursor.month, cursor.day + offset);
      if (recommendedFastKinds(date).contains(kind)) return date;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(
          title: context.worship('worship.fasting.info'),
          subtitle: context.worship('worship.fasting.subtitle'),
        ),
        const SizedBox(height: 8),
        for (final kind in RecommendedFastKind.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _InfoCard(kind: kind, next: _nextFor(kind)),
          ),
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.kind, required this.next});

  final RecommendedFastKind kind;
  final DateTime? next;

  IconData get _icon => switch (kind) {
        RecommendedFastKind.mondayThursday => Icons.calendar_month_rounded,
        RecommendedFastKind.ayyamAlBeed => Icons.brightness_3_rounded,
        RecommendedFastKind.ashura => Icons.water_drop_outlined,
        RecommendedFastKind.arafah => Icons.landscape_outlined,
        RecommendedFastKind.ramadan => Icons.nightlight_round,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.colorScheme.primaryContainer.withValues(alpha: noor.isDark ? 0.5 : 0.8),
            ),
            child: Icon(_icon, size: 18, color: noor.isDark ? noor.accent : NoorColors.emeraldDeep),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        context.worship('worship.fasting.name.${kind.name}'),
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    if (next != null)
                      Text(
                        formatWorshipDate(context, next!),
                        style: theme.textTheme.labelSmall?.copyWith(color: noor.goldInk),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  context.worship('worship.fasting.virtue.${kind.name}'),
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    Icon(Icons.menu_book_outlined, size: 13, color: theme.colorScheme.onSurfaceVariant),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        context.worship('worship.fasting.source.${kind.name}'),
                        style: theme.textTheme.labelSmall,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
