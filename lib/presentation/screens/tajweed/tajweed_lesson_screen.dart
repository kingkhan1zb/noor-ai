import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/l10n/tajweed_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../data/models/ai_models.dart';
import '../../../data/models/quran_models.dart';
import '../../../state/ai_controller.dart';
import '../../../state/study_controller.dart';
import '../../widgets/noor_ornaments.dart';
import '../../widgets/tajweed_text.dart';

class TajweedLessonScreen extends StatefulWidget {
  const TajweedLessonScreen({super.key, required this.rule});

  final TajweedRule rule;

  @override
  State<TajweedLessonScreen> createState() => _TajweedLessonScreenState();
}

class _TajweedLessonScreenState extends State<TajweedLessonScreen> {
  late List<GeneratedQuizQuestion> _questions;
  int _index = 0;
  int? _selected;
  bool _answered = false;

  @override
  void initState() {
    super.initState();
    _questions = _seedQuestions();
  }

  List<GeneratedQuizQuestion> _seedQuestions() => widget.rule.questions
      .map(
        (q) => GeneratedQuizQuestion(
          id: q.id,
          prompt: q.prompt,
          options: q.options,
          correctIndex: q.correctIndex,
          explanation: q.feedback,
        ),
      )
      .toList(growable: false);

  Future<void> _generateQuiz() async {
    final ai = context.read<AiController>();
    await ai.generateQuiz(widget.rule);
    final generated = ai.quiz;
    if (!mounted || generated == null || generated.ruleId != widget.rule.id) return;
    setState(() {
      _questions = generated.questions;
      _index = 0;
      _selected = null;
      _answered = false;
    });
  }

  void _answer(int optionIndex) {
    if (_answered) return;
    final question = _questions[_index];
    context.read<StudyController>().recordQuizAnswer(
          TajweedQuizQuestion(
            id: question.id,
            prompt: question.prompt,
            options: question.options,
            correctIndex: question.correctIndex,
            feedback: question.explanation,
          ),
          ruleId: widget.rule.id,
          selectedIndex: optionIndex,
        );
    setState(() {
      _selected = optionIndex;
      _answered = true;
    });
  }

  void _next() {
    if (_index < _questions.length - 1) {
      setState(() {
        _index++;
        _selected = null;
        _answered = false;
      });
    } else {
      setState(() {
        _index = 0;
        _selected = null;
        _answered = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tajweed('tajweed.lessonComplete'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final study = context.watch<StudyController>();
    final ai = context.watch<AiController>();
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final sample = study.quran.tajweedSample(widget.rule.exampleRef);
    final progress = study.progressForRule(widget.rule.id);
    final question = _questions[_index];
    final correct = _selected == question.correctIndex;
    final ruleColor = _colorFromHex(widget.rule.color);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.rule.title),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 16),
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ruleColor.withValues(alpha: 0.2),
                border: Border.all(color: ruleColor.withValues(alpha: 0.5)),
              ),
              child: Center(
                child: Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: ruleColor),
                ),
              ),
            ),
          ),
        ],
      ),
      body: NoorPage(
        scrollable: true,
        maxWidth: 760,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: ruleColor.withValues(alpha: 0.16),
                          border: Border.all(color: ruleColor.withValues(alpha: 0.45)),
                        ),
                        child: Center(
                          child: Container(
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(shape: BoxShape.circle, color: ruleColor),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(widget.rule.title, style: theme.textTheme.titleLarge),
                            Text(
                              widget.rule.arabicTitle,
                              style: TextStyle(
                                fontFamily: NoorFonts.arabicHeading,
                                fontSize: 17,
                                color: noor.goldInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                      NoorProgressRing(
                        value: progress?.accuracy ?? 0.0,
                        size: 46,
                        strokeWidth: 4,
                        color: ruleColor,
                        semanticLabel: progress == null
                            ? context.tajweed('tajweed.noQuizProgress')
                            : context.tajweed('tajweed.percentCorrect', <String, String>{
                                'percent': '${(progress.accuracy * 100).round()}',
                              }),
                        child: Text(
                          progress == null ? '—' : '${(progress.accuracy * 100).round()}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(widget.rule.summary, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 16),
                  ...widget.rule.lesson.map(
                    (step) => Padding(
                      padding: const EdgeInsets.only(bottom: 9),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: NoorIcon(NoorGlyph.star8, size: 13, color: noor.goldInk, strokeWidth: 1.6),
                          ),
                          const SizedBox(width: 10),
                          Expanded(child: Text(step, style: theme.textTheme.bodyMedium)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          progress == null
                              ? context.tajweed('tajweed.progressNotStarted')
                              : context.tajweed('tajweed.progressCorrect', <String, String>{
                                  'correct': '${progress.correctAnswers}',
                                  'attempts': '${progress.attempts}',
                                }),
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                  if (progress != null) ...<Widget>[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progress.accuracy,
                        minHeight: 5,
                        backgroundColor: theme.colorScheme.outline.withValues(alpha: 0.22),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (sample != null)
              SoftCard(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 18, 20, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        NoorIcon(NoorGlyph.book, size: 17, color: noor.goldInk),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            context.tajweed('tajweed.colourCodedSample', <String, String>{
                              'ref': sample.ref,
                            }),
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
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
                        rules: study.quran.tajweedRules,
                        fontSize: 29,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      context.tajweed('tajweed.markedWith', <String, String>{
                        'code': widget.rule.code,
                        'title': widget.rule.title,
                      }),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      NoorIcon(NoorGlyph.medallion, size: 18, color: noor.goldInk),
                      const SizedBox(width: 8),
                      Expanded(child: Text(context.tajweed('tajweed.practiceQuiz'), style: theme.textTheme.titleMedium)),
                      const SizedBox(width: 8),
                      NoorBadge(label: '${_index + 1}/${_questions.length}'),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(question.prompt, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: 14),
                  ...List.generate(question.options.length, (optionIndex) {
                    final selected = _selected == optionIndex;
                    final isCorrectOption = _answered && optionIndex == question.correctIndex;
                    final isWrong = _answered && selected && !isCorrectOption;
                    final border = isCorrectOption
                        ? (noor.isDark ? NoorColors.mint : NoorColors.emerald)
                        : isWrong
                            ? theme.colorScheme.error
                            : theme.colorScheme.outline.withValues(alpha: 0.55);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: isCorrectOption
                            ? border.withValues(alpha: 0.08)
                            : isWrong
                                ? theme.colorScheme.error.withValues(alpha: 0.06)
                                : theme.colorScheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(NoorRadii.medium),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(NoorRadii.medium),
                          onTap: () => _answer(optionIndex),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(NoorRadii.medium),
                              border: Border.all(color: border),
                            ),
                            child: Row(
                              children: <Widget>[
                                Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: border.withValues(alpha: 0.14),
                                    border: Border.all(color: border.withValues(alpha: 0.6)),
                                  ),
                                  child: Center(
                                    child: Text(
                                      String.fromCharCode(65 + optionIndex),
                                      style: theme.textTheme.labelSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: border,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(child: Text(question.options[optionIndex])),
                                if (isCorrectOption)
                                  Icon(Icons.check_circle_rounded, size: 19, color: border)
                                else if (isWrong)
                                  Icon(Icons.cancel_rounded, size: 19, color: border),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                  if (_answered) ...<Widget>[
                    const SizedBox(height: 6),
                    Text(
                      correct
                          ? context.tajweed('tajweed.correct', <String, String>{
                              'explanation': question.explanation,
                            })
                          : context.tajweed('tajweed.notQuite', <String, String>{
                              'explanation': question.explanation,
                            }),
                      style: TextStyle(
                        color: correct
                            ? (noor.isDark ? NoorColors.mint : NoorColors.emerald)
                            : theme.colorScheme.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _next,
                      child: Text(context.tajweed('tajweed.nextQuestion')),
                    ),
                  ],
                  if (ai.notice != null) ...<Widget>[
                    const SizedBox(height: 10),
                    Text(ai.notice!, style: theme.textTheme.bodySmall),
                  ],
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: ai.busy ? null : _generateQuiz,
                    icon: const NoorIcon(NoorGlyph.noor, size: 18),
                    label: Text(
                      ai.busy
                          ? context.tajweed('tajweed.generating')
                          : context.tajweed('tajweed.generateQuiz'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

Color _colorFromHex(String hex) {
  final cleaned = hex.replaceFirst('#', '');
  return Color(int.parse('FF$cleaned', radix: 16));
}
