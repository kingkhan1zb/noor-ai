import 'package:flutter/material.dart';

import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/qasas_strings.dart';
import '../../../core/qasas/qasas.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../widgets/noor_ornaments.dart';

/// The kids version: short cards for the prophets with a prepared outline and
/// a small quiz. Questions come from the bundled scaffold and only cover
/// verifiable facts (surah names); no story detail is invented.
class QasasKidsScreen extends StatefulWidget {
  const QasasKidsScreen({super.key});

  @override
  State<QasasKidsScreen> createState() => _QasasKidsScreenState();
}

class _QasasKidsScreenState extends State<QasasKidsScreen> {
  final QasasLibrary _library = QasasLibrary();
  late Future<QasasContent> _future;

  int _index = 0;
  int _score = 0;
  int? _selected;

  @override
  void initState() {
    super.initState();
    _future = _library.load();
  }

  void _answer(KidsQuizQuestion question, int option) {
    if (_selected != null) return;
    setState(() {
      _selected = option;
      if (option == question.answerIndex) _score++;
    });
  }

  void _next(List<KidsQuizQuestion> questions) {
    setState(() {
      _selected = null;
      if (_index < questions.length) _index++;
    });
  }

  void _restart() {
    setState(() {
      _index = 0;
      _score = 0;
      _selected = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.qasas('qasas.kidsTitle'))),
      body: NoorPage(
        scrollable: true,
        maxWidth: 640,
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
                _KidsHeader(content: content),
                const SizedBox(height: 12),
                for (final story in content.prophets.where((story) => story.hasChapters))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _KidsStoryCard(story: story),
                  ),
                const SizedBox(height: 8),
                _QuizCard(
                  questions: content.quiz,
                  index: _index,
                  score: _score,
                  selected: _selected,
                  onAnswer: _answer,
                  onNext: () => _next(content.quiz),
                  onRestart: _restart,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _KidsHeader extends StatelessWidget {
  const _KidsHeader({required this.content});

  final QasasContent content;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: noor.heroGradient,
      ),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Row(
        children: <Widget>[
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: noor.gold.withValues(alpha: 0.16),
            ),
            child: NoorIcon(NoorGlyph.star8, size: 24, color: noor.goldInk),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(context.qasas('qasas.kidsTitle'), style: theme.textTheme.titleMedium),
                Text(context.qasas('qasas.subtitle'), style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KidsStoryCard extends StatelessWidget {
  const _KidsStoryCard({required this.story});

  final ProphetStory story;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        children: <Widget>[
          Text(
            story.arabicName,
            style: const TextStyle(fontFamily: NoorFonts.arabicHeading, fontSize: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(story.name.get(context.strings.isUrdu), style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  story.kids.hasSummary
                      ? story.kids.summary.get(context.strings.isUrdu)
                      : context.qasas('qasas.kidsPending'),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (story.kids.quizIds.isNotEmpty)
            Icon(Icons.quiz_outlined, size: 19, color: noor.goldInk),
        ],
      ),
    );
  }
}

class _QuizCard extends StatelessWidget {
  const _QuizCard({
    required this.questions,
    required this.index,
    required this.score,
    required this.selected,
    required this.onAnswer,
    required this.onNext,
    required this.onRestart,
  });

  final List<KidsQuizQuestion> questions;
  final int index;
  final int score;
  final int? selected;
  final void Function(KidsQuizQuestion question, int option) onAnswer;
  final VoidCallback onNext;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    if (questions.isEmpty) return const SizedBox.shrink();
    final finished = index >= questions.length;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.quiz_outlined, size: 19, color: noor.goldInk),
              const SizedBox(width: 8),
              Expanded(
                child: Text(context.qasas('qasas.quiz'), style: theme.textTheme.titleSmall),
              ),
              if (!finished)
                Text(
                  context.qasas('qasas.quizQuestion', <String, String>{
                    'current': '${index + 1}',
                    'total': '${questions.length}',
                  }),
                  style: theme.textTheme.labelSmall,
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (finished) ...<Widget>[
            Text(
              context.qasas('qasas.quizScore', <String, String>{
                'score': '$score',
                'total': '${questions.length}',
              }),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              onPressed: onRestart,
              icon: const Icon(Icons.replay_rounded, size: 18),
              label: Text(context.qasas('qasas.quizAgain')),
            ),
          ] else ...<Widget>[
            Text(
              questions[index].question.get(context.strings.isUrdu),
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 8),
            for (var option = 0; option < questions[index].options.length; option++)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: _OptionButton(
                  label: questions[index].options[option].get(context.strings.isUrdu),
                  state: selected == null
                      ? _OptionState.idle
                      : option == questions[index].answerIndex
                          ? _OptionState.correct
                          : selected == option
                              ? _OptionState.wrong
                              : _OptionState.idle,
                  onPressed: selected == null
                      ? () => onAnswer(questions[index], option)
                      : null,
                ),
              ),
            if (selected != null) ...<Widget>[
              Text(
                selected == questions[index].answerIndex
                    ? context.qasas('qasas.quizCorrect')
                    : context.qasas('qasas.quizWrong'),
                style: theme.textTheme.labelMedium,
              ),
              const SizedBox(height: 6),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FilledButton(
                  onPressed: onNext,
                  child: Text(MaterialLocalizations.of(context).okButtonLabel),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

enum _OptionState { idle, correct, wrong }

class _OptionButton extends StatelessWidget {
  const _OptionButton({required this.label, required this.state, this.onPressed});

  final String label;
  final _OptionState state;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final (background, border, foreground) = switch (state) {
      _OptionState.correct => (
          theme.colorScheme.primaryContainer,
          theme.colorScheme.primary,
          theme.colorScheme.onPrimaryContainer,
        ),
      _OptionState.wrong => (
          theme.colorScheme.errorContainer,
          theme.colorScheme.error,
          theme.colorScheme.onErrorContainer,
        ),
      _OptionState.idle => (
          theme.colorScheme.surface,
          theme.colorScheme.outlineVariant,
          theme.colorScheme.onSurface,
        ),
    };
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(NoorRadii.small + 2),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(NoorRadii.small + 2),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            border: Border.all(color: border),
            borderRadius: BorderRadius.circular(NoorRadii.small + 2),
          ),
          child: Row(
            children: <Widget>[
              Expanded(child: Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: foreground))),
              if (state == _OptionState.correct)
                Icon(Icons.check_circle_rounded, size: 18, color: noor.goldInk)
              else if (state == _OptionState.wrong)
                Icon(Icons.cancel_rounded, size: 18, color: theme.colorScheme.error),
            ],
          ),
        ),
      ),
    );
  }
}
