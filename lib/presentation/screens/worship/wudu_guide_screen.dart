import 'package:flutter/material.dart';

import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/phase3_strings.dart';
import '../../../core/prayer/wudu_guide.dart';
import '../../../core/theme/app_theme.dart';
import '../../widgets/noor_ornaments.dart';
import '../reading/reader_screen.dart';

/// Step-by-step Wudu and Namaz outline with Qur'anic references.
///
/// Step details are shown only when a reviewer has written them; until then
/// each step says so plainly. The schools note is always visible.
class WuduGuideScreen extends StatefulWidget {
  const WuduGuideScreen({super.key});

  @override
  State<WuduGuideScreen> createState() => _WuduGuideScreenState();
}

class _WuduGuideScreenState extends State<WuduGuideScreen> {
  final WuduGuideLibrary _library = WuduGuideLibrary();
  late Future<WuduNamazGuide> _future;

  @override
  void initState() {
    super.initState();
    _future = _library.load();
  }

  void _openAyah(GuideRef ref) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReaderScreen(surahNumber: ref.surah, initialVerse: ref.ayah),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.p3('guide.title')),
          bottom: TabBar(
            tabs: <Widget>[
              Tab(text: context.p3('guide.wudu')),
              Tab(text: context.p3('guide.namaz')),
            ],
          ),
        ),
        body: FutureBuilder<WuduNamazGuide>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return SoftCard(
                child: TextButton.icon(
                  onPressed: () => setState(() => _future = _library.load()),
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(context.strings.t('worship.retry')),
                ),
              );
            }
            final guide = snapshot.data;
            if (guide == null) return const Center(child: CircularProgressIndicator());
            return TabBarView(
              children: <Widget>[
                _SectionView(section: guide.wudu, onOpenAyah: _openAyah),
                _SectionView(section: guide.namaz, onOpenAyah: _openAyah),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SectionView extends StatelessWidget {
  const _SectionView({required this.section, required this.onOpenAyah});

  final GuideSection section;
  final ValueChanged<GuideRef> onOpenAyah;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return NoorPage(
      scrollable: true,
      maxWidth: 720,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SoftCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(Icons.balance_outlined, size: 18, color: noor.goldInk),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    context.p3('guide.schoolsNote'),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          if (section.refs.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final ref in section.refs)
                  ActionChip(
                    avatar: const Icon(Icons.menu_book_outlined, size: 16),
                    label: Text(ref.label),
                    onPressed: () => onOpenAyah(ref),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          for (var index = 0; index < section.steps.length; index++) ...<Widget>[
            _StepCard(index: index, step: section.steps[index]),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({required this.index, required this.step});

  final int index;
  final GuideStep step;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final urdu = context.strings.isUrdu;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: noor.gold.withValues(alpha: 0.14),
            ),
            child: Center(
              child: Text('${index + 1}', style: theme.textTheme.labelMedium),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(step.title(urdu), style: theme.textTheme.titleSmall),
                const SizedBox(height: 3),
                Text(
                  step.hasDetail ? step.detail(urdu) : context.p3('guide.pending'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontStyle: step.hasDetail ? null : FontStyle.italic,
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
