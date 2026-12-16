import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/date_utils.dart';
import '../../../core/l10n/hifz_strings.dart';
import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/practice_strings.dart';
import '../../../core/notifications/reminder_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../core/theme/noor_motion.dart';
import '../../../data/models/quran_models.dart';
import '../../../data/models/user_models.dart';
import '../../../domain/services/mutashabihat.dart';
import '../../../domain/services/revision_scheduler.dart';
import '../../../state/settings_controller.dart';
import '../../../state/study_controller.dart';
import '../../widgets/noor_ornaments.dart';
import 'hifz_test_screen.dart';
import 'recite_screen.dart';
import 'revision_intervals.dart';
import 'vocabulary_screen.dart';

class HifzScreen extends StatefulWidget {
  const HifzScreen({super.key});

  @override
  State<HifzScreen> createState() => _HifzScreenState();
}

class _HifzScreenState extends State<HifzScreen> {
  /// SharedPreferences prefix for the per-plan bell toggles.
  static const String _planReminderPrefix = 'noor_plan_reminder_';

  final Set<String> _planReminders = <String>{};

  /// Look-alike verse index, cached per surah across rebuilds.
  final MutashabihatFinder _similarFinder = MutashabihatFinder();

  @override
  void initState() {
    super.initState();
    unawaited(_restorePlanReminders());
  }

  Future<void> _restorePlanReminders() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final enabled = <String>{
        for (final key in prefs.getKeys())
          if (key.startsWith(_planReminderPrefix) &&
              (prefs.getBool(key) ?? false))
            key.substring(_planReminderPrefix.length),
      };
      if (!mounted) return;
      setState(() {
        _planReminders
          ..clear()
          ..addAll(enabled);
      });
    } on Object {
      // Preferences are unavailable in tests/restricted hosts: keep no bells.
    }
  }

  /// Human-readable plan title used in the reminder body.
  String _planTitle(BuildContext context, HifzPlan plan) {
    final study = context.read<StudyController>();
    final surah = study.quran.surahs
        .where((s) => s.number == plan.surahNumber)
        .firstOrNull;
    final name =
        surah?.englishName ??
        context.strings.hifz('hifz.surahFallback', <String, Object>{
          'number': plan.surahNumber,
        });
    return '$name Â· ${plan.startVerse}â€“${plan.endVerse}';
  }

  int _planDueCount(BuildContext context, HifzPlan plan) => context
      .read<StudyController>()
      .dueVerses()
      .where((verse) => verse.planId == plan.id)
      .length;

  /// Toggles one plan's bell, persisting it and scheduling/cancelling its
  /// notification at the shared reminder time.
  Future<void> _togglePlanReminder(BuildContext context, HifzPlan plan) async {
    final enabled = _planReminders.contains(plan.id);
    final reminders = context.read<ReminderService>();
    final messenger = ScaffoldMessenger.of(context);
    final strings = context.strings;
    if (enabled) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('$_planReminderPrefix${plan.id}', false);
      } on Object {
        // The in-memory toggle still applies for this session.
      }
      await reminders.cancelPlanReminder(plan.id);
      if (mounted) setState(() => _planReminders.remove(plan.id));
      return;
    }

    final title = _planTitle(context, plan);
    final dueCount = _planDueCount(context, plan);
    final granted = await reminders.requestPermissions();
    if (!granted) {
      messenger.showSnackBar(
        SnackBar(content: Text(strings.t('profile.notificationsDenied'))),
      );
      return;
    }
    var minutes = 20 * 60;
    try {
      final prefs = await SharedPreferences.getInstance();
      minutes = prefs.getInt('noor_revision_reminder_minutes') ?? minutes;
      await prefs.setBool('$_planReminderPrefix${plan.id}', true);
    } on Object {
      // Scheduling still works for this session.
    }
    await reminders.schedulePlanReminder(
      planId: plan.id,
      planTitle: title,
      dueCount: dueCount,
      time: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    );
    if (mounted) setState(() => _planReminders.add(plan.id));
  }

  Future<void> _deletePlan(BuildContext context, HifzPlan plan) async {
    final study = context.read<StudyController>();
    final reminders = context.read<ReminderService>();
    await reminders.cancelPlanReminder(plan.id);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_planReminderPrefix${plan.id}');
    } on Object {
      // Nothing to clean up when preferences are unavailable.
    }
    await study.deleteHifzPlan(plan.id);
    if (mounted) setState(() => _planReminders.remove(plan.id));
  }

  /// The Qur'an verses covered by [plan].
  List<Verse> _planVerses(StudyController study, HifzPlan plan) => study.quran
      .versesForSurah(plan.surahNumber)
      .where(
        (verse) =>
            verse.numberInSurah >= plan.startVerse &&
            verse.numberInSurah <= plan.endVerse,
      )
      .toList(growable: false);

  /// Look-alike pairs found across [verses], strongest first and de-duplicated
  /// so A↔B appears once.
  List<MutashabihMatch> _similarForVerses(
    StudyController study,
    List<Verse> verses,
  ) {
    final byPair = <String, MutashabihMatch>{};
    for (final verse in verses) {
      final surahVerses = study.quran.versesForSurah(verse.surahNumber);
      if (surahVerses.isEmpty) continue;
      for (final match in _similarFinder.matchesForVerse(verse, surahVerses)) {
        byPair.putIfAbsent(match.pairKey, () => match);
      }
    }
    final matches = byPair.values.toList()
      ..sort((a, b) => b.score.compareTo(a.score));
    return matches;
  }

  /// Opens the similar-verse tool for the due queue (or every memorised verse
  /// when nothing is due).
  void _openSimilarTool(BuildContext context) {
    final study = context.read<StudyController>();
    final queue = study.dueVerses();
    final items = queue.isNotEmpty ? queue : study.memorizedVerses;
    final verses = <Verse>[];
    for (final item in items) {
      final verse = study.quran.verseByGlobalNumber(item.globalNumber);
      if (verse != null) verses.add(verse);
    }
    unawaited(_showSimilarSheet(context, _similarForVerses(study, verses)));
  }

  Future<void> _showSimilarSheet(
    BuildContext context,
    List<MutashabihMatch> matches,
  ) {
    final strings = context.strings;
    final theme = Theme.of(context);
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.78,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(24, 0, 24, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      strings.practice('practice.similar.title'),
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      strings.practice('practice.similar.subtitle'),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (matches.isEmpty)
                Flexible(
                  child: SingleChildScrollView(
                    child: NoorEmptyState(
                      title: strings.practice('practice.similar.title'),
                      message: strings.practice('practice.similar.empty'),
                      glyph: NoorGlyph.medallion,
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsetsDirectional.fromSTEB(24, 4, 24, 24),
                    itemCount: matches.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final match = matches[index];
                      return SoftCard(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: <Widget>[
                                NoorBadge(
                                  label: match.reference,
                                  glyph: NoorGlyph.star8,
                                ),
                                Icon(
                                  Icons.compare_arrows_rounded,
                                  size: 16,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                                NoorBadge(
                                  label: match.otherReference,
                                  glyph: NoorGlyph.star8,
                                ),
                                Text(
                                  strings.practice(
                                    'practice.similar.score',
                                    <String, Object>{
                                      'percent': (match.score * 100).round(),
                                    },
                                  ),
                                  style: theme.textTheme.labelSmall,
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Directionality(
                              textDirection: TextDirection.rtl,
                              child: Text(
                                match.preview,
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  fontFamily: NoorFonts.quran,
                                  fontFamilyFallback: const <String>[
                                    NoorFonts.quranFallback,
                                  ],
                                  fontSize: 18,
                                  height: 1.9,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showPlanForm(BuildContext context) async {
    final study = context.read<StudyController>();
    final surahs = study.quran.surahs;
    var surahNumber = 112;
    var start = 1;
    var end = 4;
    var target = DateTime.now().add(const Duration(days: 14));

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            8,
            24,
            32 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    NoorIcon(
                      NoorGlyph.hifz,
                      size: 20,
                      color: NoorTheme.of(context).goldInk,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      context.strings.hifz('hifz.planForm.title'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  context.strings.hifz('hifz.planForm.subtitle'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 20),
                DropdownButtonFormField<int>(
                  initialValue: surahNumber,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: context.strings.hifz('hifz.planForm.surah'),
                  ),
                  items: surahs
                      .map(
                        (s) => DropdownMenuItem<int>(
                          value: s.number,
                          child: Text('${s.number}. ${s.englishName}'),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() {
                      surahNumber = value;
                      start = 1;
                      end =
                          surahs
                                  .firstWhere((s) => s.number == value)
                                  .numberOfAyahs <
                              4
                          ? surahs
                                .firstWhere((s) => s.number == value)
                                .numberOfAyahs
                          : 4;
                    });
                  },
                ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final stacked =
                        constraints.maxWidth < 320 &&
                        MediaQuery.textScalerOf(context).scale(1) > 1.3;
                    final fromField = DropdownButtonFormField<int>(
                      initialValue: start,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: context.strings.hifz(
                          'hifz.planForm.fromVerse',
                        ),
                      ),
                      items: _verseItems(
                        surahs
                            .firstWhere((s) => s.number == surahNumber)
                            .numberOfAyahs,
                      ),
                      onChanged: (value) => setState(() => start = value ?? 1),
                    );
                    final toField = DropdownButtonFormField<int>(
                      initialValue: end,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: context.strings.hifz(
                          'hifz.planForm.toVerse',
                        ),
                      ),
                      items: _verseItems(
                        surahs
                            .firstWhere((s) => s.number == surahNumber)
                            .numberOfAyahs,
                      ),
                      onChanged: (value) => setState(() => end = value ?? 1),
                    );
                    if (stacked) {
                      return Column(
                        children: <Widget>[
                          fromField,
                          const SizedBox(height: 16),
                          toField,
                        ],
                      );
                    }
                    return Row(
                      children: <Widget>[
                        Expanded(child: fromField),
                        const SizedBox(width: 16),
                        Expanded(child: toField),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.strings.hifz('hifz.planForm.targetDate')),
                  subtitle: Text(formatDate(target)),
                  trailing: const Icon(Icons.calendar_month_rounded),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: target,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) setState(() => target = picked);
                  },
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  icon: const Icon(Icons.add_rounded),
                  label: Text(context.strings.hifz('hifz.planForm.create')),
                  onPressed: () async {
                    if (end < start) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            context.strings.hifz(
                              'hifz.planForm.endBeforeStart',
                            ),
                          ),
                        ),
                      );
                      return;
                    }
                    await study.createHifzPlan(
                      surahNumber: surahNumber,
                      startVerse: start,
                      endVerse: end,
                      targetDate: target,
                    );
                    if (context.mounted) Navigator.of(context).pop();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<DropdownMenuItem<int>> _verseItems(int count) =>
      <int>[for (var v = 1; v <= count; v++) v]
          .map((v) => DropdownMenuItem<int>(value: v, child: Text('$v')))
          .toList();

  /// One tappable card leading into a practice tool.
  Widget _toolCard(
    BuildContext context, {
    required NoorGlyph glyph,
    required String title,
    required String body,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      onTap: onTap,
      child: Row(
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: noor.gold.withValues(alpha: 0.12),
            ),
            child: Center(
              child: NoorIcon(glyph, size: 18, color: noor.goldInk),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(body, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }

  void _showScheduleSettings(BuildContext context) {
    final settings = context.read<SettingsController>();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => _ScheduleEditorSheet(
        intervals: settings.revisionIntervals,
        onSave: settings.setRevisionIntervals,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final study = context.watch<StudyController>();
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final due = study.dueVerses();
    final streakDays = study.revisionLogs
        .map((log) => dayKey(log.reviewedAt))
        .toSet();
    final reviewCounts = <String, int>{};
    for (final log in study.revisionLogs) {
      final key = dayKey(log.reviewedAt);
      reviewCounts[key] = (reviewCounts[key] ?? 0) + 1;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(context.strings.hifz('hifz.title')),
        actions: <Widget>[
          IconButton(
            tooltip: context.strings.hifz('hifz.practiseDue'),
            icon: const Icon(Icons.quiz_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => HifzTestScreen(
                  verses: due,
                  title: context.strings.hifz('hifz.practiceTitle'),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: context.strings.hifz('hifz.configureSchedule'),
            icon: const Icon(Icons.schedule_rounded),
            onPressed: () => _showScheduleSettings(context),
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showPlanForm(context),
        icon: const Icon(Icons.add_rounded),
        label: Text(context.strings.hifz('hifz.newPlan')),
      ),
      body: NoorPage(
        scrollable: true,
        maxWidth: 820,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            NoorFadeRise(
              child: SoftCard(
                padding: const EdgeInsets.fromLTRB(16, 12, 18, 12),
                child: Row(
                  children: <Widget>[
                    StreakLantern(streak: study.streak, size: 92),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            context.strings.hifz(
                              'hifz.streak',
                              <String, Object>{'count': study.streak},
                            ),
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontFamily: NoorFonts.heading,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            context.strings.hifz('hifz.streakBody'),
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 8),
                          NoorBadge(
                            label: context.strings.hifz('hifz.keepLantern'),
                            glyph: NoorGlyph.lantern,
                            tint: noor.goldInk,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
            SectionHeader(
              title: context.strings.hifz('hifz.queue.title'),
              subtitle: due.length == 1
                  ? context.strings.hifz(
                      'hifz.queue.waitingOne',
                      <String, Object>{'count': due.length},
                    )
                  : context.strings.hifz(
                      'hifz.queue.waitingMany',
                      <String, Object>{'count': due.length},
                    ),
              trailing: due.isEmpty
                  ? null
                  : NoorBadge(
                      label: context.strings.hifz(
                        'hifz.queue.dueBadge',
                        <String, Object>{'count': due.length},
                      ),
                      glyph: NoorGlyph.medallion,
                      tint: noor.goldInk,
                    ),
            ),
            const SizedBox(height: 12),
            if (due.isEmpty)
              SoftCard(
                child: Row(
                  children: <Widget>[
                    NoorIcon(NoorGlyph.lantern, size: 28, color: noor.goldInk),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        context.strings.hifz('hifz.queue.empty'),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              )
            else
              ...due.map(
                (verse) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _RevisionTile(verse: verse),
                ),
              ),
            if (due.isNotEmpty) ...<Widget>[
              const SizedBox(height: 2),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => HifzTestScreen(
                      verses: due,
                      title: context.strings.hifz('hifz.todayRevision'),
                    ),
                  ),
                ),
                icon: const Icon(Icons.quiz_outlined),
                label: Text(
                  due.length == 1
                      ? context.strings.hifz(
                          'hifz.queue.testMeOne',
                          <String, Object>{'count': due.length},
                        )
                      : context.strings.hifz(
                          'hifz.queue.testMeMany',
                          <String, Object>{'count': due.length},
                        ),
                ),
              ),
            ],
            const SizedBox(height: 22),
            SectionHeader(
              title: context.strings.hifz('hifz.tools.title'),
              subtitle: context.strings.hifz('hifz.tools.subtitle'),
            ),
            const SizedBox(height: 12),
            _toolCard(
              context,
              glyph: NoorGlyph.microphone,
              title: context.strings.hifz('hifz.tools.recite'),
              body: context.strings.hifz('hifz.tools.reciteBody'),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const ReciteScreen()),
              ),
            ),
            const SizedBox(height: 10),
            _toolCard(
              context,
              glyph: NoorGlyph.beads,
              title: context.strings.hifz('hifz.tools.vocab'),
              body: context.strings.hifz('hifz.tools.vocabBody'),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const VocabularyScreen(),
                ),
              ),
            ),
            const SizedBox(height: 10),
            _toolCard(
              context,
              glyph: NoorGlyph.medallion,
              title: context.strings.hifz('hifz.tools.similar'),
              body: context.strings.hifz('hifz.tools.similarBody'),
              onTap: () => _openSimilarTool(context),
            ),
            const SizedBox(height: 22),
            SectionHeader(
              title: context.strings.hifz('hifz.heatmap.title'),
              subtitle: context.strings.hifz('hifz.heatmap.subtitle'),
              arabic: 'ÙˆØ±Ø¯',
            ),
            const SizedBox(height: 12),
            SoftCard(
              padding: const EdgeInsets.all(16),
              child: _Heatmap(days: streakDays, counts: reviewCounts),
            ),
            const SizedBox(height: 22),
            SectionHeader(
              title: context.strings.hifz('hifz.plans.title'),
              trailing: NoorBadge(
                label: '${study.plans.length}',
                glyph: NoorGlyph.star8,
              ),
            ),
            const SizedBox(height: 12),
            if (study.plans.isEmpty)
              SoftCard(
                child: Row(
                  children: <Widget>[
                    NoorIcon(NoorGlyph.hifz, size: 28, color: noor.goldInk),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        context.strings.hifz('hifz.plans.empty'),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              )
            else
              ...study.plans.map(
                (plan) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _PlanCard(
                    plan: plan,
                    reminderEnabled: _planReminders.contains(plan.id),
                    onToggleReminder: () =>
                        unawaited(_togglePlanReminder(context, plan)),
                    onDelete: () => unawaited(_deletePlan(context, plan)),
                    similarBadge: _SimilarBadge(
                      key: ValueKey<String>(
                        'similar-${plan.id}-${plan.startVerse}-${plan.endVerse}',
                      ),
                      load: () =>
                          _similarForVerses(study, _planVerses(study, plan)),
                      onTap: (matches) =>
                          unawaited(_showSimilarSheet(context, matches)),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 22),
            SectionHeader(
              title: context.strings.hifz('hifz.states.title'),
              subtitle: context.strings.hifz('hifz.states.subtitle'),
            ),
            const SizedBox(height: 12),
            if (study.memorizedVerses.isEmpty)
              SoftCard(
                child: Row(
                  children: <Widget>[
                    NoorIcon(NoorGlyph.book, size: 28, color: noor.goldInk),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        context.strings.hifz('hifz.states.empty'),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              )
            else
              ...study.memorizedVerses.map((verse) {
                final quranVerse = study.quran.verseByGlobalNumber(
                  verse.globalNumber,
                );
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _VerseStateCard(verse: verse, quranVerse: quranVerse),
                );
              }),
          ],
        ),
      ),
    );
  }
}

String _stateLabel(BuildContext context, VerseMemoryState state) =>
    context.strings.hifz(
      state == VerseMemoryState.memorized
          ? 'hifz.state.memorized'
          : 'hifz.state.needsReview',
    );

/// Editable list of the spaced-revision intervals (days, ascending).
class _ScheduleEditorSheet extends StatefulWidget {
  const _ScheduleEditorSheet({required this.intervals, required this.onSave});

  final List<int> intervals;
  final ValueChanged<List<int>> onSave;

  @override
  State<_ScheduleEditorSheet> createState() => _ScheduleEditorSheetState();
}

class _ScheduleEditorSheetState extends State<_ScheduleEditorSheet> {
  late List<int> _intervals = widget.intervals.isEmpty
      ? List<int>.from(RevisionScheduler.defaultIntervals)
      : List<int>.from(widget.intervals);
  final TextEditingController _addController = TextEditingController();
  String? _errorKey;

  @override
  void dispose() {
    _addController.dispose();
    super.dispose();
  }

  void _update(List<int> next) {
    setState(() {
      _intervals = next;
      _errorKey = null;
    });
  }

  void _add() {
    final days = int.tryParse(_addController.text.trim()) ?? 0;
    if (days <= 0) {
      setState(() => _errorKey = 'hifz.schedule.invalid');
      return;
    }
    if (RevisionIntervals.contains(_intervals, days)) {
      setState(() => _errorKey = 'hifz.schedule.duplicate');
      return;
    }
    _update(RevisionIntervals.add(_intervals, days));
    _addController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final theme = Theme.of(context);
    final ascending = RevisionIntervals.isAscending(_intervals);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        8,
        24,
        32 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              strings.hifz('hifz.schedule.title'),
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Text(
              strings.hifz('hifz.schedule.subtitle'),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Text(
              strings.hifz('hifz.schedule.current'),
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 4),
            if (_intervals.isEmpty)
              Text(
                strings.hifz('hifz.schedule.invalid'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              )
            else
              ...List<Widget>.generate(
                _intervals.length,
                (index) => _IntervalRow(
                  days: _intervals[index],
                  canMoveUp: index > 0,
                  canMoveDown: index < _intervals.length - 1,
                  onMoveUp: () =>
                      _update(RevisionIntervals.moveUp(_intervals, index)),
                  onMoveDown: () =>
                      _update(RevisionIntervals.moveDown(_intervals, index)),
                  onRemove: () =>
                      _update(RevisionIntervals.removeAt(_intervals, index)),
                ),
              ),
            if (!ascending && _intervals.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  strings.hifz('hifz.schedule.notAscending'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _addController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: strings.hifz('hifz.schedule.addHint'),
                      errorText: _errorKey == null
                          ? null
                          : strings.hifz(_errorKey!),
                    ),
                    onSubmitted: (_) => _add(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: strings.hifz('hifz.schedule.add'),
                  onPressed: _add,
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _update(
                      List<int>.from(RevisionScheduler.defaultIntervals),
                    ),
                    icon: const Icon(Icons.restart_alt_rounded),
                    label: Text(strings.hifz('hifz.schedule.reset')),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: !ascending
                        ? null
                        : () {
                            widget.onSave(_intervals);
                            Navigator.of(context).pop();
                          },
                    child: Text(strings.hifz('hifz.schedule.save')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One editable day interval: value, order controls and remove.
class _IntervalRow extends StatelessWidget {
  const _IntervalRow({
    required this.days,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onRemove,
  });

  final int days;
  final bool canMoveUp;
  final bool canMoveDown;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              context.strings.hifz('hifz.schedule.dayValue', <String, Object>{
                'days': days,
              }),
              style: theme.textTheme.bodyMedium,
            ),
          ),
          IconButton(
            tooltip: context.strings.hifz('hifz.schedule.moveUp'),
            visualDensity: VisualDensity.compact,
            onPressed: canMoveUp ? onMoveUp : null,
            icon: const Icon(Icons.arrow_upward_rounded, size: 20),
          ),
          IconButton(
            tooltip: context.strings.hifz('hifz.schedule.moveDown'),
            visualDensity: VisualDensity.compact,
            onPressed: canMoveDown ? onMoveDown : null,
            icon: const Icon(Icons.arrow_downward_rounded, size: 20),
          ),
          IconButton(
            tooltip: context.strings.hifz('hifz.schedule.remove'),
            visualDensity: VisualDensity.compact,
            onPressed: onRemove,
            icon: const Icon(Icons.close_rounded, size: 20),
          ),
        ],
      ),
    );
  }
}

class _RevisionTile extends StatelessWidget {
  const _RevisionTile({required this.verse});

  final MemorizedVerse verse;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final quranVerse = context
        .read<StudyController>()
        .quran
        .verseByGlobalNumber(verse.globalNumber);
    final needsWork = verse.state == VerseMemoryState.needsReview;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      borderColor: (needsWork ? theme.colorScheme.error : noor.gold).withValues(
        alpha: 0.35,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              AyahMedallion(number: verse.verseNumber, size: 30),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.strings.hifz('hifz.surahRef', <String, Object>{
                    'surah': verse.surahNumber,
                    'verse': verse.verseNumber,
                  }),
                  style: theme.textTheme.titleSmall,
                ),
              ),
              NoorBadge(
                label: _stateLabel(context, verse.state),
                glyph: needsWork ? NoorGlyph.bookmark : NoorGlyph.star8,
                tint: needsWork ? theme.colorScheme.error : noor.goldInk,
              ),
            ],
          ),
          if (quranVerse != null) ...<Widget>[
            const SizedBox(height: 10),
            Directionality(
              textDirection: TextDirection.rtl,
              child: Text(
                quranVerse.arabic,
                textAlign: TextAlign.right,
                textScaler: MediaQuery.textScalerOf(context)
                    .clamp(maxScaleFactor: 2),
                style: TextStyle(
                  fontFamily: NoorFonts.quran,
                  fontFamilyFallback: const <String>[NoorFonts.quranFallback],
                  fontSize: 24,
                  height: 2.1,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final stacked =
                  constraints.maxWidth < 300 ||
                  MediaQuery.textScalerOf(context).scale(1) > 1.3;
              final needsWorkButton = OutlinedButton.icon(
                onPressed: () => context
                    .read<StudyController>()
                    .applyRevisionResult(verse, recalled: false),
                icon: const Icon(Icons.replay_rounded, size: 18),
                label: Text(context.strings.hifz('hifz.revision.needsWork')),
              );
              final recalledButton = FilledButton.icon(
                onPressed: () => context
                    .read<StudyController>()
                    .applyRevisionResult(verse, recalled: true),
                icon: const Icon(Icons.check_rounded, size: 18),
                label: Text(context.strings.hifz('hifz.revision.recalled')),
              );
              if (stacked) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    recalledButton,
                    const SizedBox(height: 8),
                    needsWorkButton,
                  ],
                );
              }
              return Row(
                children: <Widget>[
                  Expanded(child: needsWorkButton),
                  const SizedBox(width: 12),
                  Expanded(child: recalledButton),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.reminderEnabled,
    required this.onToggleReminder,
    required this.onDelete,
    required this.similarBadge,
  });

  final HifzPlan plan;
  final bool reminderEnabled;
  final VoidCallback onToggleReminder;
  final VoidCallback onDelete;

  /// Lazy "Similar verses: N" entry provided by the parent screen.
  final Widget similarBadge;

  @override
  Widget build(BuildContext context) {
    final study = context.watch<StudyController>();
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final surah = study.quran.surahs
        .where((s) => s.number == plan.surahNumber)
        .firstOrNull;
    final total = (plan.endVerse - plan.startVerse + 1)
        .clamp(1, 100000)
        .toInt();
    final done = study.memorizedVerses
        .where(
          (v) => v.planId == plan.id && v.state == VerseMemoryState.memorized,
        )
        .length;
    final progress = (done / total).clamp(0.0, 1.0).toDouble();
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      child: Row(
        children: <Widget>[
          NoorProgressRing(
            value: progress,
            size: 48,
            strokeWidth: 4,
            semanticLabel: context.strings.hifz(
              'hifz.plan.progress',
              <String, Object>{'percent': (progress * 100).round()},
            ),
            child: NoorIcon(
              NoorGlyph.star8,
              size: 17,
              color: noor.goldInk,
              strokeWidth: 1.4,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  surah?.englishName ??
                      context.strings.hifz(
                        'hifz.surahFallback',
                        <String, Object>{'number': plan.surahNumber},
                      ),
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  context.strings.hifz('hifz.plan.meta', <String, Object>{
                    'start': plan.startVerse,
                    'end': plan.endVerse,
                    'date': formatDate(plan.targetDate),
                  }),
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 4),
                Text(
                  context.strings.hifz('hifz.plan.memorised', <String, Object>{
                    'done': done,
                    'total': total,
                  }),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: noor.goldInk,
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    final verses = study.memorizedVerses
                        .where((verse) => verse.planId == plan.id)
                        .toList(growable: false);
                    if (verses.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            context.strings.hifz('hifz.plan.noVerses'),
                          ),
                        ),
                      );
                      return;
                    }
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => HifzTestScreen(
                          verses: verses,
                          title: context.strings.hifz(
                            'hifz.plan.practice',
                            <String, Object>{
                              'name':
                                  surah?.englishName ??
                                  context.strings.hifz(
                                    'hifz.surahFallback',
                                    <String, Object>{
                                      'number': plan.surahNumber,
                                    },
                                  ),
                            },
                          ),
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.quiz_outlined, size: 16),
                  label: Text(context.strings.hifz('hifz.plan.testMe')),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 30),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    alignment: AlignmentDirectional.centerStart,
                  ),
                ),
                similarBadge,
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (plan.active)
                IconButton(
                  tooltip: reminderEnabled
                      ? context.strings.hifz('hifz.plan.reminderOn')
                      : context.strings.hifz('hifz.plan.reminderOff'),
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    reminderEnabled
                        ? Icons.notifications_active_rounded
                        : Icons.notifications_none_rounded,
                    color: reminderEnabled ? noor.goldInk : null,
                  ),
                  onPressed: onToggleReminder,
                ),
              IconButton(
                tooltip: context.strings.hifz('hifz.plan.delete'),
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: onDelete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VerseStateCard extends StatelessWidget {
  const _VerseStateCard({required this.verse, required this.quranVerse});

  final MemorizedVerse verse;
  final Verse? quranVerse;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final memorized = verse.state == VerseMemoryState.memorized;
    final card = SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: (memorized ? noor.accent : noor.gold).withValues(
                alpha: 0.14,
              ),
            ),
            child: Center(
              child: NoorIcon(
                memorized ? NoorGlyph.star8 : NoorGlyph.bookmark,
                size: 16,
                color: memorized ? noor.accent : noor.goldInk,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  context.strings.hifz('hifz.surahRef', <String, Object>{
                    'surah': verse.surahNumber,
                    'verse': verse.verseNumber,
                  }),
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  context.strings.hifz(
                    'hifz.stateCard.nextReview',
                    <String, Object>{
                      'date': formatShortDate(verse.nextReviewAt),
                      'count': verse.reviewCount,
                    },
                  ),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (quranVerse == null)
            const SizedBox.shrink()
          else
            PopupMenuButton<VerseMemoryState>(
              tooltip: context.strings.hifz('hifz.stateCard.change'),
              icon: const Icon(Icons.more_horiz_rounded),
              onSelected: (state) =>
                  context.read<StudyController>().setMemoryState(
                    quranVerse!,
                    state: state,
                    planId: verse.planId,
                  ),
              itemBuilder: (context) => <PopupMenuEntry<VerseMemoryState>>[
                PopupMenuItem<VerseMemoryState>(
                  value: VerseMemoryState.memorized,
                  child: Text(context.strings.hifz('hifz.state.memorized')),
                ),
                PopupMenuItem<VerseMemoryState>(
                  value: VerseMemoryState.needsReview,
                  child: Text(context.strings.hifz('hifz.state.needsReview')),
                ),
              ],
            ),
        ],
      ),
    );
    return memorized ? _MemorizedShimmer(child: card) : card;
  }
}

/// A single, soft gold sweep when a verse becomes memorised. No confetti.
class _MemorizedShimmer extends StatelessWidget {
  const _MemorizedShimmer({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (noorReduceMotion(context)) return child;
    final gold = NoorTheme.of(context).gold;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1100),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Stack(
        children: <Widget>[
          child!,
          Positioned.fill(
            child: IgnorePointer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(NoorRadii.card),
                child: CustomPaint(
                  painter: _ShimmerPainter(progress: value, gold: gold),
                ),
              ),
            ),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _ShimmerPainter extends CustomPainter {
  const _ShimmerPainter({required this.progress, required this.gold});

  final double progress;
  final Color gold;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.width * (-0.35 + 1.7 * progress);
    final band = size.width * 0.45;
    final rect = Rect.fromLTWH(center - band / 2, 0, band, size.height);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: <Color>[
            gold.withValues(alpha: 0),
            gold.withValues(alpha: 0.13),
            gold.withValues(alpha: 0),
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_ShimmerPainter old) =>
      old.progress != progress || old.gold != gold;
}

class _Heatmap extends StatelessWidget {
  const _Heatmap({required this.days, required this.counts});

  final Set<String> days;
  final Map<String, int> counts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final today = DateTime.now();
    final cells = <Widget>[];
    for (var i = 83; i >= 0; i--) {
      final date = DateTime(
        today.year,
        today.month,
        today.day,
      ).subtract(Duration(days: i));
      final key = dayKey(date);
      final active = days.contains(key);
      final count = counts[key] ?? 0;
      final level = !active
          ? 0
          : count <= 1
          ? 1
          : count <= 2
          ? 2
          : count <= 4
          ? 3
          : 4;
      final base = theme.colorScheme.outline.withValues(alpha: 0.18);
      final color = level == 0
          ? base
          : Color.lerp(
              noor.accent.withValues(alpha: 0.30),
              noor.accent,
              (level - 1) / 3,
            )!;
      cells.add(
        Semantics(
          label: context.strings.hifz('hifz.heatmap.cell', <String, Object>{
            'date': formatDate(date),
            'detail': active
                ? count == 1
                      ? context.strings.hifz(
                          'hifz.heatmap.reviewOne',
                          <String, Object>{'count': count},
                        )
                      : context.strings.hifz(
                          'hifz.heatmap.reviewMany',
                          <String, Object>{'count': count},
                        )
                : context.strings.hifz('hifz.heatmap.noReview'),
          }),
          child: Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(5),
              border: level == 0
                  ? null
                  : Border.all(color: noor.gold.withValues(alpha: 0.12)),
            ),
          ),
        ),
      );
    }
    final content = Wrap(spacing: 5, runSpacing: 5, children: cells);
    if (noorReduceMotion(context)) return content;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(opacity: value, child: child),
      child: content,
    );
  }
}

/// Computes a plan's look-alike verses after the first frame so the plan list
/// paints immediately, then offers the count as a button.
class _SimilarBadge extends StatefulWidget {
  const _SimilarBadge({super.key, required this.load, required this.onTap});

  final List<MutashabihMatch> Function() load;
  final ValueChanged<List<MutashabihMatch>> onTap;

  @override
  State<_SimilarBadge> createState() => _SimilarBadgeState();
}

class _SimilarBadgeState extends State<_SimilarBadge> {
  List<MutashabihMatch>? _matches;

  @override
  void initState() {
    super.initState();
    unawaited(_compute());
  }

  Future<void> _compute() async {
    // Yield once so the surrounding list can paint before the scan runs.
    await Future<void>.delayed(Duration.zero);
    if (!mounted) return;
    final matches = widget.load();
    if (!mounted) return;
    setState(() => _matches = matches);
  }

  @override
  Widget build(BuildContext context) {
    final matches = _matches;
    if (matches == null || matches.isEmpty) return const SizedBox.shrink();
    return TextButton.icon(
      onPressed: () => widget.onTap(matches),
      icon: const Icon(Icons.compare_arrows_rounded, size: 16),
      label: Text(
        context.strings.practice(
          'practice.similar.badge',
          <String, Object>{'count': matches.length},
        ),
      ),
      style: TextButton.styleFrom(
        padding: EdgeInsets.zero,
        minimumSize: const Size(0, 30),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        alignment: AlignmentDirectional.centerStart,
      ),
    );
  }
}
