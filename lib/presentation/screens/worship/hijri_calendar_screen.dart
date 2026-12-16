import 'package:flutter/material.dart';

import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/worship_strings.dart';
import '../../../core/prayer/hijri_calendar.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../widgets/noor_ornaments.dart';
import 'worship_widgets.dart';

/// A date the Islamic calendar marks, recurring every Hijri year.
class _IslamicDay {
  const _IslamicDay(this.month, this.day, this.labelKey);

  final int month;
  final int day;
  final String labelKey;
}

const List<_IslamicDay> _islamicDays = <_IslamicDay>[
  _IslamicDay(1, 1, 'worship.hijri.day.newYear'),
  _IslamicDay(1, 10, 'worship.hijri.day.ashura'),
  _IslamicDay(3, 12, 'worship.hijri.day.mawlid'),
  _IslamicDay(7, 27, 'worship.hijri.day.isra'),
  _IslamicDay(9, 1, 'worship.hijri.day.ramadan'),
  _IslamicDay(10, 1, 'worship.hijri.day.eidFitr'),
  _IslamicDay(12, 9, 'worship.hijri.day.arafah'),
  _IslamicDay(12, 10, 'worship.hijri.day.eidAdha'),
];

/// The next occurrence of an [_islamicDays] entry.
class _UpcomingDay {
  const _UpcomingDay({required this.date, required this.hijri, required this.labelKey});

  final DateTime date;
  final HijriDate hijri;
  final String labelKey;
}

enum _CalendarMode { hijri, gregorian }

/// Full Hijri calendar: today, a month grid with a Hijri/Gregorian toggle and
/// the upcoming important Islamic days.
class HijriCalendarScreen extends StatefulWidget {
  const HijriCalendarScreen({super.key});

  @override
  State<HijriCalendarScreen> createState() => _HijriCalendarScreenState();
}

class _HijriCalendarScreenState extends State<HijriCalendarScreen> {
  late DateTime _today;
  late HijriDate _hijriMonth;
  late DateTime _gregorianMonth;
  late DateTime _selectedDay;
  _CalendarMode _mode = _CalendarMode.hijri;

  @override
  void initState() {
    super.initState();
    _resetToToday(select: true);
  }

  void _resetToToday({bool select = false}) {
    _today = _dayOnly(DateTime.now());
    final today = HijriCalendar.fromGregorian(_today);
    _hijriMonth = HijriDate(today.year, today.month, 1);
    _gregorianMonth = DateTime(_today.year, _today.month, 1);
    if (select) _selectedDay = _today;
  }

  static DateTime _dayOnly(DateTime date) => DateTime(date.year, date.month, date.day);

  static int _daysBetween(DateTime from, DateTime to) => DateTime.utc(to.year, to.month, to.day)
      .difference(DateTime.utc(from.year, from.month, from.day))
      .inDays;

  void _shiftMonth(int delta) {
    setState(() {
      if (_mode == _CalendarMode.hijri) {
        var year = _hijriMonth.year;
        var month = _hijriMonth.month + delta;
        while (month < 1) {
          month += 12;
          year--;
        }
        while (month > 12) {
          month -= 12;
          year++;
        }
        _hijriMonth = HijriDate(year, month, 1);
      } else {
        _gregorianMonth = DateTime(_gregorianMonth.year, _gregorianMonth.month + delta, 1);
      }
    });
  }

  void _goToday() => setState(() => _resetToToday(select: true));

  /// Every Gregorian day shown in the grid, in display order.
  List<DateTime> get _gridDays {
    if (_mode == _CalendarMode.hijri) {
      final start = HijriCalendar.toGregorian(_hijriMonth);
      return <DateTime>[
        for (var i = 0; i < _hijriMonth.monthLength; i++)
          DateTime(start.year, start.month, start.day + i),
      ];
    }
    final days = DateTime(_gregorianMonth.year, _gregorianMonth.month + 1, 0).day;
    return <DateTime>[
      for (var day = 1; day <= days; day++)
        DateTime(_gregorianMonth.year, _gregorianMonth.month, day),
    ];
  }

  String _hijriText(BuildContext context, HijriDate date) {
    final month = context.strings.isUrdu ? date.monthNameArabic : date.monthNameEnglish;
    return '${date.day} $month ${date.year}';
  }

  String _relativeLabel(BuildContext context, DateTime date) {
    final days = _daysBetween(_today, date);
    if (days <= 0) return context.worship('worship.hijri.today');
    if (days == 1) return context.worship('worship.hijri.tomorrow');
    return context.worship('worship.hijri.daysUntil', <String, String>{'days': '$days'});
  }

  String? _importantLabel(BuildContext context, HijriDate date) {
    for (final entry in _islamicDays) {
      if (entry.month == date.month && entry.day == date.day) {
        return context.worship(entry.labelKey);
      }
    }
    return null;
  }

  List<_UpcomingDay> _upcomingDays() {
    final base = HijriCalendar.fromGregorian(_today);
    final days = <_UpcomingDay>[];
    for (final entry in _islamicDays) {
      var hijri = HijriDate(base.year, entry.month, entry.day);
      var date = hijri.toGregorian();
      if (date.isBefore(_today)) {
        hijri = HijriDate(base.year + 1, entry.month, entry.day);
        date = hijri.toGregorian();
      }
      days.add(_UpcomingDay(date: date, hijri: hijri, labelKey: entry.labelKey));
    }
    days.sort((a, b) => a.date.compareTo(b.date));
    return days;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final upcoming = _upcomingDays();

    return Scaffold(
      appBar: AppBar(title: Text(context.worship('worship.hijri.title'))),
      body: NoorPage(
        scrollable: true,
        maxWidth: 680,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _TodayCard(
              today: _today,
              hijriText: _hijriText(context, HijriCalendar.fromGregorian(_today)),
              onTap: _goToday,
            ),
            const SizedBox(height: 14),
            SoftCard(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _monthHeader(context),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: SegmentedButton<_CalendarMode>(
                            segments: <ButtonSegment<_CalendarMode>>[
                              ButtonSegment<_CalendarMode>(
                                value: _CalendarMode.hijri,
                                label: Text(context.worship('worship.hijri.hijri')),
                              ),
                              ButtonSegment<_CalendarMode>(
                                value: _CalendarMode.gregorian,
                                label: Text(context.worship('worship.hijri.gregorian')),
                              ),
                            ],
                            selected: <_CalendarMode>{_mode},
                            showSelectedIcon: false,
                            onSelectionChanged: (value) => setState(() => _mode = value.first),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: context.worship('worship.hijri.today'),
                        onPressed: _goToday,
                        icon: const Icon(Icons.today_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _weekdayRow(context),
                  const SizedBox(height: 6),
                  _MonthGrid(
                    days: _gridDays,
                    today: _today,
                    selected: _selectedDay,
                    primaryLabel: (date) => _mode == _CalendarMode.hijri
                        ? '${HijriCalendar.fromGregorian(date).day}'
                        : '${date.day}',
                    secondaryLabel: (date) => _mode == _CalendarMode.hijri
                        ? '${date.day}'
                        : '${HijriCalendar.fromGregorian(date).day}',
                    onSelect: (date) => setState(() => _selectedDay = date),
                  ),
                  const SizedBox(height: 10),
                  _selectedDayLine(context),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SoftCard(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SectionHeader(
                    title: context.worship('worship.hijri.importantDays'),
                    subtitle: context.worship('worship.hijri.approximate'),
                  ),
                  const SizedBox(height: 10),
                  for (var i = 0; i < upcoming.length; i++)
                    _UpcomingDayRow(
                      entry: upcoming[i],
                      isNext: i == 0,
                      relativeLabel: _relativeLabel(context, upcoming[i].date),
                      hijriText: _hijriText(context, upcoming[i].hijri),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Center(
              child: Text(
                context.worship('worship.hijri.approximate'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: noor.goldInk),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _monthHeader(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final previousIcon = Directionality.of(context) == TextDirection.rtl
        ? Icons.chevron_right_rounded
        : Icons.chevron_left_rounded;
    final nextIcon = Directionality.of(context) == TextDirection.rtl
        ? Icons.chevron_left_rounded
        : Icons.chevron_right_rounded;
    final hijri = _mode == _CalendarMode.hijri;
    return Row(
      children: <Widget>[
        IconButton(
          tooltip: context.worship('worship.hijri.previousMonth'),
          onPressed: () => _shiftMonth(-1),
          icon: Icon(previousIcon),
        ),
        Expanded(
          child: Column(
            children: <Widget>[
              Text(
                hijri
                    ? _hijriMonth.monthNameArabic
                    : monthName(context, _gregorianMonth.month),
                textAlign: TextAlign.center,
                style: hijri
                    ? TextStyle(
                        fontFamily: NoorFonts.arabicHeading,
                        fontSize: 24,
                        height: 1.3,
                        color: noor.goldInk,
                      )
                    : theme.textTheme.titleLarge,
              ),
              Text(
                hijri
                    ? '${_hijriMonth.monthNameEnglish} · '
                        '${context.worship('worship.hijri.yearAH', <String, String>{'year': '${_hijriMonth.year}'})}'
                    : '${_gregorianMonth.year}',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: context.worship('worship.hijri.nextMonth'),
          onPressed: () => _shiftMonth(1),
          icon: Icon(nextIcon),
        ),
      ],
    );
  }

  Widget _weekdayRow(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: <Widget>[
        for (final weekday in const <int>[7, 1, 2, 3, 4, 5, 6])
          Expanded(
            child: Text(
              context.worship('worship.hijri.weekday.$weekday'),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
      ],
    );
  }

  Widget _selectedDayLine(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final hijri = HijriCalendar.fromGregorian(_selectedDay);
    final important = _importantLabel(context, hijri);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(NoorRadii.small),
        color: noor.gold.withValues(alpha: 0.10),
        border: Border.all(color: noor.gold.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.event_rounded, size: 17, color: noor.goldInk),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '${formatWorshipDate(context, _selectedDay)} · ${_hijriText(context, hijri)}',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface),
                ),
                if (important != null)
                  Text(
                    important,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: noor.goldInk,
                      fontWeight: FontWeight.w700,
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
  const _TodayCard({
    required this.today,
    required this.hijriText,
    required this.onTap,
  });

  final DateTime today;
  final String hijriText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      onTap: onTap,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: noor.heroGradient,
      ),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Row(
        children: <Widget>[
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: noor.gold.withValues(alpha: 0.16),
            ),
            child: Center(
              child: NoorIcon(NoorGlyph.crescent, size: 24, color: noor.goldInk),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  context.worship('worship.hijri.today'),
                  style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 0.6),
                ),
                Text(
                  hijriText,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontFamily: NoorFonts.heading,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${context.worship('worship.hijri.weekday.${today.weekday}')} · '
                  '${formatWorshipDate(context, today)}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          NoorIcon(NoorGlyph.star8, size: 18, color: noor.gold.withValues(alpha: 0.8)),
        ],
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.days,
    required this.today,
    required this.selected,
    required this.primaryLabel,
    required this.secondaryLabel,
    required this.onSelect,
  });

  final List<DateTime> days;
  final DateTime today;
  final DateTime selected;
  final String Function(DateTime date) primaryLabel;
  final String Function(DateTime date) secondaryLabel;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final leading = days.isEmpty ? 0 : days.first.weekday % 7;
    return GridView.count(
      crossAxisCount: 7,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 4,
      crossAxisSpacing: 4,
      childAspectRatio: 0.82,
      children: <Widget>[
        for (var i = 0; i < leading; i++) const SizedBox.shrink(),
        for (final date in days)
          _DayCell(
            primary: primaryLabel(date),
            secondary: secondaryLabel(date),
            isToday: date.year == today.year && date.month == today.month && date.day == today.day,
            isSelected:
                date.year == selected.year && date.month == selected.month && date.day == selected.day,
            onTap: () => onSelect(date),
          ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.primary,
    required this.secondary,
    required this.isToday,
    required this.isSelected,
    required this.onTap,
  });

  final String primary;
  final String secondary;
  final bool isToday;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(NoorRadii.small),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(NoorRadii.small),
            color: isToday
                ? noor.gold.withValues(alpha: 0.18)
                : isSelected
                    ? theme.colorScheme.primaryContainer.withValues(alpha: noor.isDark ? 0.4 : 0.6)
                    : null,
            border: Border.all(
              color: isToday
                  ? noor.gold.withValues(alpha: 0.7)
                  : isSelected
                      ? theme.colorScheme.primary.withValues(alpha: 0.4)
                      : Colors.transparent,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(
                primary,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
                  color: isToday ? noor.goldInk : null,
                  fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                ),
              ),
              Text(
                secondary,
                style: theme.textTheme.labelSmall?.copyWith(fontSize: 9, height: 1.2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UpcomingDayRow extends StatelessWidget {
  const _UpcomingDayRow({
    required this.entry,
    required this.isNext,
    required this.relativeLabel,
    required this.hijriText,
  });

  final _UpcomingDay entry;
  final bool isNext;
  final String relativeLabel;
  final String hijriText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final accent = isNext ? noor.goldInk : theme.colorScheme.onSurfaceVariant;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(NoorRadii.medium),
        color: isNext ? noor.gold.withValues(alpha: 0.12) : null,
        border: Border.all(
          color: isNext ? noor.gold.withValues(alpha: 0.5) : Colors.transparent,
        ),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isNext
                  ? noor.gold.withValues(alpha: 0.2)
                  : theme.colorScheme.primaryContainer.withValues(alpha: noor.isDark ? 0.4 : 0.7),
            ),
            child: Center(
              child: NoorIcon(
                NoorGlyph.star8,
                size: 16,
                color: isNext ? noor.goldInk : (noor.isDark ? noor.accent : NoorColors.emeraldDeep),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        context.worship(entry.labelKey),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: isNext ? FontWeight.w800 : FontWeight.w600,
                          color: isNext ? noor.goldInk : null,
                        ),
                      ),
                    ),
                    if (isNext) ...<Widget>[
                      const SizedBox(width: 6),
                      Icon(Icons.auto_awesome_rounded, size: 13, color: noor.goldInk),
                    ],
                  ],
                ),
                Text(
                  '${formatWorshipDate(context, entry.date)} · $hijriText',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            relativeLabel,
            style: theme.textTheme.labelSmall?.copyWith(
              color: accent,
              fontWeight: isNext ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
