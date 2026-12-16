import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/l10n/home_strings.dart';
import '../../../core/l10n/noor_l10n.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../core/theme/noor_motion.dart';
import '../../../state/study_controller.dart';
import '../../widgets/noor_ornaments.dart';
import 'achievement_progress.dart';
import 'achievement_rules.dart';
import 'achievement_store.dart';

/// English/Urdu lookup key for a badge title.
String achievementNameKey(String id) => 'home.badge.$id.name';

/// English/Urdu lookup key for a badge description.
String achievementDescriptionKey(String id) => 'home.badge.$id.description';

/// The Noor glyph that illustrates a badge. Unknown ids (older persisted
/// data) fall back to the eight-point star.
NoorGlyph achievementGlyph(String id) => switch (id) {
      'first_bookmark' => NoorGlyph.bookmark,
      'first_hifz_plan' => NoorGlyph.hifz,
      'first_memorized' => NoorGlyph.rehal,
      'streak_3' || 'streak_7' || 'streak_30' => NoorGlyph.lantern,
      'verses_50' || 'verses_100' || 'verses_500' => NoorGlyph.book,
      'khatm_25' || 'khatm_50' || 'khatm_75' || 'khatm_100' => NoorGlyph.medallion,
      'quiz_10' => NoorGlyph.tajweed,
      _ => NoorGlyph.star8,
    };

/// A Noor-themed badge medallion: a gold star medallion when earned, a muted
/// outlined one with a small lock when still locked.
class AchievementMedallion extends StatelessWidget {
  const AchievementMedallion({
    super.key,
    required this.glyph,
    required this.earned,
    this.size = 58,
  });

  final NoorGlyph glyph;
  final bool earned;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final outline = theme.colorScheme.outline;
    final ink = earned
        ? (noor.isDark ? NoorColors.goldLight : NoorColors.goldInk)
        : theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.6);

    final medallion = SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: earned
                    ? <Color>[
                        noor.gold.withValues(alpha: noor.isDark ? 0.30 : 0.22),
                        noor.gold.withValues(alpha: 0.04),
                      ]
                    : <Color>[
                        outline.withValues(alpha: 0.10),
                        outline.withValues(alpha: 0.02),
                      ],
              ),
              border: Border.all(
                color: earned ? noor.gold.withValues(alpha: 0.65) : outline.withValues(alpha: 0.45),
                width: 1.2,
              ),
            ),
          ),
          Container(
            width: size * 0.70,
            height: size * 0.70,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: ink.withValues(alpha: 0.32), width: 0.8),
            ),
          ),
          NoorIcon(glyph, size: size * 0.38, color: ink, strokeWidth: 1.5),
          if (!earned)
            PositionedDirectional(
              bottom: 0,
              end: 0,
              child: Container(
                padding: EdgeInsets.all(size * 0.045),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: theme.colorScheme.surface,
                  border: Border.all(color: outline.withValues(alpha: 0.5)),
                ),
                child: Icon(
                  Icons.lock_rounded,
                  size: size * 0.17,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );

    if (earned) {
      return Semantics(
        label: context.strings.t('home.earned'),
        child: NoorBreathing(minScale: 0.99, maxScale: 1.01, child: medallion),
      );
    }
    return Semantics(label: context.strings.t('home.locked'), child: medallion);
  }
}

/// A compact row of earned medallions used on the home entry card.
class AchievementMedallionRow extends StatelessWidget {
  const AchievementMedallionRow({
    super.key,
    required this.earnedIds,
    this.max = 5,
    this.size = 34,
  });

  final Set<String> earnedIds;
  final int max;
  final double size;

  @override
  Widget build(BuildContext context) {
    final earned = <String>[
      for (final achievement in achievementCatalog)
        if (earnedIds.contains(achievement.id)) achievement.id,
    ];
    final shown = earned.take(max).toList(growable: false);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (var i = 0; i < shown.length; i++)
          Padding(
            padding: EdgeInsetsDirectional.only(end: i == shown.length - 1 ? 0 : 6),
            child: AchievementMedallion(
              glyph: achievementGlyph(shown[i]),
              earned: true,
              size: size,
            ),
          ),
      ],
    );
  }
}

/// The achievements screen: every badge in the catalog, earned or locked.
class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  Set<String> _stored = const <String>{};

  @override
  void initState() {
    super.initState();
    _loadStored();
  }

  Future<void> _loadStored() async {
    try {
      final store = await AchievementStore.load();
      if (!mounted) return;
      setState(() => _stored = store.earned);
    } on Object {
      // Preferences are unavailable in some hosts: the live stats still work.
    }
  }

  @override
  Widget build(BuildContext context) {
    final study = context.watch<StudyController>();
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final strings = context.strings;
    final stats = achievementStatsFor(study);
    final live = earnedAchievementIds(stats);
    final earned = <String>{...live, ..._stored};
    final total = achievementCatalog.length;
    final progress = total == 0 ? 0.0 : earned.length / total;

    return Scaffold(
      appBar: AppBar(title: Text(strings.t('home.achievements'))),
      body: NoorPage(
        scrollable: true,
        maxWidth: 760,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SoftCard(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
              child: Row(
                children: <Widget>[
                  NoorProgressRing(
                    value: progress,
                    size: 72,
                    strokeWidth: 6,
                    color: noor.gold,
                    semanticLabel: strings.home('home.badgesOfTotal', <String, Object>{
                      'earned': earned.length,
                      'total': total,
                    }),
                    child: NoorIcon(NoorGlyph.medallion, size: 26, color: noor.goldInk),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          strings.t('home.achievements'),
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          strings.home('home.badgesOfTotal', <String, Object>{
                            'earned': earned.length,
                            'total': total,
                          }),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          strings.t('home.achievementsSubtitle'),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (earned.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  strings.t('home.noBadgesYet'),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth.isFinite ? constraints.maxWidth : 360.0;
                final columns = width >= 720 ? 3 : 2;
                final tile = (width - 12 * (columns - 1)) / columns;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: <Widget>[
                    for (final achievement in achievementCatalog)
                      SizedBox(
                        width: tile,
                        child: _BadgeTile(
                          achievement: achievement,
                          stats: stats,
                          earned: earned.contains(achievement.id),
                          width: tile,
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

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({
    required this.achievement,
    required this.stats,
    required this.earned,
    required this.width,
  });

  final AchievementDefinition achievement;
  final AchievementStats stats;
  final bool earned;

  /// Width of the tile, used to pick the compact medallion size.
  final double width;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final strings = context.strings;
    final value = achievement.value(stats);
    final shown = value.clamp(0, achievement.target);
    final showDescription = width >= 230;
    return SoftCard(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 14, 12, 12),
      borderColor: earned ? noor.gold.withValues(alpha: 0.45) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          AchievementMedallion(
            glyph: achievementGlyph(achievement.id),
            earned: earned,
            size: showDescription ? 56 : 48,
          ),
          const SizedBox(height: 8),
          Text(
            strings.t(achievementNameKey(achievement.id)),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              color: earned ? null : theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (showDescription) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              strings.t(achievementDescriptionKey(achievement.id)),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(NoorRadii.pill),
            child: LinearProgressIndicator(
              value: achievement.progress(stats),
              minHeight: 4,
              backgroundColor: theme.colorScheme.outline.withValues(alpha: 0.16),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            earned
                ? strings.t('home.earned')
                : strings.home('home.badgeProgress', <String, Object>{
                    'value': shown,
                    'target': achievement.target,
                  }),
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}
