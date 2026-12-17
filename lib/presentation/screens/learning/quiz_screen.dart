import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/phase4_strings.dart';
import '../../../core/learning/quiz.dart';
import '../../../core/theme/app_theme.dart';
import '../../widgets/noor_ornaments.dart';

/// Levelled quiz for Seerah, Hadith and Qur'an.
///
/// Levels unlock one after another (60% to pass) and the result is stored
/// locally under `noor_quiz_passed` / `noor_quiz_best`.
class QuizScreen extends StatefulWidget {
  const QuizScreen({super.key});

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  static const String passedKey = 'noor_quiz_passed';
  static const String bestKey = 'noor_quiz_best';

  final QuizLibrary _library = QuizLibrary();
  late Future<QuizContent> _future;
  QuizSubject _subject = QuizSubject.quran;
  Set<String> _passed = <String>{};
  Map<String, int> _best = <String, int>{};

  QuizSession? _session;
  QuizLevel? _activeLevel;

  @override
  void initState() {
    super.initState();
    _future = _library.load();
    _loadProgress();
  }

  Future<void> _loadProgress() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final decoded = jsonDecode(prefs.getString(bestKey) ?? '{}');
      if (!mounted) return;
      setState(() {
        _passed = (prefs.getStringList(passedKey) ?? const <String>[]).toSet();
        _best = decoded is Map
            ? <String, int>{
                for (final entry in decoded.entries)
                  if (entry.key is String && entry.value is num)
                    entry.key as String: (entry.value as num).toInt(),
              }
            : <String, int>{};
      });
    } catch (_) {
      // Progress is optional; the quiz still works.
    }
  }

  void _start(QuizLevel level) {
    if (level.isEmpty) return;
    setState(() {
      _activeLevel = level;
      _session = QuizSession(level.questions);
    });
  }

  void _answer(int option) {
    final session = _session;
    if (session == null) return;
    if (session.answer(option)) setState(() {});
  }

  void _next() {
    final session = _session;
    if (session == null) return;
    session.next();
    if (session.finished) _persist(session);
    setState(() {});
  }

  Future<void> _persist(QuizSession session) async {
    final level = _activeLevel;
    if (level == null) return;
    final key = quizLevelKey(level.subject, level.level);
    if (session.passed) _passed.add(key);
    if (session.score > (_best[key] ?? 0)) _best[key] = session.score;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(passedKey, _passed.toList()..sort());
      await prefs.setString(bestKey, jsonEncode(_best));
    } catch (_) {
      // The in-memory progress still applies for this session.
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    if (session != null) return _buildSession(context, session);
    return Scaffold(
      appBar: AppBar(title: Text(context.p4('quiz.title'))),
      body: NoorPage(
        scrollable: true,
        maxWidth: 640,
        child: FutureBuilder<QuizContent>(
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
            final levels = content.levelsOf(_subject);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final subject in QuizSubject.values)
                      ChoiceChip(
                        label: Text(context.p4('quiz.subject.${subject.name}')),
                        selected: _subject == subject,
                        onSelected: (_) => setState(() => _subject = subject),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (levels.isEmpty)
                  SoftCard(child: Text(context.p4('quiz.pending')))
                else
                  for (final level in levels) ...<Widget>[
                    _LevelCard(
                      level: level,
                      best: _best[quizLevelKey(level.subject, level.level)] ?? 0,
                      unlocked: quizLevelUnlocked(
                        subject: level.subject,
                        level: level.level,
                        passed: _passed,
                      ),
                      onStart: () => _start(level),
                    ),
                    const SizedBox(height: 10),
                  ],
                if (!content.curated)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(content.note, style: Theme.of(context).textTheme.labelSmall),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildSession(BuildContext context, QuizSession session) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final question = session.current;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.p4('quiz.level', <String, String>{
          'level': '${_activeLevel?.level ?? 1}',
        })),
        leading: BackButton(
          onPressed: () => setState(() {
            _session = null;
            _activeLevel = null;
          }),
        ),
      ),
      body: NoorPage(
        scrollable: true,
        maxWidth: 640,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: session.questions.isEmpty
                    ? 0
                    : (session.index + (session.answered ? 1 : 0)) / session.questions.length,
                minHeight: 6,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                color: noor.accent,
              ),
            ),
            const SizedBox(height: 12),
            if (question == null)
              _ResultCard(
                session: session,
                onAgain: () {
                  final level = _activeLevel;
                  setState(() => _session = null);
                  if (level != null) _start(level);
                },
                onBack: () => setState(() {
                  _session = null;
                  _activeLevel = null;
                }),
              )
            else
              SoftCard(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(question.question.get(context.strings.isUrdu), style: theme.textTheme.titleMedium),
                    const SizedBox(height: 10),
                    for (var option = 0; option < question.options.length; option++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: _OptionButton(
                          label: question.options[option].get(context.strings.isUrdu),
                          state: !session.answered
                              ? _OptionState.idle
                              : option == question.answerIndex
                                  ? _OptionState.correct
                                  : session.selected == option
                                      ? _OptionState.wrong
                                      : _OptionState.idle,
                          onPressed: session.answered ? null : () => _answer(option),
                        ),
                      ),
                    if (session.answered) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        session.selected == question.answerIndex
                            ? context.p4('quiz.correct')
                            : context.p4('quiz.wrong'),
                        style: theme.textTheme.labelMedium,
                      ),
                      if (question.source.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            context.p4('quiz.source', <String, String>{'source': question.source}),
                            style: theme.textTheme.labelSmall,
                          ),
                        ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: FilledButton(
                          onPressed: _next,
                          child: Text(context.p4('quiz.next')),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({
    required this.level,
    required this.best,
    required this.unlocked,
    required this.onStart,
  });

  final QuizLevel level;
  final int best;
  final bool unlocked;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: noor.gold.withValues(alpha: 0.14),
            ),
            child: Center(
              child: Icon(
                unlocked ? Icons.quiz_outlined : Icons.lock_outline_rounded,
                size: 19,
                color: noor.goldInk,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  context.p4('quiz.level', <String, String>{'level': '${level.level}'}),
                  style: theme.textTheme.titleSmall,
                ),
                Text(
                  level.isEmpty
                      ? context.p4('quiz.pending')
                      : context.p4('quiz.questionCount', <String, String>{
                          'count': '${level.questions.length}',
                        }),
                  style: theme.textTheme.labelSmall,
                ),
                if (best > 0)
                  Text(
                    context.p4('quiz.best', <String, String>{'score': '$best'}),
                    style: theme.textTheme.labelSmall?.copyWith(color: noor.goldInk),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.tonal(
            onPressed: unlocked && !level.isEmpty ? onStart : null,
            child: Text(
              unlocked
                  ? context.p4('quiz.start')
                  : context.p4('quiz.locked', <String, String>{'level': '${level.level - 1}'}),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.session, required this.onAgain, required this.onBack});

  final QuizSession session;
  final VoidCallback onAgain;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Icon(
            session.passed ? Icons.verified_rounded : Icons.refresh_rounded,
            size: 42,
            color: session.passed ? noor.goldInk : theme.colorScheme.outline,
          ),
          const SizedBox(height: 10),
          Text(
            context.p4('quiz.result', <String, String>{
              'score': '${session.score}',
              'total': '${session.questions.length}',
            }),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            session.passed ? context.p4('quiz.passed') : context.p4('quiz.failed'),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          FilledButton.tonal(onPressed: onAgain, child: Text(context.p4('quiz.again'))),
          const SizedBox(height: 6),
          TextButton(onPressed: onBack, child: Text(context.p4('quiz.back'))),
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
    final (background, border) = switch (state) {
      _OptionState.correct => (theme.colorScheme.primaryContainer, theme.colorScheme.primary),
      _OptionState.wrong => (theme.colorScheme.errorContainer, theme.colorScheme.error),
      _OptionState.idle => (theme.colorScheme.surface, theme.colorScheme.outlineVariant),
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
          child: Text(label, style: theme.textTheme.bodyMedium),
        ),
      ),
    );
  }
}
