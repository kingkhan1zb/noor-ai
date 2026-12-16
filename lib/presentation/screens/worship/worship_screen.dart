import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/phase3_strings.dart';
import '../../../core/l10n/worship_strings.dart';
import '../../../core/notifications/reminder_service.dart';
import '../../../core/prayer/hijri_calendar.dart';
import '../../../core/prayer/prayer_times.dart';
import '../../../core/prayer/ramadan.dart';
import '../../../core/prayer/worship_controller.dart';
import '../../../core/prayer/worship_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../widgets/noor_ornaments.dart';
import 'asma_screen.dart';
import 'azkar_screen.dart';
import 'duas_screen.dart';
import 'fasting_screen.dart';
import 'habits_screen.dart';
import 'hajj_guide_screen.dart';
import 'hijri_calendar_screen.dart';
import 'islamic_events_screen.dart';
import 'journal_screen.dart';
import 'masjid_screen.dart';
import 'namaz_tracker_screen.dart';
import 'prayer_times_screen.dart';
import 'qaza_screen.dart';
import 'qibla_screen.dart';
import 'ramadan_reminders.dart';
import 'ramadan_screen.dart';
import 'sadaqah_screen.dart';
import 'tasbih_screen.dart';
import 'worship_widgets.dart';
import 'wudu_guide_screen.dart';
import 'zakat_screen.dart';

/// The Worship bottom-nav tab: a hub for prayer times, Qibla, Duas, Ramadan,
/// the Hijri calendar, the Tasbih counter and the Zakat calculator.
class WorshipScreen extends StatefulWidget {
  const WorshipScreen({super.key});

  @override
  State<WorshipScreen> createState() => _WorshipScreenState();
}

class _WorshipScreenState extends State<WorshipScreen> {
  WorshipController? _controller;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _initialize();
  }

  Future<void> _initialize() async {
    final reminders = _remindersOf(context);
    final store = await WorshipStore.open();
    final controller = WorshipController(store: store);
    if (reminders != null) {
      controller.attachReminders(reminders);
      await controller.syncAdhan();
    }
    if (!mounted) {
      controller.dispose();
      return;
    }
    controller.addListener(_syncRamadanReminders);
    unawaited(syncRamadanReminders(controller, urdu: context.strings.isUrdu));
    setState(() => _controller = controller);
  }

  /// Keeps the Suhoor/Iftar reminders in step with prayer settings changes.
  void _syncRamadanReminders() {
    if (!mounted) return;
    final controller = _controller;
    if (controller == null) return;
    unawaited(syncRamadanReminders(controller, urdu: context.strings.isUrdu));
  }

  ReminderService? _remindersOf(BuildContext context) {
    try {
      return context.read<ReminderService>();
    } on Object {
      return null;
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_syncRamadanReminders);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return ChangeNotifierProvider<WorshipController>.value(
      value: controller,
      child: const _WorshipHub(),
    );
  }
}

class _WorshipHub extends StatelessWidget {
  const _WorshipHub();

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WorshipController>();
    final noor = NoorTheme.of(context);
    final theme = Theme.of(context);
    final now = DateTime.now();
    final inRamadan = RamadanCalendar.containing(now) != null;
    final adhanCount = controller.settings.adhanEnabled.length;
    final hijriToday = HijriDate.fromGregorian(now);
    final hijriLabel = context.strings.isUrdu
        ? '${hijriToday.day} ${hijriToday.monthNameArabic}'
        : '${hijriToday.day} ${hijriToday.monthNameEnglish}';

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Row(
          children: <Widget>[
            WorshipGlyphBadge(glyph: NoorGlyph.dome, size: 32),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(context.worship('worship.title'), style: theme.textTheme.titleLarge),
                  Text(
                    context.worship('worship.subtitle'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            tooltip: context.worship('worship.adhan.offsets'),
            icon: const Icon(Icons.notifications_active_outlined),
            onPressed: () => showAdhanOffsetsSheet(context, controller),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: NoorPage(
        scrollable: true,
        maxWidth: 780,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            NextPrayerCard(controller: controller),
            const SizedBox(height: 16),
            RamadanCard(controller: controller, prominent: inRamadan),
            const SizedBox(height: 16),
            WorshipFeatureCard(
              glyph: NoorGlyph.rehal,
              title: context.worship('worship.hub.prayerCard'),
              subtitle: context.worship('worship.hub.prayerCardBody'),
              trailing: NoorBadge(
                label: adhanCount == 0
                    ? context.worship('worship.hub.adhanOff')
                    : context.worship('worship.hub.adhanOn'),
                glyph: NoorGlyph.lantern,
                tint: adhanCount == 0 ? null : noor.accent,
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PrayerTimesScreen(controller: controller),
                ),
              ),
            ),
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: WorshipFeatureCard(
                      icon: Icons.explore_rounded,
                      title: context.worship('worship.hub.qiblaCard'),
                      subtitle: context.worship('worship.hub.qiblaCardBody'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => QiblaScreen(controller: controller),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: WorshipFeatureCard(
                      glyph: NoorGlyph.book,
                      title: context.worship('worship.hub.duasCard'),
                      subtitle: context.worship('worship.hub.duasCardBody'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const DuasScreen()),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            WorshipFeatureCard(
              glyph: NoorGlyph.crescent,
              title: context.worship('worship.hub.hijriCard'),
              subtitle: context.worship('worship.hub.hijriCardBody'),
              trailing: NoorBadge(label: hijriLabel, glyph: NoorGlyph.star8),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const HijriCalendarScreen()),
              ),
            ),
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: WorshipFeatureCard(
                      glyph: NoorGlyph.beads,
                      title: context.worship('worship.hub.tasbihCard'),
                      subtitle: context.worship('worship.hub.tasbihCardBody'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const TasbihScreen()),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: WorshipFeatureCard(
                      glyph: NoorGlyph.medallion,
                      title: context.worship('worship.hub.zakatCard'),
                      subtitle: context.worship('worship.hub.zakatCardBody'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const ZakatScreen()),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: WorshipFeatureCard(
                      glyph: NoorGlyph.crescent,
                      title: context.worship('worship.hub.fastingCard'),
                      subtitle: context.worship('worship.hub.fastingCardBody'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const FastingScreen()),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: WorshipFeatureCard(
                      glyph: NoorGlyph.dome,
                      title: context.worship('worship.hub.hajjCard'),
                      subtitle: context.worship('worship.hub.hajjCardBody'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const HajjGuideScreen()),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: WorshipFeatureCard(
                      glyph: NoorGlyph.medallion,
                      title: context.worship('worship.namaz.hubCard'),
                      subtitle: context.worship('worship.namaz.hubCardBody'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const NamazTrackerScreen()),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: WorshipFeatureCard(
                      glyph: NoorGlyph.lantern,
                      title: context.worship('worship.azkar.hubCard'),
                      subtitle: context.worship('worship.azkar.hubCardBody'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const AzkarScreen()),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: WorshipFeatureCard(
                      glyph: NoorGlyph.medallion,
                      title: context.p3('qaza.hubCard'),
                      subtitle: context.p3('qaza.hubCardBody'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const QazaScreen()),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: WorshipFeatureCard(
                      glyph: NoorGlyph.star8,
                      title: context.p3('sadaqah.hubCard'),
                      subtitle: context.p3('sadaqah.hubCardBody'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const SadaqahScreen()),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: WorshipFeatureCard(
                      glyph: NoorGlyph.beads,
                      title: context.p3('habits.hubCard'),
                      subtitle: context.p3('habits.hubCardBody'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const HabitsScreen()),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: WorshipFeatureCard(
                      glyph: NoorGlyph.bookmark,
                      title: context.p3('journal.hubCard'),
                      subtitle: context.p3('journal.hubCardBody'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const JournalScreen()),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            WorshipFeatureCard(
              glyph: NoorGlyph.star8,
              title: context.p3('events.hubCard'),
              subtitle: context.p3('events.hubCardBody'),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const IslamicEventsScreen()),
              ),
            ),
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: WorshipFeatureCard(
                      glyph: NoorGlyph.dome,
                      title: context.p3('guide.hubCard'),
                      subtitle: context.p3('guide.hubCardBody'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const WuduGuideScreen()),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: WorshipFeatureCard(
                      glyph: NoorGlyph.star8,
                      title: context.p3('asma.hubCard'),
                      subtitle: context.p3('asma.hubCardBody'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const AsmaScreen()),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            WorshipFeatureCard(
              glyph: NoorGlyph.dome,
              title: context.p3('masjid.hubCard'),
              subtitle: context.p3('masjid.hubCardBody'),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const MasjidScreen()),
              ),
            ),
            const SizedBox(height: 20),
            const Center(child: GoldRule(width: 160)),
            const SizedBox(height: 12),
            Text(
              context.worship('worship.prayerTimes.disclaimer'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens the per-prayer Adhan offset editor.
///
/// Offsets live in their own SharedPreferences keys (see
/// `reminder_service.dart`) and are applied by the notification scheduler, so
/// the shared prayer settings model stays untouched. The Adhan settings sheet
/// itself lives in `prayer_times_screen.dart`; this hub-level sheet keeps the
/// offsets reachable without changing that file.
Future<void> showAdhanOffsetsSheet(BuildContext context, WorshipController controller) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _AdhanOffsetsSheet(controller: controller),
  );
}

class _AdhanOffsetsSheet extends StatefulWidget {
  const _AdhanOffsetsSheet({required this.controller});

  final WorshipController controller;

  @override
  State<_AdhanOffsetsSheet> createState() => _AdhanOffsetsSheetState();
}

class _AdhanOffsetsSheetState extends State<_AdhanOffsetsSheet> {
  Map<String, int> _offsets = <String, int>{};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final loaded = await loadAdhanOffsets();
    if (!mounted) return;
    setState(() {
      _offsets = loaded;
      _loading = false;
    });
  }

  Future<void> _change(Prayer prayer, int delta) async {
    final next = clampAdhanOffset((_offsets[prayer.name] ?? 0) + delta);
    setState(() => _offsets = <String, int>{..._offsets, prayer.name: next});
    await saveAdhanOffset(prayer.name, next);
    await widget.controller.syncAdhan();
  }

  Future<void> _reset(Prayer prayer) async {
    setState(() => _offsets = <String, int>{..._offsets, prayer.name: 0});
    await saveAdhanOffset(prayer.name, 0);
    await widget.controller.syncAdhan();
  }

  String _offsetLabel(BuildContext context, int minutes) {
    if (minutes == 0) return context.worship('worship.adhan.onTime');
    return context.worship(
      minutes < 0 ? 'worship.adhan.earlier' : 'worship.adhan.later',
      <String, String>{'minutes': '${minutes.abs()}'},
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 8, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(context.worship('worship.adhan.offsets'), style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(context.worship('worship.adhan.offsetsBody'), style: theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            if (_loading)
              const Center(child: CircularProgressIndicator())
            else
              for (final prayer in Prayer.values.where((prayer) => prayer.isPrayer))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: <Widget>[
                      Icon(prayerIcon(prayer), size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(prayerLabel(context, prayer), style: theme.textTheme.titleSmall),
                      ),
                      IconButton(
                        tooltip: context.worship('worship.adhan.earlier', <String, String>{'minutes': '5'}),
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.remove_circle_outline_rounded),
                        onPressed: (_offsets[prayer.name] ?? 0) > adhanOffsetMinMinutes
                            ? () => _change(prayer, -adhanOffsetStepMinutes)
                            : null,
                      ),
                      SizedBox(
                        width: 104,
                        child: Text(
                          _offsetLabel(context, _offsets[prayer.name] ?? 0),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelMedium,
                        ),
                      ),
                      IconButton(
                        tooltip: context.worship('worship.adhan.later', <String, String>{'minutes': '5'}),
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.add_circle_outline_rounded),
                        onPressed: (_offsets[prayer.name] ?? 0) < adhanOffsetMaxMinutes
                            ? () => _change(prayer, adhanOffsetStepMinutes)
                            : null,
                      ),
                      IconButton(
                        tooltip: context.worship('worship.adhan.reset'),
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.restart_alt_rounded),
                        onPressed: (_offsets[prayer.name] ?? 0) == 0 ? null : () => _reset(prayer),
                      ),
                    ],
                  ),
                ),
            const SizedBox(height: 8),
            Text(context.worship('worship.adhan.soundNote'), style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
