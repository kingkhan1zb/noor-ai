import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/date_utils.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/noor_icons.dart';
import '../../core/theme/noor_motion.dart';
import '../../data/models/user_models.dart';
import '../../state/ai_controller.dart';
import '../../state/auth_controller.dart';
import '../../state/settings_controller.dart';
import '../../state/study_controller.dart';
import '../widgets/avatar_button.dart';
import '../widgets/disclaimer_banner.dart';
import '../widgets/noor_ornaments.dart';
import 'ai/companion_screen.dart';
import 'hifz/hifz_screen.dart';
import 'media/recitations_screen.dart';
import 'reading/reader_screen.dart';
import 'tajweed/tajweed_screen.dart';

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
            tooltip: 'Reading settings',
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
                      label: 'Day streak',
                      value: '${study.streak}',
                      progress: (study.streak / 21).clamp(0.0, 1.0).toDouble(),
                      accent: noor.gold,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MetricCard(
                      glyph: NoorGlyph.medallion,
                      label: 'Due revisions',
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
            NoorFadeRise(
              delay: const Duration(milliseconds: 150),
              child: SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SectionHeader(
                      title: 'Today’s reminders',
                      trailing: due.isEmpty
                          ? null
                          : NoorBadge(label: '${due.length} due', glyph: NoorGlyph.hifz, tint: noor.accent),
                    ),
                    const SizedBox(height: 12),
                    if (due.isEmpty)
                      Text(
                        'Nothing due right now. Read a short passage or add a new Hifz plan.',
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
                        Expanded(child: Text('Study companion', style: theme.textTheme.titleMedium)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      ai.selected?.summary ??
                          'Generate a short daily plan based on your actual reading and revision progress.',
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
                        label: Text(ai.selected == null ? 'Open companion' : 'View plan'),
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
                  const SectionHeader(title: 'Quick actions', subtitle: 'Everything, one quiet tap away.'),
                  const SizedBox(height: 12),
                  _QuickActionPair(
                    left: _QuickAction(
                      glyph: NoorGlyph.tajweed,
                      label: 'Tajweed lessons',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const TajweedScreen()),
                      ),
                    ),
                    right: _QuickAction(
                      glyph: NoorGlyph.hifz,
                      label: 'Hifz plans',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const HifzScreen()),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _QuickActionPair(
                    left: _QuickAction(
                      glyph: NoorGlyph.headphones,
                      label: 'My recitations',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const RecitationsScreen()),
                      ),
                    ),
                    right: _QuickAction(
                      glyph: NoorGlyph.book,
                      label: themeModeChipLabel(settings.themeMode),
                      onTap: () => _openSettings(context),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const DisclaimerBanner(compact: true),
          ],
        ),
      ),
    );
  }

  String themeModeChipLabel(String mode) => switch (mode) {
        'light' => 'Day theme',
        'dark' => 'Night theme',
        _ => 'System theme',
      };

  void _openSettings(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => const _ReadingSettingsSheet(),
    );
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
        ? 'A quiet morning with the Qur’an.'
        : hour < 17
            ? 'A calm afternoon with the Qur’an.'
            : 'A peaceful evening with the Qur’an.';
    // The hero sky changes with the time of day, so the text colours are
    // derived from the sky itself instead of the app theme: always AA+.
    final sky = NoorSky.forContext(context);
    final skyLuminance = sky.colors.first.computeLuminance();
    final onSky = skyLuminance < 0.45 ? NoorColors.moonText : NoorColors.ink;
    final onSkyMuted = onSky.withValues(alpha: 0.82);
    final nameColor = skyLuminance < 0.45 ? NoorColors.moonText : NoorColors.emeraldDeep;
    return ClipRRect(
      borderRadius: BorderRadius.circular(NoorRadii.large),
      child: Stack(
        children: <Widget>[
          Positioned(
            top: -36,
            left: 0,
            right: 0,
            bottom: 0,
            child: _ParallaxScene(),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 190),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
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
                              'Assalamu alaikum,',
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
                        const NoorBadge(label: 'Demo · offline', glyph: NoorGlyph.dome),
                      NoorBadge(
                        label: 'Read · Revise · Remember',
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
                  Expanded(child: Text('Continue reading', style: theme.textTheme.titleMedium)),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                lastRead == null
                    ? 'Start anywhere in the verified text.'
                    : '${lastSurahName ?? 'Surah ${lastRead!.surahNumber}'} · verse ${lastRead!.verseNumber} · ${formatShortDate(lastRead!.updatedAt)}',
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
                      ? 'Start reading'
                      : 'Resume at ${lastRead!.surahNumber}:${lastRead!.verseNumber}'),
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
                  Text('Surah $surahNumber · verse $verseNumber', style: theme.textTheme.titleSmall),
                  Text(
                    needsReview ? 'Needs review' : 'Due for recall',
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
          Text('Reading preferences', style: theme.textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
            'Type size and page mood for the Qur’an reader.',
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
          Text('Arabic text size: ${settings.fontSize.round()}'),
          Slider(
            value: settings.fontSize,
            min: 18,
            max: 44,
            divisions: 13,
            label: settings.fontSize.round().toString(),
            onChanged: settings.setFontSize,
          ),
          const SizedBox(height: 4),
          Text('Reading theme', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const <ButtonSegment<String>>[
              ButtonSegment<String>(
                value: 'night',
                label: Text('Night'),
                icon: Icon(Icons.dark_mode_rounded),
              ),
              ButtonSegment<String>(
                value: 'day',
                label: Text('Day'),
                icon: Icon(Icons.light_mode_rounded),
              ),
            ],
            selected: <String>{settings.readerTheme},
            onSelectionChanged: (values) => settings.setReaderTheme(values.first),
          ),
          const SizedBox(height: 16),
          Text('App theme', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const <ButtonSegment<String>>[
              ButtonSegment<String>(value: 'system', label: Text('System')),
              ButtonSegment<String>(value: 'light', label: Text('Light')),
              ButtonSegment<String>(value: 'dark', label: Text('Dark')),
            ],
            selected: <String>{settings.themeMode},
            onSelectionChanged: (values) => settings.setThemeMode(values.first),
          ),
          const SizedBox(height: 18),
          GoldRule(width: 140),
          const SizedBox(height: 14),
          Text(
            'Revision intervals (days): ${settings.revisionIntervals.join(', ')}',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
