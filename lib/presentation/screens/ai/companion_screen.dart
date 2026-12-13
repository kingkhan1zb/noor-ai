import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../core/theme/noor_motion.dart';
import '../../../data/models/user_models.dart';
import '../../../state/ai_controller.dart';
import '../../../state/study_controller.dart';
import '../reading/reader_screen.dart';
import '../tajweed/tajweed_screen.dart';
import '../../widgets/disclaimer_banner.dart';
import '../../widgets/noor_ornaments.dart';

class CompanionScreen extends StatefulWidget {
  const CompanionScreen({super.key});

  @override
  State<CompanionScreen> createState() => _CompanionScreenState();
}

class _CompanionScreenState extends State<CompanionScreen> {
  final _request = TextEditingController();

  @override
  void dispose() {
    _request.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ai = context.watch<AiController>();
    final study = context.watch<StudyController>();
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final plan = ai.selected;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Study companion'),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 18),
            child: NoorIcon(NoorGlyph.noor, size: 22, color: noor.goldInk),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 8, 20, 6),
            child: DisclaimerBanner(),
          ),
          Expanded(
            child: NoorPage(
              scrollable: true,
              maxWidth: 760,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const _IntroBubble(),
                  const SizedBox(height: 16),
                  SoftCard(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            const NoorAvatar(size: 30),
                            const SizedBox(width: 10),
                            Text('Ask for a study plan', style: theme.textTheme.titleMedium),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _request,
                          maxLines: 3,
                          maxLength: 240,
                          decoration: const InputDecoration(
                            hintText: 'e.g. Help me review my due verses in 20 minutes',
                            prefixIcon: Icon(Icons.edit_note_rounded),
                          ),
                        ),
                        const SizedBox(height: 4),
                        FilledButton.icon(
                          onPressed: ai.busy
                              ? null
                              : () {
                                  FocusScope.of(context).unfocus();
                                  ai.generatePlan(_request.text);
                                },
                          icon: const NoorIcon(NoorGlyph.noor, size: 18),
                          label: Text(ai.busy ? 'Generating…' : 'Generate daily plan'),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: <Widget>[
                            Icon(Icons.cloud_off_rounded, size: 14, color: theme.colorScheme.onSurfaceVariant),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(ai.configurationSummary, style: theme.textTheme.bodySmall),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (ai.notice != null) ...<Widget>[
                    const SizedBox(height: 12),
                    _NoticeBubble(text: ai.notice!, tint: noor.goldInk),
                  ],
                  if (ai.fallbackReason != null && ai.selected?.source != 'llm') ...<Widget>[
                    const SizedBox(height: 6),
                    Text('Fallback: ${ai.fallbackReason}', style: theme.textTheme.bodySmall),
                  ],
                  if (ai.busy) ...<Widget>[
                    const SizedBox(height: 14),
                    const _TypingBubble(),
                  ],
                  const SizedBox(height: 16),
                  AnimatedSize(
                    duration: noorReduceMotion(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 420),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: plan == null
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: NoorFadeRise(
                              key: ValueKey<String>(plan.id),
                              child: _PlanCard(plan: plan, study: study),
                            ),
                          ),
                  ),
                  const SizedBox(height: 16),
                  const SectionHeader(
                    title: 'Recent plans',
                    subtitle: 'Cached for offline use',
                  ),
                  const SizedBox(height: 12),
                  if (ai.plans.isEmpty)
                    SoftCard(
                      child: Row(
                        children: <Widget>[
                          NoorIcon(NoorGlyph.book, size: 26, color: noor.goldInk),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'No generated plans yet. Your plans are cached for offline use.',
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...ai.plans.take(6).map(
                          (saved) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: SoftCard(
                              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                              onTap: () => ai.selectPlan(saved),
                              child: Row(
                                children: <Widget>[
                                  NoorIcon(
                                    saved.source == 'llm' ? NoorGlyph.noor : NoorGlyph.dome,
                                    size: 22,
                                    color: saved.source == 'llm' ? noor.goldInk : noor.accent,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          saved.summary,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.titleSmall,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${saved.source} · ${saved.steps.length} steps',
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(Icons.chevron_right_rounded, color: theme.colorScheme.onSurfaceVariant),
                                ],
                              ),
                            ),
                          ),
                        ),
                  const SizedBox(height: 12),
                  Text(
                    'The assistant cannot write Quranic text. All verses and audio come from the bundled verified dataset and CDN.',
                    style: theme.textTheme.bodySmall,
                    textAlign: TextAlign.center,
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

class NoorAvatar extends StatelessWidget {
  const NoorAvatar({super.key, this.size = 36});

  final double size;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: <Color>[
            noor.gold.withValues(alpha: 0.30),
            noor.accent.withValues(alpha: 0.16),
          ],
        ),
        border: Border.all(color: noor.gold.withValues(alpha: 0.5)),
      ),
      child: Center(
        child: NoorIcon(
          NoorGlyph.noor,
          size: size * 0.58,
          color: noor.isDark ? NoorColors.mintSoft : NoorColors.emeraldDeep,
          filled: true,
        ),
      ),
    );
  }
}

class _IntroBubble extends StatelessWidget {
  const _IntroBubble();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const NoorAvatar(size: 36),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLow,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(4),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(18),
              ),
              border: Border.all(color: noor.gold.withValues(alpha: 0.18)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'A plan shaped by your progress',
                  style: theme.textTheme.titleSmall?.copyWith(fontFamily: NoorFonts.heading),
                ),
                const SizedBox(height: 4),
                Text(
                  'Planning, pacing and Tajweed practice — never religious rulings.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _NoticeBubble extends StatelessWidget {
  const _NoticeBubble({required this.text, required this.tint});

  final String text;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(NoorRadii.medium),
        border: Border.all(color: tint.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: <Widget>[
          NoorIcon(NoorGlyph.noor, size: 15, color: tint),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: theme.textTheme.bodySmall)),
        ],
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: <Widget>[
        const NoorAvatar(size: 30),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.6)),
          ),
          child: const _TypingDots(),
        ),
      ],
    );
  }
}

class _TypingDots extends StatefulWidget {
  const _TypingDots();

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (noorReduceMotion(context)) {
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List<Widget>.generate(3, (index) {
            final t = (_controller.value + index / 3) % 1;
            final pulse = (1 - (t * 2 - 1).abs()).clamp(0.0, 1.0).toDouble();
            return Padding(
              padding: EdgeInsets.only(right: index == 2 ? 0 : 6),
              child: Transform.scale(
                scale: 0.8 + pulse * 0.35,
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: noor.accent.withValues(alpha: 0.35 + pulse * 0.55),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan, required this.study});

  final AiPlan plan;
  final StudyController study;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      borderColor: noor.gold.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer.withValues(alpha: noor.isDark ? 0.5 : 0.8),
                  borderRadius: BorderRadius.circular(NoorRadii.pill),
                ),
                child: Text(
                  plan.source.toUpperCase(),
                  style: TextStyle(
                    fontFamily: NoorFonts.body,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                    color: noor.isDark ? NoorColors.mintSoft : NoorColors.emeraldDeep,
                  ),
                ),
              ),
              const Spacer(),
              NoorBadge(label: '${plan.focusMinutes} min', glyph: NoorGlyph.lantern),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            plan.summary,
            style: theme.textTheme.titleMedium?.copyWith(
              fontFamily: NoorFonts.heading,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          ...List<Widget>.generate(plan.steps.length, (index) {
            final step = plan.steps[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: noor.accent.withValues(alpha: 0.14),
                      border: Border.all(color: noor.accent.withValues(alpha: 0.35)),
                    ),
                    child: Center(
                      child: Text(
                        '${index + 1}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: noor.isDark ? NoorColors.mintSoft : NoorColors.emeraldDeep,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(step, style: theme.textTheme.bodyMedium)),
                ],
              ),
            );
          }),
          Divider(height: 26, color: noor.gold.withValues(alpha: 0.18)),
          Row(
            children: <Widget>[
              NoorIcon(NoorGlyph.noor, size: 15, color: noor.goldInk),
              const SizedBox(width: 6),
              Text('Revision tip', style: theme.textTheme.titleSmall),
            ],
          ),
          const SizedBox(height: 6),
          Text(plan.revisionTip),
          if (plan.verses.isNotEmpty) ...<Widget>[
            const SizedBox(height: 18),
            Text('Suggested reading ranges', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            ...plan.verses.map((verse) {
              final surahNumber = verse.surahNumber;
              final surah = study.quran.surahs.where((s) => s.number == surahNumber).firstOrNull;
              return InkWell(
                borderRadius: BorderRadius.circular(NoorRadii.small),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ReaderScreen(
                      surahNumber: surahNumber,
                      initialVerse: verse.startVerse,
                    ),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: <Widget>[
                      NoorIcon(NoorGlyph.rehal, size: 18, color: theme.colorScheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              '${surah?.englishName ?? 'Surah $surahNumber'} · ${verse.startVerse}–${verse.endVerse}',
                              style: theme.textTheme.titleSmall,
                            ),
                            Text(verse.reason, style: theme.textTheme.bodySmall),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: theme.colorScheme.onSurfaceVariant),
                    ],
                  ),
                ),
              );
            }),
          ],
          if (plan.quizRuleIds.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: plan.quizRuleIds
                  .map((id) => ActionChip(
                        label: Text(id.replaceAll('_', ' ')),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(builder: (_) => const TajweedScreen()),
                        ),
                      ))
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}
