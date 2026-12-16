import 'package:flutter/material.dart';

import '../../../core/l10n/learning_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_motion.dart';
import '../../widgets/noor_ornaments.dart';
import 'lesson_list_screen.dart';

/// Full lesson view: the explanation, verified Qur'anic examples and a
/// persistent "mark complete" action.
class LessonDetailScreen extends StatefulWidget {
  const LessonDetailScreen({
    super.key,
    required this.lesson,
    this.initiallyCompleted = false,
  });

  final GrammarLesson lesson;
  final bool initiallyCompleted;

  @override
  State<LessonDetailScreen> createState() => _LessonDetailScreenState();
}

class _LessonDetailScreenState extends State<LessonDetailScreen> {
  LearningProgressStore? _store;
  late bool _completed = widget.initiallyCompleted;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadStore();
  }

  Future<void> _loadStore() async {
    try {
      final store = await LearningProgressStore.open();
      if (!mounted) return;
      setState(() {
        _store = store;
        _completed = store.isCompleted(widget.lesson.id);
      });
    } on Object {
      // The lesson still reads; only completion is unavailable.
    }
  }

  Future<void> _toggleCompleted() async {
    final store = _store;
    if (store == null || _saving) return;
    setState(() => _saving = true);
    final next = !_completed;
    await store.setCompleted(widget.lesson.id, next);
    if (!mounted) return;
    setState(() {
      _completed = next;
      _saving = false;
    });
    if (next) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.learning('learning.completedSnack'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final urdu = context.isUrduUi;
    final lesson = widget.lesson;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          lesson.title(urdu: urdu),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: NoorPage(
        scrollable: true,
        maxWidth: 720,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            NoorFadeRise(
              child: SoftCard(
                padding: const EdgeInsetsDirectional.fromSTEB(18, 18, 18, 18),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    theme.colorScheme.primaryContainer.withValues(alpha: noor.isDark ? 0.32 : 0.55),
                    noor.cardGradient.last,
                  ],
                ),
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
                            color: noor.gold.withValues(alpha: 0.13),
                            border: Border.all(color: noor.gold.withValues(alpha: 0.4)),
                          ),
                          child: Icon(Icons.translate_rounded, size: 21, color: noor.goldInk),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            lesson.title(urdu: urdu),
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontFamily: NoorFonts.heading,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      lesson.body(urdu: urdu),
                      textAlign: TextAlign.start,
                      textDirection: urdu ? TextDirection.rtl : TextDirection.ltr,
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.6),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        NoorBadge(
                          label: context.learning(
                            'learning.exampleCount',
                            <String, String>{'count': '${lesson.examples.length}'},
                          ),
                        ),
                        NoorBadge(
                          label: _completed
                              ? context.learning('learning.done')
                              : context.learning('learning.notStarted'),
                          tint: _completed ? noor.accent : noor.goldInk,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
            SectionHeader(
              title: context.learning('learning.examples'),
              arabic: 'أمثلة',
            ),
            const SizedBox(height: 12),
            ...lesson.examples.map(
              (example) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ExampleCard(example: example, urdu: urdu),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _store == null || _saving ? null : _toggleCompleted,
              icon: Icon(
                _completed ? Icons.check_circle_rounded : Icons.check_circle_outline_rounded,
              ),
              label: Text(
                _completed
                    ? context.learning('learning.markIncomplete')
                    : context.learning('learning.markComplete'),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _ExampleCard extends StatelessWidget {
  const _ExampleCard({required this.example, required this.urdu});

  final GrammarExample example;
  final bool urdu;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(NoorRadii.medium),
              border: Border.all(color: noor.gold.withValues(alpha: 0.18)),
            ),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Text(
                example.arabic,
                textAlign: TextAlign.right,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: NoorFonts.quran,
                  fontSize: 26,
                  height: 2,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
          ),
          if (example.transliteration.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              example.transliteration,
              style: theme.textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic),
            ),
          ],
          const SizedBox(height: 6),
          Text(example.meaning, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              NoorBadge(label: example.reference),
              const Spacer(),
              Icon(Icons.menu_book_rounded, size: 15, color: noor.goldInk),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            example.explanation(urdu: urdu),
            textAlign: TextAlign.start,
            textDirection: urdu ? TextDirection.rtl : TextDirection.ltr,
            style: theme.textTheme.bodySmall?.copyWith(
              height: 1.6,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
