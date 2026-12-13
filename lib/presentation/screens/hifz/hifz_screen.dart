import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/date_utils.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../core/theme/noor_motion.dart';
import '../../../data/models/quran_models.dart';
import '../../../data/models/user_models.dart';
import '../../../state/settings_controller.dart';
import '../../../state/study_controller.dart';
import '../../widgets/noor_ornaments.dart';

class HifzScreen extends StatefulWidget {
  const HifzScreen({super.key});

  @override
  State<HifzScreen> createState() => _HifzScreenState();
}

class _HifzScreenState extends State<HifzScreen> {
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
          padding: EdgeInsets.fromLTRB(24, 8, 24, 32 + MediaQuery.viewInsetsOf(context).bottom),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    NoorIcon(NoorGlyph.hifz, size: 20, color: NoorTheme.of(context).goldInk),
                    const SizedBox(width: 8),
                    Text('New Hifz plan', style: Theme.of(context).textTheme.titleLarge),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Choose a surah and a verse range. Reviews are scheduled from your saved intervals.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 20),
                DropdownButtonFormField<int>(
                  initialValue: surahNumber,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Surah'),
                  items: surahs
                      .map((s) => DropdownMenuItem<int>(
                            value: s.number,
                            child: Text('${s.number}. ${s.englishName}'),
                          ))
                      .toList(),
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() {
                      surahNumber = value;
                      start = 1;
                      end = surahs.firstWhere((s) => s.number == value).numberOfAyahs < 4
                          ? surahs.firstWhere((s) => s.number == value).numberOfAyahs
                          : 4;
                    });
                  },
                ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final stacked = constraints.maxWidth < 320 &&
                        MediaQuery.textScalerOf(context).scale(1) > 1.3;
                    final fromField = DropdownButtonFormField<int>(
                      initialValue: start,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'From verse'),
                      items: _verseItems(surahs.firstWhere((s) => s.number == surahNumber).numberOfAyahs),
                      onChanged: (value) => setState(() => start = value ?? 1),
                    );
                    final toField = DropdownButtonFormField<int>(
                      initialValue: end,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'To verse'),
                      items: _verseItems(surahs.firstWhere((s) => s.number == surahNumber).numberOfAyahs),
                      onChanged: (value) => setState(() => end = value ?? 1),
                    );
                    if (stacked) {
                      return Column(
                        children: <Widget>[fromField, const SizedBox(height: 16), toField],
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
                  title: const Text('Target date'),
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
                  label: const Text('Create plan'),
                  onPressed: () async {
                    if (end < start) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('End verse must be after the start verse.')),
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

  void _showScheduleSettings(BuildContext context) {
    final settings = context.read<SettingsController>();
    final controller = TextEditingController(text: settings.revisionIntervals.join(', '));
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(24, 8, 24, 32 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text('Revision schedule', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            Text(
              'Enter positive day intervals separated by commas. A missed recall restarts at the first interval.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Intervals in days'),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () {
                final parsed = controller.text
                    .split(',')
                    .map((part) => int.tryParse(part.trim()) ?? 0)
                    .where((days) => days > 0)
                    .toList();
                if (parsed.isEmpty) {
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Keep at least one positive interval.')),
                  );
                  return;
                }
                settings.setRevisionIntervals(parsed);
                Navigator.of(context).pop();
              },
              child: const Text('Save schedule'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final study = context.watch<StudyController>();
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final due = study.dueVerses();
    final streakDays = study.revisionLogs.map((log) => dayKey(log.reviewedAt)).toSet();
    final reviewCounts = <String, int>{};
    for (final log in study.revisionLogs) {
      final key = dayKey(log.reviewedAt);
      reviewCounts[key] = (reviewCounts[key] ?? 0) + 1;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hifz'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Configure revision schedule',
            icon: const Icon(Icons.schedule_rounded),
            onPressed: () => _showScheduleSettings(context),
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showPlanForm(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New plan'),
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
                            '${study.streak} day streak',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontFamily: NoorFonts.heading,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Small, consistent reviews build durable memorisation.',
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 8),
                          NoorBadge(
                            label: 'Keep the lantern lit',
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
              title: 'Today’s revision queue',
              subtitle: '${due.length} verse${due.length == 1 ? '' : 's'} waiting',
              trailing: due.isEmpty
                  ? null
                  : NoorBadge(
                      label: '${due.length} due',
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
                        'Nothing due today. Create a plan or enjoy a lighter day.',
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
            const SizedBox(height: 22),
            SectionHeader(
              title: 'Progress heatmap',
              subtitle: 'Last 12 weeks of reviews',
              arabic: 'ورد',
            ),
            const SizedBox(height: 12),
            SoftCard(
              padding: const EdgeInsets.all(16),
              child: _Heatmap(days: streakDays, counts: reviewCounts),
            ),
            const SizedBox(height: 22),
            SectionHeader(
              title: 'Memorisation plans',
              trailing: NoorBadge(label: '${study.plans.length}', glyph: NoorGlyph.star8),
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
                        'No plans yet. Choose a surah and verse range to begin.',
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
                  child: _PlanCard(plan: plan),
                ),
              ),
            const SizedBox(height: 22),
            const SectionHeader(
              title: 'Verse states',
              subtitle: 'Memorised and needs-review verses',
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
                        'Plan verses will appear here with memorized / needs-review states.',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              )
            else
              ...study.memorizedVerses.map((verse) {
                final quranVerse = study.quran.verseByGlobalNumber(verse.globalNumber);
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

class _RevisionTile extends StatelessWidget {
  const _RevisionTile({required this.verse});

  final MemorizedVerse verse;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final quranVerse = context.read<StudyController>().quran.verseByGlobalNumber(verse.globalNumber);
    final needsWork = verse.state == VerseMemoryState.needsReview;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      borderColor: (needsWork ? theme.colorScheme.error : noor.gold).withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              AyahMedallion(number: verse.verseNumber, size: 30),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Surah ${verse.surahNumber}:${verse.verseNumber}', style: theme.textTheme.titleSmall),
              ),
              NoorBadge(
                label: verse.stateLabel,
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
                textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 2),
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
              final stacked = constraints.maxWidth < 300 ||
                  MediaQuery.textScalerOf(context).scale(1) > 1.3;
              final needsWorkButton = OutlinedButton.icon(
                onPressed: () =>
                    context.read<StudyController>().applyRevisionResult(verse, recalled: false),
                icon: const Icon(Icons.replay_rounded, size: 18),
                label: const Text('Needs work'),
              );
              final recalledButton = FilledButton.icon(
                onPressed: () =>
                    context.read<StudyController>().applyRevisionResult(verse, recalled: true),
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text('Recalled'),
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
  const _PlanCard({required this.plan});

  final HifzPlan plan;

  @override
  Widget build(BuildContext context) {
    final study = context.watch<StudyController>();
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final surah = study.quran.surahs.where((s) => s.number == plan.surahNumber).firstOrNull;
    final total = (plan.endVerse - plan.startVerse + 1).clamp(1, 100000).toInt();
    final done = study.memorizedVerses
        .where((v) => v.planId == plan.id && v.state == VerseMemoryState.memorized)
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
            semanticLabel: 'Plan progress ${(progress * 100).round()} percent',
            child: NoorIcon(NoorGlyph.star8, size: 17, color: noor.goldInk, strokeWidth: 1.4),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  surah?.englishName ?? 'Surah ${plan.surahNumber}',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  'Verses ${plan.startVerse}–${plan.endVerse} · Target ${formatDate(plan.targetDate)}',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 4),
                Text(
                  '$done of $total verses memorised',
                  style: theme.textTheme.labelSmall?.copyWith(color: noor.goldInk),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Delete plan',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => study.deleteHifzPlan(plan.id),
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
              color: (memorized ? noor.accent : noor.gold).withValues(alpha: 0.14),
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
                Text('Surah ${verse.surahNumber}:${verse.verseNumber}', style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  'next review ${formatShortDate(verse.nextReviewAt)} · ${verse.reviewCount} review(s)',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (quranVerse == null)
            const SizedBox.shrink()
          else
            PopupMenuButton<VerseMemoryState>(
              tooltip: 'Change verse state',
              icon: const Icon(Icons.more_horiz_rounded),
              onSelected: (state) => context.read<StudyController>().setMemoryState(
                    quranVerse!,
                    state: state,
                    planId: verse.planId,
                  ),
              itemBuilder: (context) => const <PopupMenuEntry<VerseMemoryState>>[
                PopupMenuItem<VerseMemoryState>(
                  value: VerseMemoryState.memorized,
                  child: Text('Memorized'),
                ),
                PopupMenuItem<VerseMemoryState>(
                  value: VerseMemoryState.needsReview,
                  child: Text('Needs review'),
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
                child: CustomPaint(painter: _ShimmerPainter(progress: value, gold: gold)),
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
  bool shouldRepaint(_ShimmerPainter old) => old.progress != progress || old.gold != gold;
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
      final date = DateTime(today.year, today.month, today.day).subtract(Duration(days: i));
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
          label: '${formatDate(date)}: ${active ? '$count review${count == 1 ? '' : 's'}' : 'no review'}',
          child: Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(5),
              border: level == 0 ? null : Border.all(color: noor.gold.withValues(alpha: 0.12)),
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
