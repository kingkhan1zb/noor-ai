import 'package:flutter/material.dart';

import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/qasas_strings.dart';
import '../../../core/qasas/qasas.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../widgets/noor_ornaments.dart';
import 'qasas_kids_screen.dart';
import 'qasas_story_screen.dart';

/// Qasas-ul-Anbiya: the 25 prophets named in the Qur'an as a timeline.
///
/// Everything shown here comes from the bundled scaffold: names, ayah
/// references and chapter outlines. Story prose is never generated.
class QasasScreen extends StatefulWidget {
  const QasasScreen({super.key});

  @override
  State<QasasScreen> createState() => _QasasScreenState();
}

class _QasasScreenState extends State<QasasScreen> {
  final QasasLibrary _library = QasasLibrary();
  late Future<QasasContent> _future;

  @override
  void initState() {
    super.initState();
    _future = _library.load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.qasas('qasas.title')),
        actions: <Widget>[
          IconButton(
            tooltip: context.qasas('qasas.kids'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const QasasKidsScreen()),
            ),
            icon: const Icon(Icons.child_care_rounded),
          ),
        ],
      ),
      body: NoorPage(
        scrollable: true,
        maxWidth: 720,
        child: FutureBuilder<QasasContent>(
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
            final content = snapshot.data;
            if (content == null) return const Center(child: CircularProgressIndicator());
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _HeaderCard(content: content),
                const SizedBox(height: 16),
                for (var index = 0; index < content.prophets.length; index++)
                  _TimelineEntry(
                    story: content.prophets[index],
                    first: index == 0,
                    last: index == content.prophets.length - 1,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => QasasStoryScreen(
                          story: content.prophets[index],
                          content: content,
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.content});

  final QasasContent content;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final withChapters = content.prophets.where((story) => story.hasChapters).length;
    return SoftCard(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: noor.heroGradient,
      ),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: noor.gold.withValues(alpha: 0.16),
                ),
                child: NoorIcon(NoorGlyph.book, size: 23, color: noor.goldInk),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(context.qasas('qasas.title'), style: theme.textTheme.titleMedium),
                    Text(context.qasas('qasas.subtitle'), style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(context.qasas('qasas.sourceNote'), style: theme.textTheme.labelSmall),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Icon(Icons.menu_book_outlined, size: 15, color: noor.goldInk),
              const SizedBox(width: 6),
              Text(
                context.qasas('qasas.chapters', <String, String>{'count': '$withChapters'}),
                style: theme.textTheme.labelSmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimelineEntry extends StatelessWidget {
  const _TimelineEntry({
    required this.story,
    required this.first,
    required this.last,
    required this.onTap,
  });

  final ProphetStory story;
  final bool first;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final line = theme.colorScheme.outlineVariant;
    final dot = story.hasChapters ? noor.goldInk : theme.colorScheme.outline;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: 28,
            child: Column(
              children: <Widget>[
                Container(width: 2, height: 10, color: first ? Colors.transparent : line),
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: story.hasChapters ? dot : theme.colorScheme.surface,
                    border: Border.all(color: dot, width: 2),
                  ),
                ),
                Expanded(child: Container(width: 2, color: last ? Colors.transparent : line)),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10, left: 10),
              child: SoftCard(
                onTap: onTap,
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            story.name.get(context.strings.isUrdu),
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            story.hasChapters
                                ? context.qasas('qasas.chapters', <String, String>{
                                    'count': '${story.chapters.length}',
                                  })
                                : context.qasas('qasas.pending'),
                            style: theme.textTheme.labelSmall,
                          ),
                          if (story.ayahRefs.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 4),
                            Text(
                              story.ayahRefs.take(3).map((ref) => ref.label).join(' · '),
                              style: theme.textTheme.labelSmall?.copyWith(color: noor.goldInk),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      story.arabicName,
                      style: const TextStyle(
                        fontFamily: NoorFonts.arabicHeading,
                        fontSize: 20,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.chevron_right_rounded, size: 18, color: theme.colorScheme.outline),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
