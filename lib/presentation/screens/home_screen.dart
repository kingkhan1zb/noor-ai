import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/date_utils.dart';
import '../../core/l10n/noor_l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/noor_icons.dart';
import '../../core/theme/noor_motion.dart';
import '../../data/models/quran_models.dart';
import '../../data/models/user_models.dart';
import '../../state/ai_controller.dart';
import '../../state/auth_controller.dart';
import '../../state/settings_controller.dart';
import '../../state/study_controller.dart';
import '../widgets/avatar_button.dart';
import '../widgets/daily_content_cards.dart';
import '../widgets/disclaimer_banner.dart';
import '../widgets/khatm_certificate.dart';
import '../widgets/noor_ornaments.dart';
import '../widgets/progress_share_card.dart';
import 'achievements/achievement_badge.dart';
import 'achievements/achievement_monitor.dart';
import 'achievements/achievement_progress.dart';
import 'achievements/achievement_rules.dart';
import 'ai/companion_screen.dart';
import 'hifz/hifz_screen.dart';
import 'library/hadith_screen.dart';
import 'library/reading_plans_screen.dart';
import 'library/tafsir_screen.dart';
import 'media/recitations_screen.dart';
import 'reading/reader_screen.dart';
import 'tajweed/tajweed_screen.dart';

/// Looks up a home string and fills its `{name}` placeholders.
String _homeText(BuildContext context, String key, [Map<String, Object>? values]) {
  var text = context.strings.t(key);
  if (values != null) {
    for (final MapEntry<String, Object> entry in values.entries) {
      text = text.replaceAll('{${entry.key}}', '${entry.value}');
    }
  }
  return text;
}

/// Picks one verse per day from the bundled dataset.
///
/// The day of the year modulo the verse count makes the choice deterministic:
/// it is stable across rebuilds, devices and app restarts, and changes once a
/// day. Walks the surahs instead of flattening 6,236 verses on every build.
Verse? _verseOfTheDay(StudyController study, {DateTime? now}) {
  final surahs = study.quran.surahs;
  if (surahs.isEmpty) return null;
  var total = 0;
  for (final surah in surahs) {
    total += surah.numberOfAyahs;
  }
  if (total <= 0) return null;
  final date = now ?? DateTime.now();
  final dayOfYear =
      DateTime.utc(date.year, date.month, date.day).difference(DateTime.utc(date.year)).inDays;
  var index = dayOfYear % total;
  for (final surah in surahs) {
    if (index < surah.numberOfAyahs) {
      final verses = study.quran.versesForSurah(surah.number);
      return index < verses.length ? verses[index] : verses.firstOrNull;
    }
    index -= surah.numberOfAyahs;
  }
  return null;
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final study = context.watch<StudyController>();
    final settings = context.watch<SettingsController>();
    final auth = context.watch<AuthController>();
    final ai = context.watch<AiController>();
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final due = study.dueVerses();
    final lastRead = study.lastRead;
    final lastSurah = lastRead == null
        ? null
        : study.quran.surahs.where((s) => s.number == lastRead.surahNumber).firstOrNull;
    final achievementStats = achievementStatsFor(study);
    final earnedBadges = earnedAchievementIds(achievementStats);
    final verseOfDay = _verseOfTheDay(study);
    final verseOfDaySurah = verseOfDay == null
        ? null
        : study.quran.surahs.where((s) => s.number == verseOfDay.surahNumber).firstOrNull;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Row(
          children: <Widget>[
            NoorLogoMark(size: 30),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Noor AI',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontFamily: NoorFonts.heading,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        actions: <Widget>[
          const AvatarButton(),
          IconButton(
            tooltip: context.strings.t('home.readingSettings'),
            icon: const Icon(Icons.text_fields_rounded),
            onPressed: () => _openSettings(context),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: NoorPage(
        scrollable: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            NoorFadeRise(
              child: _GreetingHero(
                name: settings.settings.displayName.split(' ').first,
                streak: study.streak,
                isDemo: auth.isDemo,
              ),
            ),
            const SizedBox(height: 18),
            if (study.error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(study.error!, style: TextStyle(color: theme.colorScheme.error)),
              ),
            NoorFadeRise(
              delay: const Duration(milliseconds: 60),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: _MetricCard(
                      glyph: NoorGlyph.lantern,
                      label: context.strings.t('home.dayStreak'),
                      value: '${study.streak}',
                      progress: (study.streak / 21).clamp(0.0, 1.0).toDouble(),
                      accent: noor.gold,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MetricCard(
                      glyph: NoorGlyph.medallion,
                      label: context.strings.t('home.dueRevisions'),
                      value: '${due.length}',
                      progress: due.isEmpty
                          ? 0.0
                          : (due.length / (study.memorizedVerses.isEmpty ? due.length : study.memorizedVerses.length))
                              .clamp(0.0, 1.0)
                              .toDouble(),
                      accent: due.isEmpty ? null : noor.accent,
                      highlight: due.isNotEmpty,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            NoorFadeRise(
              delay: const Duration(milliseconds: 90),
              child: _TodayReadingCard(
                versesToday: study.todayVersesRead,
                goal: study.dailyReadingGoal,
                progress: study.dailyGoalProgress,
                goalMet: study.dailyGoalMet,
                onEditGoal: () => _editDailyGoal(context, study, settings),
              ),
            ),
            const SizedBox(height: 16),
            NoorFadeRise(
              delay: const Duration(milliseconds: 110),
              child: _ContinueReadingCard(
                lastRead: lastRead,
                lastSurahName: lastSurah?.englishName,
                onOpen: () {
                  final surah = lastRead?.surahNumber ?? 112;
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ReaderScreen(surahNumber: surah, initialVerse: lastRead?.verseNumber),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            if (verseOfDay != null) ...<Widget>[
              NoorFadeRise(
                delay: const Duration(milliseconds: 120),
                child: _VerseOfDayCard(
                  verse: verseOfDay,
                  surahName: verseOfDaySurah?.englishName,
                  onTafsir: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TafsirScreen(
                        surahNumber: verseOfDay.surahNumber,
                        verseNumber: verseOfDay.numberInSurah,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            NoorFadeRise(
              delay: const Duration(milliseconds: 122),
              child: const DailyContentCards(),
            ),
            const SizedBox(height: 16),
            NoorFadeRise(
              delay: const Duration(milliseconds: 125),
              child: const _DailyQuizCard(),
            ),
            const SizedBox(height: 16),
            NoorFadeRise(
              delay: const Duration(milliseconds: 130),
              child: _ActivityHeatmapCard(
                readingLog: study.readingLog,
                streak: study.readingStreak,
                totalVerses: study.totalVersesRead,
                onShare: () => showProgressShareCard(
                  context,
                  streak: study.readingStreak,
                  versesRead: study.totalVersesRead,
                  khatmPercent: achievementStats.khatmPercent,
                  memorizedVerses: study.memorizedVerses.length,
                  badgesEarned: earnedBadges.length,
                ),
              ),
            ),
            const SizedBox(height: 16),
            NoorFadeRise(
              delay: const Duration(milliseconds: 150),
              child: SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SectionHeader(
                      title: context.strings.t('home.todaysReminders'),
                      trailing: due.isEmpty
                          ? null
                          : NoorBadge(
                              label: _homeText(context, 'home.dueCount', <String, Object>{'count': due.length}),
                              glyph: NoorGlyph.hifz,
                              tint: noor.accent,
                            ),
                    ),
                    const SizedBox(height: 12),
                    if (due.isEmpty)
                      Text(
                        context.strings.t('home.nothingDue'),
                        style: theme.textTheme.bodyMedium,
                      )
                    else
                      ...due.take(3).map(
                        (verse) => _ReminderRow(
                          verseNumber: verse.verseNumber,
                          surahNumber: verse.surahNumber,
                          needsReview: verse.stateLabel == 'Needs review',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(builder: (_) => const HifzScreen()),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            NoorFadeRise(
              delay: const Duration(milliseconds: 170),
              child: _KhatmCard(
                progress: study.khatmProgress,
                remaining: study.khatmRemainingVerses,
                totalVerses: study.totalVersesRead,
                estimatedDays: study.estimatedDaysToKhatm,
                targetDays: study.khatmTargetDays,
                dailyGoal: study.dailyReadingGoal,
                onEditTarget: () => _editKhatmTarget(context, study, settings),
                onViewCertificate: () => showKhatmCertificate(
                  context,
                  name: settings.settings.displayName,
                  completedOn: khatmCompletionDate(study.readingLog),
                  versesRead: StudyController.quranVerseCount,
                ),
              ),
            ),
            const SizedBox(height: 16),
            NoorFadeRise(
              delay: const Duration(milliseconds: 180),
              child: AchievementMonitor(
                child: SoftCard(
                  padding: const EdgeInsetsDirectional.fromSTEB(18, 16, 18, 12),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const AchievementsScreen()),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          NoorIcon(NoorGlyph.medallion, size: 19, color: noor.goldInk),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              context.strings.t('home.achievements'),
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                          NoorBadge(
                            label: _homeText(
                              context,
                              'home.badgesEarned',
                              <String, Object>{'count': earnedBadges.length},
                            ),
                            glyph: NoorGlyph.star8,
                            tint: noor.goldInk,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        context.strings.t('home.achievementsCardSubtitle'),
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: earnedBadges.isEmpty
                                ? Text(
                                    context.strings.t('home.noBadgesYet'),
                                    style: theme.textTheme.bodySmall,
                                  )
                                : FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: AlignmentDirectional.centerStart,
                                    child: AchievementMedallionRow(earnedIds: earnedBadges),
                                  ),
                          ),
                          TextButton.icon(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(builder: (_) => const AchievementsScreen()),
                            ),
                            icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                            label: Text(context.strings.t('home.viewAllBadges')),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            NoorFadeRise(
              delay: const Duration(milliseconds: 190),
              child: SoftCard(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        NoorIcon(NoorGlyph.noor, size: 20, color: noor.goldInk),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            context.strings.t('home.studyCompanion'),
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      ai.selected?.summary ?? context.strings.t('home.companionEmpty'),
                      style: theme.textTheme.bodyMedium,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton.icon(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(builder: (_) => const CompanionScreen()),
                        ),
                        icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                        label: Text(
                          ai.selected == null
                              ? context.strings.t('home.openCompanion')
                              : context.strings.t('home.viewPlan'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            NoorFadeRise(
              delay: const Duration(milliseconds: 230),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SectionHeader(
                    title: context.strings.t('home.quickActions'),
                    subtitle: context.strings.t('home.quickActionsSubtitle'),
                  ),
                  const SizedBox(height: 12),
                  _QuickActionPair(
                    left: _QuickAction(
                      glyph: NoorGlyph.tajweed,
                      label: context.strings.t('home.tajweedLessons'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const TajweedScreen()),
                      ),
                    ),
                    right: _QuickAction(
                      glyph: NoorGlyph.hifz,
                      label: context.strings.t('home.hifzPlans'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const HifzScreen()),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _QuickActionPair(
                    left: _QuickAction(
                      glyph: NoorGlyph.headphones,
                      label: context.strings.t('home.myRecitations'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const RecitationsScreen()),
                      ),
                    ),
                    right: _QuickAction(
                      glyph: NoorGlyph.book,
                      label: themeModeChipLabel(context, settings.themeMode),
                      onTap: () => _openSettings(context),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            NoorFadeRise(
              delay: const Duration(milliseconds: 235),
              child: _ReadingPlansCard(
                onOpen: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const ReadingPlansScreen()),
                ),
              ),
            ),
            const SizedBox(height: 12),
            NoorFadeRise(
              delay: const Duration(milliseconds: 240),
              child: _HadithLibraryCard(
                onOpen: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const HadithScreen()),
                ),
              ),
            ),
            const SizedBox(height: 20),
            const DisclaimerBanner(compact: true),
          ],
        ),
      ),
    );
  }

  String themeModeChipLabel(BuildContext context, String mode) => switch (mode) {
        'light' => context.strings.t('home.dayTheme'),
        'dark' => context.strings.t('home.nightTheme'),
        _ => context.strings.t('home.systemTheme'),
      };

  void _openSettings(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => const _ReadingSettingsSheet(),
    );
  }

  Future<void> _editDailyGoal(
    BuildContext context,
    StudyController study,
    SettingsController settings,
  ) async {
    final value = await showDialog<int>(
      context: context,
      builder: (_) => _NumberEditDialog(
        title: context.strings.t('home.dailyGoalTitle'),
        message: context.strings.t('home.dailyGoalMessage'),
        initial: study.dailyReadingGoal,
        min: 1,
        max: 50,
        unit: context.strings.t('home.versesPerDay'),
      ),
    );
    if (value == null) return;
    await study.setDailyReadingGoal(value, settings);
  }

  Future<void> _editKhatmTarget(
    BuildContext context,
    StudyController study,
    SettingsController settings,
  ) async {
    final value = await showDialog<int>(
      context: context,
      builder: (_) => _NumberEditDialog(
        title: context.strings.t('home.khatmTargetTitle'),
        message: context.strings.t('home.khatmTargetMessage'),
        initial: study.khatmTargetDays,
        min: 1,
        max: 365,
        unit: context.strings.t('home.daysPerKhatm'),
      ),
    );
    if (value == null) return;
    await study.setKhatmTargetDays(value, settings);
  }
}

class _GreetingHero extends StatelessWidget {
  const _GreetingHero({required this.name, required this.streak, required this.isDemo});

  final String name;
  final int streak;
  final bool isDemo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final hour = DateTime.now().hour;
    final timeLine = hour < 12
        ? context.strings.t('home.morning')
        : hour < 17
            ? context.strings.t('home.afternoon')
            : context.strings.t('home.evening');
    // The hero sky changes with the time of day, so a soft scrim is laid over
    // the scene and the text colours follow the app brightness. This keeps the
    // greeting readable on every sky, in light and dark themes alike.
    final dark = theme.brightness == Brightness.dark;
    final scrim = dark ? NoorColors.midnight : NoorColors.paperWarm;
    final onSky = dark ? NoorColors.moonText : NoorColors.ink;
    final onSkyMuted = onSky.withValues(alpha: 0.9);
    final nameColor = dark ? NoorColors.mintSoft : NoorColors.emeraldDeep;
    return ClipRRect(
      borderRadius: BorderRadius.circular(NoorRadii.large),
      child: Stack(
        children: <Widget>[
          Positioned(
            top: -36,
            left: 0,
            right: 0,
            bottom: 0,
            // The scene is decorative: keep it dim so the greeting stays the
            // clear foreground on small screens, in both themes.
            child: Opacity(opacity: dark ? 0.55 : 0.45, child: _ParallaxScene()),
          ),
          // Legibility scrim: strongest behind the greeting, fading out so the
          // dome scene stays visible.
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const <double>[0, 0.6, 1],
                    colors: <Color>[
                      scrim.withValues(alpha: dark ? 0.9 : 0.94),
                      scrim.withValues(alpha: dark ? 0.55 : 0.6),
                      scrim.withValues(alpha: dark ? 0.12 : 0.15),
                    ],
                  ),
                ),
              ),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 190),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 18, 16, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              context.strings.t('home.greeting'),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: onSkyMuted,
                                fontWeight: FontWeight.w700,
                                height: 1.3,
                              ),
                            ),
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.headlineMedium?.copyWith(
                                fontFamily: NoorFonts.heading,
                                fontWeight: FontWeight.w700,
                                color: nameColor,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              timeLine,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: onSkyMuted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      StreakLantern(streak: streak, size: 88),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: <Widget>[
                      if (isDemo)
                        NoorBadge(label: context.strings.t('home.demoOffline'), glyph: NoorGlyph.dome),
                      NoorBadge(
                        label: context.strings.t('home.heroBadge'),
                        glyph: NoorGlyph.book,
                        tint: noor.isDark ? NoorColors.mintSoft : NoorColors.emeraldDeep,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Very slow dome parallax while the home page scrolls. It reads the enclosing
/// scroll position, so no extra state or controller is needed, and it is
/// disabled when the platform asks for reduced motion.
class _ParallaxScene extends StatelessWidget {
  const _ParallaxScene();

  @override
  Widget build(BuildContext context) {
    final position = Scrollable.maybeOf(context)?.position;
    if (noorReduceMotion(context) || position == null) return const DomeHeroScene();
    return AnimatedBuilder(
      animation: position,
      builder: (context, child) {
        final shift = (position.pixels * 0.10).clamp(0.0, 36.0).toDouble();
        return Transform.translate(offset: Offset(0, shift), child: child);
      },
      child: const DomeHeroScene(),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.glyph,
    required this.label,
    required this.value,
    required this.progress,
    this.accent,
    this.highlight = false,
  });

  final NoorGlyph glyph;
  final String label;
  final String value;
  final double progress;
  final Color? accent;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final color = accent ?? (highlight ? noor.gold : (noor.isDark ? noor.accent : NoorColors.emerald));
    return SoftCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: <Widget>[
          NoorProgressRing(
            value: progress,
            size: 46,
            strokeWidth: 4,
            color: color,
            semanticLabel: '$label $value',
            child: NoorIcon(glyph, size: 20, color: color, strokeWidth: 1.6),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  value,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontFamily: NoorFonts.heading,
                    fontWeight: FontWeight.w700,
                    height: 1,
                    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 2,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ContinueReadingCard extends StatelessWidget {
  const _ContinueReadingCard({
    required this.lastRead,
    required this.lastSurahName,
    required this.onOpen,
  });

  final ReadingProgress? lastRead;
  final String? lastSurahName;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Stack(
        children: <Widget>[
          PositionedDirectional(
            end: -10,
            top: -18,
            child: NoorIcon(
              NoorGlyph.bookmark,
              size: 62,
              color: noor.gold.withValues(alpha: 0.14),
              filled: true,
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  NoorIcon(NoorGlyph.bookmark, size: 18, color: noor.goldInk),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.strings.t('home.continueReading'),
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                lastRead == null
                    ? context.strings.t('home.startAnywhere')
                    : '${lastSurahName ?? '${context.strings.t('home.surah')} ${lastRead!.surahNumber}'}'
                        ' · ${context.strings.t('home.verse')} ${lastRead!.verseNumber}'
                        ' · ${formatShortDate(lastRead!.updatedAt)}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FilledButton.icon(
                  onPressed: onOpen,
                  icon: const Icon(Icons.play_arrow_rounded, size: 20),
                  label: Text(lastRead == null
                      ? context.strings.t('home.startReading')
                      : _homeText(
                          context,
                          'home.resumeAt',
                          <String, Object>{'location': '${lastRead!.surahNumber}:${lastRead!.verseNumber}'},
                        )),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReminderRow extends StatelessWidget {
  const _ReminderRow({
    required this.verseNumber,
    required this.surahNumber,
    required this.needsReview,
    required this.onTap,
  });

  final int verseNumber;
  final int surahNumber;
  final bool needsReview;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(NoorRadii.medium),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: <Widget>[
            AyahMedallion(number: verseNumber, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    _homeText(
                      context,
                      'home.surahVerse',
                      <String, Object>{'surah': surahNumber, 'verse': verseNumber},
                    ),
                    style: theme.textTheme.titleSmall,
                  ),
                  Text(
                    needsReview
                        ? context.strings.t('home.needsReview')
                        : context.strings.t('home.dueForRecall'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: needsReview ? theme.colorScheme.error : noor.goldInk,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: theme.colorScheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _QuickActionPair extends StatelessWidget {
  const _QuickActionPair({required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(child: left),
          const SizedBox(width: 10),
          Expanded(child: right),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.glyph, required this.label, required this.onTap});

  final NoorGlyph glyph;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: <Widget>[
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.colorScheme.primaryContainer.withValues(alpha: noor.isDark ? 0.5 : 0.8),
            ),
            child: Center(
              child: NoorIcon(
                glyph,
                size: 19,
                color: noor.isDark ? noor.accent : NoorColors.emeraldDeep,
                strokeWidth: 1.6,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

/// Deterministic verse of the day with its Arabic text, translation, and a
/// Tafsir action.
class _VerseOfDayCard extends StatelessWidget {
  const _VerseOfDayCard({
    required this.verse,
    required this.surahName,
    required this.onTafsir,
  });

  final Verse verse;
  final String? surahName;
  final VoidCallback onTafsir;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      padding: const EdgeInsetsDirectional.fromSTEB(18, 16, 18, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              NoorIcon(NoorGlyph.medallion, size: 18, color: noor.goldInk),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.strings.t('home.verseOfDay'),
                  style: theme.textTheme.titleMedium,
                ),
              ),
              NoorBadge(label: verse.reference, glyph: NoorGlyph.star8, tint: noor.goldInk),
            ],
          ),
          const SizedBox(height: 12),
          Directionality(
            textDirection: TextDirection.rtl,
            child: Text(
              verse.arabic,
              textAlign: TextAlign.right,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: NoorFonts.quran,
                fontFamilyFallback: const <String>[NoorFonts.quranFallback],
                fontSize: 23,
                height: 2.0,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            verse.translation,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium,
          ),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  surahName == null ? verse.reference : '$surahName · ${verse.reference}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall,
                ),
              ),
              TextButton.icon(
                onPressed: onTafsir,
                icon: const Icon(Icons.menu_book_rounded, size: 16),
                label: Text(context.strings.t('home.verseOfDayTafsir')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Entry point to the hadith library from the home screen.
class _HadithLibraryCard extends StatelessWidget {
  const _HadithLibraryCard({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      onTap: onOpen,
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 14),
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.colorScheme.primaryContainer.withValues(alpha: noor.isDark ? 0.5 : 0.8),
            ),
            child: Center(
              child: NoorIcon(
                NoorGlyph.book,
                size: 20,
                color: noor.isDark ? noor.accent : NoorColors.emeraldDeep,
                strokeWidth: 1.6,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(context.strings.t('home.hadithLibrary'), style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  context.strings.t('home.hadithLibrarySubtitle'),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: theme.colorScheme.onSurfaceVariant),
        ],
      ),
    );
  }
}

/// Groups thousands: 6236 -> 6,236.
String _formatCount(int value) {
  final digits = value.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

/// Maps a day's verse count onto five heatmap levels (0 = none).
int _heatLevel(int verses) {
  if (verses <= 0) return 0;
  if (verses <= 2) return 1;
  if (verses <= 5) return 2;
  if (verses <= 10) return 3;
  return 4;
}

class _TodayReadingCard extends StatelessWidget {
  const _TodayReadingCard({
    required this.versesToday,
    required this.goal,
    required this.progress,
    required this.goalMet,
    required this.onEditGoal,
  });

  final int versesToday;
  final int goal;
  final double progress;
  final bool goalMet;
  final VoidCallback onEditGoal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final accent = goalMet ? noor.accent : noor.gold;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
      child: Row(
        children: <Widget>[
          NoorProgressRing(
            value: progress,
            size: 74,
            strokeWidth: 6,
            color: accent,
            semanticLabel: _homeText(
              context,
              'home.todayProgressSemantics',
              <String, Object>{'verses': versesToday, 'goal': goal},
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  '$versesToday',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontFamily: NoorFonts.heading,
                    fontWeight: FontWeight.w700,
                    height: 1,
                  ),
                ),
                Text('/ $goal', style: theme.textTheme.labelSmall),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    NoorIcon(NoorGlyph.book, size: 17, color: noor.goldInk),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.strings.t('home.todayReading'),
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  goalMet
                      ? _homeText(
                          context,
                          'home.goalReached',
                          <String, Object>{'verses': versesToday},
                        )
                      : _homeText(
                          context,
                          'home.todayProgress',
                          <String, Object>{
                            'verses': versesToday,
                            'goal': goal,
                            'remaining': goal - versesToday,
                          },
                        ),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: onEditGoal,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(Icons.tune_rounded, size: 16),
                    label: Text(
                      _homeText(context, 'home.goalChip', <String, Object>{'goal': goal}),
                    ),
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

class _ActivityHeatmapCard extends StatelessWidget {
  const _ActivityHeatmapCard({
    required this.readingLog,
    required this.streak,
    required this.totalVerses,
    required this.onShare,
  });

  final Map<String, int> readingLog;
  final int streak;
  final int totalVerses;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SectionHeader(
            title: context.strings.t('home.readingActivity'),
            subtitle: context.strings.t('home.readingActivitySubtitle'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                NoorBadge(
                  label: streak == 0
                      ? context.strings.t('home.noStreakYet')
                      : _homeText(context, 'home.dayStreakBadge', <String, Object>{'days': streak}),
                  glyph: NoorGlyph.lantern,
                  tint: streak == 0 ? null : noor.goldInk,
                ),
                const SizedBox(width: 2),
                IconButton(
                  tooltip: context.strings.t('home.shareProgress'),
                  visualDensity: VisualDensity.compact,
                  iconSize: 18,
                  icon: const Icon(Icons.share_rounded),
                  onPressed: onShare,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _ActivityHeatmap(readingLog: readingLog),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(context.strings.t('home.less'), style: theme.textTheme.labelSmall),
              for (var level = 0; level <= 4; level++) _HeatSquare(level: level, size: 10),
              Text(context.strings.t('home.more'), style: theme.textTheme.labelSmall),
              const SizedBox(width: 4),
              Text(
                _homeText(
                  context,
                  'home.versesRead',
                  <String, Object>{'count': _formatCount(totalVerses)},
                ),
                style: theme.textTheme.labelSmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActivityHeatmap extends StatelessWidget {
  const _ActivityHeatmap({required this.readingLog});

  final Map<String, int> readingLog;

  @override
  Widget build(BuildContext context) {
    final today = startOfDay(DateTime.now());
    final first = today.subtract(const Duration(days: 83));
    // Align columns to weeks starting on Sunday so rows read as weekdays.
    final gridStart = first.subtract(Duration(days: first.weekday % 7));
    final totalDays = today.difference(gridStart).inDays + 1;
    final columns = (totalDays / 7).ceil();
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 3.0;
        final available = constraints.maxWidth.isFinite ? constraints.maxWidth : 320.0;
        final cell = ((available - (columns - 1) * gap) / columns).clamp(3.0, 20.0).toDouble();
        return Align(
          alignment: AlignmentDirectional.centerStart,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: List<Widget>.generate(columns, (column) {
              return Padding(
                padding: EdgeInsetsDirectional.only(end: column == columns - 1 ? 0 : gap),
                child: Column(
                  children: List<Widget>.generate(7, (row) {
                    final day = gridStart.add(Duration(days: column * 7 + row));
                    final verses = day.isAfter(today) ? 0 : (readingLog[dayKey(day)] ?? 0);
                    return Padding(
                      padding: EdgeInsets.only(bottom: row == 6 ? 0 : gap),
                      child: day.isAfter(today)
                          ? SizedBox(width: cell, height: cell)
                          : _HeatSquare(
                              level: _heatLevel(verses),
                              size: cell,
                              isToday: isSameDay(day, today),
                              label: _homeText(
                                context,
                                'home.heatmapDayLabel',
                                <String, Object>{'date': formatShortDate(day), 'verses': verses},
                              ),
                            ),
                    );
                  }),
                ),
              );
            }),
          ),
        );
      },
    );
  }
}

class _HeatSquare extends StatelessWidget {
  const _HeatSquare({required this.level, required this.size, this.isToday = false, this.label});

  final int level;
  final double size;
  final bool isToday;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final color = level == 0
        ? theme.colorScheme.outline.withValues(alpha: 0.16)
        : Color.lerp(noor.gold, noor.accent, (level - 1) / 3)!
            .withValues(alpha: (0.35 + 0.165 * (level - 1)).clamp(0.0, 1.0));
    final square = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular((size * 0.3).clamp(2.0, 5.0)),
        border: isToday ? Border.all(color: noor.gold, width: 1.2) : null,
      ),
    );
    return label == null ? square : Semantics(label: label, child: square);
  }
}

class _KhatmCard extends StatelessWidget {
  const _KhatmCard({
    required this.progress,
    required this.remaining,
    required this.totalVerses,
    required this.estimatedDays,
    required this.targetDays,
    required this.dailyGoal,
    required this.onEditTarget,
    required this.onViewCertificate,
  });

  final double progress;
  final int remaining;
  final int totalVerses;
  final int estimatedDays;
  final int targetDays;
  final int dailyGoal;
  final VoidCallback onEditTarget;
  final VoidCallback onViewCertificate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final percent = progress * 100;
    final percentLabel = percent > 0 && percent < 10
        ? percent.toStringAsFixed(1)
        : percent.toStringAsFixed(0);
    final onTrack = estimatedDays <= targetDays;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              NoorIcon(NoorGlyph.medallion, size: 18, color: noor.goldInk),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.strings.t('home.khatmTracker'),
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              NoorProgressRing(
                value: progress,
                size: 66,
                strokeWidth: 6,
                semanticLabel: _homeText(
                  context,
                  'home.percentReadSemantics',
                  <String, Object>{'percent': percentLabel},
                ),
                child: Text(
                  '$percentLabel%',
                  style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      _homeText(
                        context,
                        'home.khatmVerses',
                        <String, Object>{
                          'read': _formatCount(totalVerses),
                          'total': _formatCount(StudyController.quranVerseCount),
                        },
                      ),
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _homeText(
                        context,
                        'home.versesRemaining',
                        <String, Object>{'count': _formatCount(remaining)},
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                    Text(
                      _homeText(
                        context,
                        'home.khatmEstimate',
                        <String, Object>{
                          'days': _formatCount(estimatedDays),
                          'goal': dailyGoal,
                        },
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 6),
                    NoorBadge(
                      label: onTrack
                          ? _homeText(
                              context,
                              'home.onTrack',
                              <String, Object>{'days': targetDays},
                            )
                          : _homeText(
                              context,
                              'home.keepGoing',
                              <String, Object>{'days': targetDays},
                            ),
                      glyph: NoorGlyph.dome,
                      tint: onTrack ? noor.accent : noor.goldInk,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: onEditTarget,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: const Icon(Icons.flag_rounded, size: 16),
              label: Text(
                _homeText(
                  context,
                  'home.khatmTargetChip',
                  <String, Object>{'days': targetDays},
                ),
              ),
            ),
          ),
          if (progress >= 1) ...<Widget>[
            const SizedBox(height: 6),
            FilledButton.tonalIcon(
              onPressed: onViewCertificate,
              icon: const Icon(Icons.workspace_premium_rounded, size: 18),
              label: Text(context.strings.t('home.viewKhatmCertificate')),
            ),
          ],
        ],
      ),
    );
  }
}

class _NumberEditDialog extends StatefulWidget {
  const _NumberEditDialog({
    required this.title,
    required this.message,
    required this.initial,
    required this.min,
    required this.max,
    required this.unit,
  });

  final String title;
  final String message;
  final int initial;
  final int min;
  final int max;
  final String unit;

  @override
  State<_NumberEditDialog> createState() => _NumberEditDialogState();
}

class _NumberEditDialogState extends State<_NumberEditDialog> {
  late int _value = widget.initial.clamp(widget.min, widget.max).toInt();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(widget.message, style: theme.textTheme.bodySmall),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              IconButton.filledTonal(
                tooltip: context.strings.t('home.decrease'),
                onPressed: _value > widget.min ? () => setState(() => _value--) : null,
                icon: const Icon(Icons.remove_rounded),
              ),
              Expanded(
                child: Column(
                  children: <Widget>[
                    Text(
                      '$_value',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontFamily: NoorFonts.heading,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(widget.unit, textAlign: TextAlign.center, style: theme.textTheme.labelSmall),
                  ],
                ),
              ),
              IconButton.filledTonal(
                tooltip: context.strings.t('home.increase'),
                onPressed: _value < widget.max ? () => setState(() => _value++) : null,
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Slider(
            value: _value.toDouble(),
            min: widget.min.toDouble(),
            max: widget.max.toDouble(),
            divisions: widget.max - widget.min,
            label: '$_value',
            onChanged: (value) => setState(() => _value = value.round()),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.strings.t('home.cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_value),
          child: Text(context.strings.t('home.save')),
        ),
      ],
    );
  }
}

const _arabicSpecimen =
    'ا ب ت ث ج ح خ د ذ ر ز س ش ص ض ط ظ ع غ ف ق ك ل م ن ه و ي';

class _ReadingSettingsSheet extends StatelessWidget {
  const _ReadingSettingsSheet();

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final night = settings.readerTheme == 'night';
    final page = night ? NoorColors.readerNightPage : NoorColors.readerDayPage;
    final ink = night ? NoorColors.readerNightInk : NoorColors.readerDayInk;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, 8, 24, 32 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(context.strings.t('home.readingPreferences'), style: theme.textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
            context.strings.t('home.readingPreferencesSubtitle'),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: BoxDecoration(
              color: page,
              borderRadius: BorderRadius.circular(NoorRadii.medium),
              border: Border.all(color: noor.gold.withValues(alpha: 0.35)),
            ),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Text(
                _arabicSpecimen,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontFamily: NoorFonts.quran,
                  fontFamilyFallback: const <String>[NoorFonts.quranFallback],
                  fontSize: settings.fontSize,
                  height: 2.1,
                  color: ink,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _homeText(
              context,
              'home.arabicTextSize',
              <String, Object>{'size': settings.fontSize.round()},
            ),
          ),
          Slider(
            value: settings.fontSize,
            min: 18,
            max: 44,
            divisions: 13,
            label: settings.fontSize.round().toString(),
            onChanged: settings.setFontSize,
          ),
          const SizedBox(height: 4),
          Text(context.strings.t('home.readingTheme'), style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: <ButtonSegment<String>>[
              ButtonSegment<String>(
                value: 'night',
                label: Text(context.strings.t('home.night')),
                icon: const Icon(Icons.dark_mode_rounded),
              ),
              ButtonSegment<String>(
                value: 'day',
                label: Text(context.strings.t('home.day')),
                icon: const Icon(Icons.light_mode_rounded),
              ),
            ],
            selected: <String>{settings.readerTheme},
            onSelectionChanged: (values) => settings.setReaderTheme(values.first),
          ),
          const SizedBox(height: 16),
          Text(context.strings.t('home.appTheme'), style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: <ButtonSegment<String>>[
              ButtonSegment<String>(
                value: 'system',
                label: Text(context.strings.t('home.system')),
              ),
              ButtonSegment<String>(
                value: 'light',
                label: Text(context.strings.t('home.light')),
              ),
              ButtonSegment<String>(
                value: 'dark',
                label: Text(context.strings.t('home.dark')),
              ),
            ],
            selected: <String>{settings.themeMode},
            onSelectionChanged: (values) => settings.setThemeMode(values.first),
          ),
          const SizedBox(height: 18),
          GoldRule(width: 140),
          const SizedBox(height: 14),
          Text(
            _homeText(
              context,
              'home.revisionIntervals',
              <String, Object>{'intervals': settings.revisionIntervals.join(', ')},
            ),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

// ── Daily Tajweed quiz ──────────────────────────────────────────────────────

const String _tajweedSeedAsset = 'assets/seed/tajweed_seed.json';

/// One quiz question. Urdu fields are optional: seed questions ship in
/// English only, the built-in bank carries both languages.
class _QuizQuestion {
  const _QuizQuestion({
    required this.id,
    required this.promptEn,
    required this.optionsEn,
    required this.correctIndex,
    required this.feedbackEn,
    this.promptUr = '',
    this.optionsUr = const <String>[],
    this.feedbackUr = '',
  });

  final String id;
  final String promptEn;
  final String promptUr;
  final List<String> optionsEn;
  final List<String> optionsUr;
  final int correctIndex;
  final String feedbackEn;
  final String feedbackUr;

  String prompt(bool urdu) => urdu && promptUr.isNotEmpty ? promptUr : promptEn;

  List<String> options(bool urdu) =>
      urdu && optionsUr.isNotEmpty ? optionsUr : optionsEn;

  String feedback(bool urdu) => urdu && feedbackUr.isNotEmpty ? feedbackUr : feedbackEn;
}

/// Original bilingual questions, used for the Urdu card and mixed into the
/// English rotation so the seed does not repeat too quickly.
const List<_QuizQuestion> _quizBank = <_QuizQuestion>[
  _QuizQuestion(
    id: 'bank_qalqalah_letters',
    promptEn: 'Which letters carry qalqalah?',
    promptUr: 'قلقلہ کون سے حروف میں آتا ہے؟',
    optionsEn: <String>['ق ط ب ج د', 'ي ن م و', 'ء ه ع ح', 'س ش ص ض'],
    optionsUr: <String>['ق ط ب ج د', 'ي ن م و', 'ء ه ع ح', 'س ش ص ض'],
    correctIndex: 0,
    feedbackEn:
        'Qalqalah echoes on ق ط ب ج د when they are quiet, especially at a stop.',
    feedbackUr: 'قلقلہ ق ط ب ج د پر ہوتا ہے جب وہ ساکن ہوں، خاص طور پر وقف کے وقت۔',
  ),
  _QuizQuestion(
    id: 'bank_ghunnah_place',
    promptEn: 'Where is ghunnah produced?',
    promptUr: 'غنہ کہاں سے نکلتا ہے؟',
    optionsEn: <String>[
      'In the throat',
      'As a nasal resonance',
      'On the lips',
      'By stretching every vowel',
    ],
    optionsUr: <String>[
      'گلے سے',
      'ناک کی گونج کے طور پر',
      'ہونٹوں سے',
      'ہر حرف کو کھینچ کر',
    ],
    correctIndex: 1,
    feedbackEn:
        'Ghunnah is a nasal sound, held about two counts on ن or م with a shaddah.',
    feedbackUr: 'غنہ ناک کی گونج ہے، ن یا م پر شدہ کے ساتھ تقریباً دو حرکات تک رکا جاتا ہے۔',
  ),
  _QuizQuestion(
    id: 'bank_idgham_ghunnah',
    promptEn: 'A quiet noon or tanween merges into which letters with ghunnah?',
    promptUr: 'خاموش نون یا تنوین کون سے حروف میں غنہ کے ساتھ مل جاتی ہے؟',
    optionsEn: <String>['ي ن م و', 'ل ر', 'ق ط ب ج', 'ء ه ع ح'],
    optionsUr: <String>['ي ن م و', 'ل ر', 'ق ط ب ج', 'ء ه ع ح'],
    correctIndex: 0,
    feedbackEn:
        'Idgham with ghunnah happens before ي ن م و, remembered by the phrase yanmuwā.',
    feedbackUr: 'ادغام بغنة ي ن م و سے پہلے ہوتا ہے، جسے ’ینمو‘ کے لفظ سے یاد رکھا جاتا ہے۔',
  ),
  _QuizQuestion(
    id: 'bank_iqlab',
    promptEn: 'What happens to a noon sakinah before ب?',
    promptUr: 'ب سے پہلے ساکن نون کا کیا ہوتا ہے؟',
    optionsEn: <String>[
      'It becomes a clear n',
      'It turns into a meem sound with ghunnah',
      'It is stretched six counts',
      'It becomes qalqalah',
    ],
    optionsUr: <String>[
      'وہ صاف ن بن جاتی ہے',
      'وہ غنہ کے ساتھ میم کی آواز بن جاتی ہے',
      'اسے چھ حرکات کھینچا جاتا ہے',
      'وہ قلقلہ بن جاتی ہے',
    ],
    correctIndex: 1,
    feedbackEn:
        'Iqlab: the noon turns into a light meem before ب, with two counts of ghunnah.',
    feedbackUr: 'اقلاب: نون ب سے پہلے ہلکی میم بن جاتی ہے، دو حرکات غنہ کے ساتھ۔',
  ),
  _QuizQuestion(
    id: 'bank_izhar_letters',
    promptEn: 'Which letters call for izhar (a clear noon)?',
    promptUr: 'کون سے حروف پر نون صاف ادا کی جاتی ہے (اظہار)؟',
    optionsEn: <String>['ء ه ع ح غ خ', 'ي ن م و', 'ل ر', 'ب م'],
    optionsUr: <String>['ء ه ع ح غ خ', 'ي ن م و', 'ل ر', 'ب م'],
    correctIndex: 0,
    feedbackEn:
        'Izhar is clear pronunciation before the throat letters ء ه ع ح غ خ.',
    feedbackUr: 'اظہار حلق کے حروف ء ه ع ح غ خ سے پہلے ہوتا ہے۔',
  ),
  _QuizQuestion(
    id: 'bank_madd_tabee',
    promptEn: 'How long is a natural madd held?',
    promptUr: 'مد طبعی کتنی دیر کھینچی جاتی ہے؟',
    optionsEn: <String>['One count', 'Two counts', 'Four counts', 'Six counts'],
    optionsUr: <String>['ایک حرکت', 'دو حرکات', 'چار حرکات', 'چھ حرکات'],
    correctIndex: 1,
    feedbackEn: 'A natural madd is held for about two counts.',
    feedbackUr: 'مد طبعی تقریباً دو حرکات تک کھینچی جاتی ہے۔',
  ),
  _QuizQuestion(
    id: 'bank_madd_lazim',
    promptEn: 'Which madd is held for six counts?',
    promptUr: 'کون سا مد چھ حرکات تک کھینچا جاتا ہے؟',
    optionsEn: <String>["Madd tabee'i", 'Madd lazim', 'Madd jaiz munfasil', "Madd 'iwad"],
    optionsUr: <String>['مد طبعی', 'مد لازم', 'مد جائز منفصل', 'مد عوض'],
    correctIndex: 1,
    feedbackEn: 'Madd lazim is obligatory and held for six counts.',
    feedbackUr: 'مد لازم لازم ہے اور چھ حرکات تک کھینچا جاتا ہے۔',
  ),
  _QuizQuestion(
    id: 'bank_hamzat_wasl',
    promptEn: 'How is hamzat al-wasl read when joining words?',
    promptUr: 'الفاظ جوڑتے وقت ہمزۃ الوصل کیسے پڑھی جاتی ہے؟',
    optionsEn: <String>[
      'Pronounced loudly',
      'Skipped, connecting the words',
      'Stretched two counts',
      'Turned into qalqalah',
    ],
    optionsUr: <String>[
      'بہت زور سے',
      'چھوڑ دی جاتی ہے اور الفاظ مل جاتے ہیں',
      'دو حرکات کھینچی جاتی ہے',
      'قلقلہ میں بدل جاتی ہے',
    ],
    correctIndex: 1,
    feedbackEn: 'It is pronounced only when starting; when joining, it is dropped.',
    feedbackUr: 'یہ صرف شروع کرتے وقت پڑھی جاتی ہے؛ ملاتے وقت حذف ہو جاتی ہے۔',
  ),
  _QuizQuestion(
    id: 'bank_lam_shamsiyyah',
    promptEn: 'What happens to the lam in “الشمس”?',
    promptUr: '’الشمس‘ میں لام کا کیا ہوتا ہے؟',
    optionsEn: <String>[
      'It is pronounced clearly',
      'It merges into the solar letter',
      'It is stretched',
      'It becomes a meem',
    ],
    optionsUr: <String>[
      'وہ صاف ادا ہوتا ہے',
      'وہ شمسی حرف میں مل جاتا ہے',
      'اسے کھینچا جاتا ہے',
      'وہ میم بن جاتا ہے',
    ],
    correctIndex: 1,
    feedbackEn:
        'The lam of a solar word is not pronounced separately; it merges into the solar letter.',
    feedbackUr: 'شمسی لام الگ ادا نہیں ہوتا، وہ اگلے شمسی حرف میں مل جاتا ہے۔',
  ),
  _QuizQuestion(
    id: 'bank_qalqalah_strength',
    promptEn: 'When is qalqalah strongest?',
    promptUr: 'قلقلہ سب سے زیادہ کب ظاہر ہوتا ہے؟',
    optionsEn: <String>[
      'When it occurs mid-word',
      'When stopping on the final letter',
      'On a long vowel',
      'Before a hamzah',
    ],
    optionsUr: <String>[
      'جب وہ لفظ کے بیچ ہو',
      'جب آخری حرف پر وقف کیا جائے',
      'لمبے حرفِ علت پر',
      'ہمزہ سے پہلے',
    ],
    correctIndex: 1,
    feedbackEn:
        'Stopping on a qalqalah letter gives the stronger echo (kubra); mid-word it is lighter (sughra).',
    feedbackUr: 'قلقلہ کے حرف پر وقف کرنے سے زور دار گونج ہوتی ہے (کبریٰ)، لفظ کے بیچ ہلکی (صغریٰ)۔',
  ),
];

/// Reads the Tajweed seed asset and flattens its per-rule questions.
Future<List<_QuizQuestion>> _loadSeedQuizQuestions() async {
  final raw = await rootBundle.loadString(_tajweedSeedAsset);
  final decoded = jsonDecode(raw) as Map<String, dynamic>;
  final questions = <_QuizQuestion>[];
  for (final rule in decoded['rules'] as List<dynamic>? ?? const <dynamic>[]) {
    final ruleMap = Map<String, dynamic>.from(rule as Map);
    for (final item in ruleMap['questions'] as List<dynamic>? ?? const <dynamic>[]) {
      final question = Map<String, dynamic>.from(item as Map);
      final options = List<String>.from(question['options'] as List<dynamic>? ?? const <dynamic>[]);
      final correctIndex = (question['correctIndex'] as num?)?.toInt() ?? 0;
      if (options.length < 2 || correctIndex < 0 || correctIndex >= options.length) continue;
      questions.add(
        _QuizQuestion(
          id: question['id'] as String? ?? 'seed_${questions.length}',
          promptEn: question['prompt'] as String? ?? '',
          optionsEn: options,
          correctIndex: correctIndex,
          feedbackEn: question['feedback'] as String? ?? '',
        ),
      );
    }
  }
  return questions;
}

enum _QuizOptionState { idle, correct, wrong }

/// One Tajweed question per day, chosen deterministically by day of year.
///
/// The answer is persisted in [SharedPreferences] under a date key, so the
/// card stays answered after a restart and resets the next day.
class _DailyQuizCard extends StatefulWidget {
  const _DailyQuizCard();

  @override
  State<_DailyQuizCard> createState() => _DailyQuizCardState();
}

class _DailyQuizCardState extends State<_DailyQuizCard> {
  List<_QuizQuestion> _seed = const <_QuizQuestion>[];
  SharedPreferences? _prefs;
  String? _saved;
  String? _savedKey;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var seed = <_QuizQuestion>[];
    try {
      seed = await _loadSeedQuizQuestions();
    } on Object {
      seed = <_QuizQuestion>[];
    }
    SharedPreferences? prefs;
    String? saved;
    try {
      prefs = await SharedPreferences.getInstance();
      saved = prefs.getString(_todayKey);
    } on Object {
      prefs = null;
    }
    if (!mounted) return;
    setState(() {
      _seed = seed;
      _prefs = prefs;
      _saved = saved;
      _savedKey = prefs == null ? null : _todayKey;
      _loading = false;
    });
  }

  static String get _todayKey {
    final now = DateTime.now();
    return 'noor_daily_quiz_${now.year}_${now.month}_${now.day}';
  }

  List<_QuizQuestion> _questions(bool urdu) => urdu
      ? _quizBank
      : <_QuizQuestion>[..._seed, ..._quizBank];

  _QuizQuestion _questionFor(List<_QuizQuestion> questions) {
    final now = DateTime.now();
    final dayOfYear =
        DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(now.year)).inDays;
    return questions[dayOfYear % questions.length];
  }

  /// The saved answer for [question], or null when it is still unanswered.
  int? _selectedFor(_QuizQuestion question) {
    if (_savedKey != _todayKey) return null;
    final saved = _saved;
    if (saved == null) return null;
    final parts = saved.split('#');
    if (parts.length != 2 || parts[0] != question.id) return null;
    return int.tryParse(parts[1]);
  }

  Future<void> _answer(_QuizQuestion question, int index) async {
    if (_selectedFor(question) != null) return;
    final key = _todayKey;
    final value = '${question.id}#$index';
    setState(() {
      _savedKey = key;
      _saved = value;
    });
    await _prefs?.setString(key, value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final urdu = context.strings.isUrdu;
    if (_loading) {
      return SoftCard(
        padding: const EdgeInsetsDirectional.fromSTEB(18, 16, 18, 16),
        child: Row(
          children: <Widget>[
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                context.strings.t('home.dailyQuizLoading'),
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      );
    }
    final questions = _questions(urdu);
    if (questions.isEmpty) return const SizedBox.shrink();
    final question = _questionFor(questions);
    final selected = _selectedFor(question);
    final answered = selected != null;
    final correct = answered && selected == question.correctIndex;
    final options = question.options(urdu);
    final letters = urdu
        ? const <String>['ا', 'ب', 'ج', 'د']
        : const <String>['A', 'B', 'C', 'D'];
    return SoftCard(
      padding: const EdgeInsetsDirectional.fromSTEB(18, 16, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              NoorIcon(NoorGlyph.tajweed, size: 18, color: noor.goldInk),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.strings.t('home.dailyQuiz'),
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (answered)
                Icon(
                  correct ? Icons.check_circle_rounded : Icons.cancel_rounded,
                  size: 18,
                  color: correct ? noor.accent : theme.colorScheme.error,
                ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            context.strings.t('home.dailyQuizSubtitle'),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          Text(question.prompt(urdu), style: theme.textTheme.titleSmall),
          const SizedBox(height: 10),
          for (var i = 0; i < options.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: 8),
            _QuizOption(
              letter: i < letters.length ? letters[i] : '${i + 1}',
              label: options[i],
              state: !answered
                  ? _QuizOptionState.idle
                  : i == question.correctIndex
                      ? _QuizOptionState.correct
                      : i == selected
                          ? _QuizOptionState.wrong
                          : _QuizOptionState.idle,
              onTap: answered ? null : () => _answer(question, i),
            ),
          ],
          if (answered) ...<Widget>[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  correct ? Icons.check_circle_rounded : Icons.cancel_rounded,
                  size: 18,
                  color: correct ? noor.accent : theme.colorScheme.error,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    correct
                        ? context.strings.t('home.dailyQuizCorrect')
                        : context.strings.t('home.dailyQuizWrong'),
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: correct ? noor.accent : theme.colorScheme.error,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(question.feedback(urdu), style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            Text(
              context.strings.t('home.dailyQuizDone'),
              style: theme.textTheme.labelSmall,
            ),
          ],
        ],
      ),
    );
  }
}

class _QuizOption extends StatelessWidget {
  const _QuizOption({
    required this.letter,
    required this.label,
    required this.state,
    required this.onTap,
  });

  final String letter;
  final String label;
  final _QuizOptionState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final (Color border, Color background) = switch (state) {
      _QuizOptionState.correct => (
          noor.accent,
          noor.accent.withValues(alpha: 0.12),
        ),
      _QuizOptionState.wrong => (
          theme.colorScheme.error,
          theme.colorScheme.error.withValues(alpha: 0.10),
        ),
      _QuizOptionState.idle => (
          theme.colorScheme.outline.withValues(alpha: 0.7),
          Colors.transparent,
        ),
    };
    return InkWell(
      borderRadius: BorderRadius.circular(NoorRadii.medium),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(NoorRadii.medium),
          border: Border.all(color: border),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: border),
              ),
              child: Text(
                letter,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
            if (state == _QuizOptionState.correct)
              Icon(Icons.check_rounded, size: 18, color: noor.accent),
            if (state == _QuizOptionState.wrong)
              Icon(Icons.close_rounded, size: 18, color: theme.colorScheme.error),
          ],
        ),
      ),
    );
  }
}

// ── Reading plans entry ─────────────────────────────────────────────────────

/// Entry point to the thematic reading plans from the home screen.
class _ReadingPlansCard extends StatelessWidget {
  const _ReadingPlansCard({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      onTap: onOpen,
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 14),
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.colorScheme.primaryContainer.withValues(alpha: noor.isDark ? 0.5 : 0.8),
            ),
            child: Center(
              child: NoorIcon(
                NoorGlyph.rehal,
                size: 20,
                color: noor.isDark ? noor.accent : NoorColors.emeraldDeep,
                strokeWidth: 1.6,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(context.strings.t('home.readingPlans'), style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  context.strings.t('home.readingPlansSubtitle'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: theme.colorScheme.onSurfaceVariant),
        ],
      ),
    );
  }
}
