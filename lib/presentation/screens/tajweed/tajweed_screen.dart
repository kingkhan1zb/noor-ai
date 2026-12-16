import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../data/models/quran_models.dart';
import '../../../domain/services/tajweed_annotation_parser.dart';
import '../../../state/study_controller.dart';
import '../../../core/l10n/learning_strings.dart';
import '../../../core/l10n/tajweed_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../core/theme/noor_motion.dart';
import '../media/recitations_screen.dart';
import '../learning/lesson_list_screen.dart';
import '../../widgets/disclaimer_banner.dart';
import '../../widgets/noor_ornaments.dart';
import '../../widgets/tajweed_text.dart';
import 'tajweed_lesson_screen.dart';

class TajweedScreen extends StatelessWidget {
  const TajweedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final study = context.watch<StudyController>();
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final rules = study.quran.tajweedRules;
    final sample = study.quran.tajweedSample('1:1');
    final sampleRules = sample == null
        ? const <TajweedRule>[]
        : const TajweedAnnotationParser()
            .parse(sample.annotatedText, rules)
            .where((s) => s.ruleId.isNotEmpty)
            .map((s) => rules.firstWhere((r) => r.id == s.ruleId))
            .toSet()
            .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tajweed('tajweed.title')),
        actions: <Widget>[
          IconButton(
            tooltip: context.tajweed('tajweed.myRecitations'),
            icon: const NoorIcon(NoorGlyph.microphone, size: 22),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const RecitationsScreen(),
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: !study.quranLoaded && study.error == null
          ? const Center(child: CircularProgressIndicator())
          : NoorPage(
              scrollable: true,
              maxWidth: 780,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  NoorFadeRise(
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: theme.colorScheme.primaryContainer.withValues(alpha: noor.isDark ? 0.5 : 0.85),
                          ),
                          child: Center(
                            child: NoorIcon(
                              NoorGlyph.tajweed,
                              size: 25,
                              color: noor.isDark ? noor.accent : NoorColors.emeraldDeep,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                context.tajweed('tajweed.readWithTajweed'),
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontFamily: NoorFonts.heading,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                context.tajweed('tajweed.readWithTajweedSubtitle'),
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (sample != null) ...<Widget>[
                    NoorFadeRise(
                      delay: const Duration(milliseconds: 60),
                      child: SoftCard(
                        padding: const EdgeInsetsDirectional.fromSTEB(20, 18, 20, 18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                NoorIcon(NoorGlyph.star8, size: 18, color: noor.goldInk),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    context.tajweed('tajweed.colourLegendSample', <String, String>{
                                      'ref': sample.ref,
                                    }),
                                    style: theme.textTheme.titleMedium,
                                  ),
                                ),
                                NoorBadge(label: context.tajweed('tajweed.verified')),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(NoorRadii.medium),
                                border: Border.all(color: noor.gold.withValues(alpha: 0.18)),
                              ),
                              child: TajweedText(
                                annotatedText: sample.annotatedText,
                                rules: rules,
                                fontSize: 30,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: sampleRules.map((rule) {
                                return _LegendChip(rule: rule);
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                  NoorFadeRise(
                    delay: const Duration(milliseconds: 100),
                    child: SectionHeader(
                      title: context.tajweed('tajweed.ruleByRuleLessons'),
                      subtitle: context.tajweed('tajweed.ruleByRuleLessonsSubtitle'),
                      arabic: 'التجويد',
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...rules.asMap().entries.map((entry) {
                    final rule = entry.value;
                    final progress = study.progressForRule(rule.id);
                    final accuracy = progress == null ? 0.0 : progress.accuracy;
                    return NoorFadeRise(
                      delay: Duration(milliseconds: 120 + entry.key.clamp(0, 6).toInt() * 30),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: SoftCard(
                          padding: const EdgeInsets.all(16),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => TajweedLessonScreen(rule: rule),
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              _RuleSwatch(hex: rule.color),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: Text(rule.title, style: theme.textTheme.titleSmall),
                                        ),
                                        if (progress != null)
                                          Text(
                                            '${(accuracy * 100).round()}%',
                                            style: theme.textTheme.labelSmall?.copyWith(
                                              color: noor.goldInk,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      progress == null
                                          ? '${rule.summary} · ${context.tajweed('tajweed.notStarted')}'
                                          : '${rule.summary} · ${context.tajweed('tajweed.answersCount', <String, String>{
                                              'count': '${progress.attempts}',
                                            })}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall,
                                    ),
                                    if (progress != null) ...<Widget>[
                                      const SizedBox(height: 8),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(4),
                                        child: LinearProgressIndicator(
                                          value: accuracy,
                                          minHeight: 4,
                                          backgroundColor:
                                              theme.colorScheme.outline.withValues(alpha: 0.25),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                Directionality.of(context) == TextDirection.rtl
                                    ? Icons.chevron_left_rounded
                                    : Icons.chevron_right_rounded,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 6),
                  NoorFadeRise(
                    delay: const Duration(milliseconds: 220),
                    child: SoftCard(
                      padding: const EdgeInsets.all(16),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const LessonListScreen(),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: noor.gold.withValues(alpha: 0.12),
                              border: Border.all(color: noor.gold.withValues(alpha: 0.35)),
                            ),
                            child: Center(
                              child: NoorIcon(NoorGlyph.book, size: 22, color: noor.goldInk),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  context.learning('learning.title'),
                                  style: theme.textTheme.titleSmall,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  context.learning('learning.subtitle'),
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            Directionality.of(context) == TextDirection.rtl
                                ? Icons.chevron_left_rounded
                                : Icons.chevron_right_rounded,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const DisclaimerBanner(compact: true),
                ],
              ),
            ),
    );
  }
}

class _LegendChip extends StatelessWidget {
  const _LegendChip({required this.rule});

  final TajweedRule rule;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(NoorRadii.pill),
        border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.7)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: _colorFromHex(rule.color),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(rule.title, style: theme.textTheme.labelSmall?.copyWith(fontSize: 11)),
        ],
      ),
    );
  }
}

class _RuleSwatch extends StatelessWidget {
  const _RuleSwatch({required this.hex});

  final String hex;

  @override
  Widget build(BuildContext context) {
    final color = _colorFromHex(hex);
    return SizedBox(
      width: 40,
      height: 48,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.18),
              border: Border.all(color: color.withValues(alpha: 0.5)),
            ),
          ),
          Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

Color _colorFromHex(String hex) {
  final cleaned = hex.replaceFirst('#', '');
  return Color(int.parse('FF$cleaned', radix: 16));
}
