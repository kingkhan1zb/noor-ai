import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/l10n/worship_strings.dart';
import '../../../core/prayer/ramadan.dart';
import '../../../core/prayer/worship_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../state/study_controller.dart';
import '../../widgets/noor_ornaments.dart';
import 'ramadan_countdown.dart';
import 'ramadan_reminders.dart';
import 'worship_widgets.dart';

/// Verses still to read for a Khatm. Uses the study data when it is mounted and
/// falls back to the whole Qur'an.
int remainingQuranVerses(BuildContext context) {
  try {
    return Provider.of<StudyController>(context, listen: false).khatmRemainingVerses;
  } on Object {
    return StudyController.quranVerseCount;
  }
}

/// Compact Ramadan summary shown in the Worship hub.
class RamadanCard extends StatelessWidget {
  const RamadanCard({super.key, required this.controller, this.prominent = false});

  final WorshipController controller;
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final now = DateTime.now();
    final current = RamadanCalendar.containing(now);
    final next = RamadanCalendar.next(now);
    final day = RamadanCalendar.dayOfRamadan(now);
    final daysUntil =
        next?.start.difference(DateTime(now.year, now.month, now.day)).inDays;
    final entry = current ?? next;
    final log = entry == null ? const TaraweehLog() : controller.taraweehFor(entry.hijriYear);
    final daysLeft = day == null ? null : 31 - day;
    final versesPerDay = daysLeft == null
        ? null
        : khatmVersesPerDay(remainingVerses: remainingQuranVerses(context), daysLeft: daysLeft);

    final headline = current != null
        ? context.worship('worship.ramadan.today', <String, String>{'day': '$day'})
        : ramadanCountdownLabel(context, daysUntil);

    return SoftCard(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => RamadanScreen(controller: controller)),
      ),
      gradient: prominent
          ? LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: noor.heroGradient,
            )
          : null,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const WorshipGlyphBadge(glyph: NoorGlyph.crescent),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      context.worship('worship.ramadan.title'),
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      headline,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: prominent ? noor.goldInk : null,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: theme.colorScheme.onSurfaceVariant),
            ],
          ),
          if (versesPerDay != null) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              context.worship('worship.ramadan.khatmBody', <String, String>{
                'verses': '$versesPerDay',
                'days': '$daysLeft',
              }),
              style: theme.textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              NoorBadge(
                label: nightsLabel(context, log.nights),
                glyph: NoorGlyph.star8,
              ),
              NoorBadge(
                label: rakahsLabel(context, log.totalRakahs),
                glyph: NoorGlyph.medallion,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Ramadan details: the countdown, the Khatm plan and the Taraweeh tracker.
class RamadanScreen extends StatelessWidget {
  const RamadanScreen({super.key, required this.controller});

  final WorshipController controller;

  Future<void> _editNight(
    BuildContext context,
    int hijriYear,
    int night,
    int current,
  ) async {
    var value = current.clamp(0, 40);
    final result = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) {
          final theme = Theme.of(context);
          return AlertDialog(
            title: Text(context.worship('worship.ramadan.night', <String, String>{'night': '$night'})),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  '$value ${context.worship('worship.ramadan.rakahUnit')}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
                Slider(
                  value: value.toDouble(),
                  max: 40,
                  divisions: 20,
                  label: '$value',
                  onChanged: (v) => setState(() => value = v.round()),
                ),
                Wrap(
                  spacing: 8,
                  alignment: WrapAlignment.center,
                  children: <Widget>[
                    for (final preset in <int>[8, 20])
                      ChoiceChip(
                        label: Text('$preset'),
                        selected: value == preset,
                        onSelected: (_) => setState(() => value = preset),
                      ),
                  ],
                ),
              ],
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(context.worship('worship.settings.cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(value),
                child: Text(context.worship('worship.settings.save')),
              ),
            ],
          );
        },
      ),
    );
    if (result != null) {
      await controller.setTaraweeh(hijriYear: hijriYear, night: night, rakahs: result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(context.worship('worship.ramadan.title'))),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final now = DateTime.now();
          final current = RamadanCalendar.containing(now);
          final next = RamadanCalendar.next(now);
          final day = RamadanCalendar.dayOfRamadan(now);
          final entry = current ?? next ?? RamadanCalendar.starts.last;
          final daysUntil = next?.start.difference(DateTime(now.year, now.month, now.day)).inDays;
          final remaining = remainingQuranVerses(context);
          final log = controller.taraweehFor(entry.hijriYear);
          final progress =
              ((StudyController.quranVerseCount - remaining) / StudyController.quranVerseCount)
                  .clamp(0.0, 1.0)
                  .toDouble();

          return NoorPage(
            scrollable: true,
            maxWidth: 680,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SoftCard(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: noor.heroGradient,
                  ),
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
                  child: Column(
                    children: <Widget>[
                      Icon(Icons.nightlight_round, size: 34, color: noor.goldInk),
                      const SizedBox(height: 8),
                      Text(
                        current != null
                            ? context.worship('worship.ramadan.today', <String, String>{'day': '$day'})
                            : ramadanCountdownLabel(context, daysUntil),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontFamily: NoorFonts.heading,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        context.worship('worship.ramadan.approximate'),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.worship('worship.ramadan.outside', <String, String>{
                          'start': formatWorshipDate(context, entry.start),
                          'end': formatWorshipDate(context, entry.approximateEnd),
                        }),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                RamadanFastCountdown(controller: controller),
                const SizedBox(height: 16),
                RamadanRemindersCard(controller: controller),
                const SizedBox(height: 16),
                SoftCard(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          NoorIcon(NoorGlyph.book, size: 20, color: noor.goldInk),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              context.worship('worship.ramadan.khatm'),
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                          NoorProgressRing(
                            value: progress,
                            size: 52,
                            strokeWidth: 5,
                            child: Text(
                              '${(progress * 100).round()}%',
                              style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (current == null)
                        Text(context.worship('worship.ramadan.khatmWaiting'), style: theme.textTheme.bodyMedium)
                      else if (remaining <= 0)
                        Text(context.worship('worship.ramadan.khatmDone'), style: theme.textTheme.bodyMedium)
                      else ...<Widget>[
                        Text(
                          context.worship('worship.ramadan.khatmBody', <String, String>{
                            'verses': '${khatmVersesPerDay(remainingVerses: remaining, daysLeft: (31 - (day ?? 1)))}',
                            'days': '${31 - (day ?? 1)}',
                          }),
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 6),
                        NoorBadge(
                          label: context.worship('worship.ramadan.versesLeft', <String, String>{
                            'count': '$remaining',
                          }),
                          glyph: NoorGlyph.book,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SoftCard(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          NoorIcon(NoorGlyph.medallion, size: 20, color: noor.goldInk),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              context.worship('worship.ramadan.taraweeh'),
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.worship('worship.ramadan.taraweehBody'),
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: <Widget>[
                          NoorBadge(
                            label: nightsLabel(context, log.nights),
                            glyph: NoorGlyph.star8,
                            tint: noor.accent,
                          ),
                          NoorBadge(
                            label: rakahsLabel(context, log.totalRakahs),
                            glyph: NoorGlyph.medallion,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: <Widget>[
                          for (var night = 1; night <= 30; night++)
                            ChoiceChip(
                              label: Text(
                                log.rakahsOn(night) > 0
                                    ? '$night · ${log.rakahsOn(night)}'
                                    : '$night',
                              ),
                              selected: log.rakahsOn(night) > 0,
                              visualDensity: VisualDensity.compact,
                              onSelected: (_) => _editNight(
                                context,
                                entry.hijriYear,
                                night,
                                log.rakahsOn(night),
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
        },
      ),
    );
  }
}
