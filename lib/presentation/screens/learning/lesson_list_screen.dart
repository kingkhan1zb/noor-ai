import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/l10n/learning_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../core/theme/noor_motion.dart';
import '../../widgets/noor_ornaments.dart';
import 'lesson_detail_screen.dart';
import 'word_explorer_screen.dart';

/// A single Qur'anic example inside a grammar lesson.
class GrammarExample {
  const GrammarExample({
    required this.arabic,
    required this.transliteration,
    required this.meaning,
    required this.reference,
    required this.explanationEn,
    required this.explanationUr,
  });

  final String arabic;
  final String transliteration;
  final String meaning;
  final String reference;
  final String explanationEn;
  final String explanationUr;

  String explanation({required bool urdu}) => urdu ? explanationUr : explanationEn;

  factory GrammarExample.fromJson(Map<String, dynamic> json) {
    return GrammarExample(
      arabic: json['arabic'] as String? ?? '',
      transliteration: json['transliteration'] as String? ?? '',
      meaning: json['meaning'] as String? ?? '',
      reference: json['reference'] as String? ?? '',
      explanationEn: json['explanationEn'] as String? ?? '',
      explanationUr: json['explanationUr'] as String? ?? '',
    );
  }
}

/// One beginner grammar lesson loaded from `assets/seed/grammar_lessons.json`.
class GrammarLesson {
  const GrammarLesson({
    required this.id,
    required this.titleEn,
    required this.titleUr,
    required this.bodyEn,
    required this.bodyUr,
    required this.examples,
  });

  final String id;
  final String titleEn;
  final String titleUr;
  final String bodyEn;
  final String bodyUr;
  final List<GrammarExample> examples;

  String title({required bool urdu}) => urdu ? titleUr : titleEn;

  String body({required bool urdu}) => urdu ? bodyUr : bodyEn;

  factory GrammarLesson.fromJson(Map<String, dynamic> json) {
    return GrammarLesson(
      id: json['id'] as String,
      titleEn: json['titleEn'] as String? ?? '',
      titleUr: json['titleUr'] as String? ?? '',
      bodyEn: json['bodyEn'] as String? ?? '',
      bodyUr: json['bodyUr'] as String? ?? '',
      examples: (json['examples'] as List<dynamic>? ?? const <dynamic>[])
          .map((item) => GrammarExample.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
    );
  }
}

const String grammarLessonsAsset = 'assets/seed/grammar_lessons.json';

/// Loads the bundled grammar curriculum. Bytes are decoded directly so large
/// payloads do not depend on a background isolate.
Future<List<GrammarLesson>> loadGrammarLessons({AssetBundle? bundle}) async {
  final data = await (bundle ?? rootBundle).load(grammarLessonsAsset);
  final decoded = jsonDecode(utf8.decode(Uint8List.sublistView(data))) as List<dynamic>;
  return decoded
      .map((item) => GrammarLesson.fromJson(item as Map<String, dynamic>))
      .toList(growable: false);
}

const String learningProgressKey = 'noor_learning_completed_lessons';

/// Completed lesson ids, persisted locally in SharedPreferences.
class LearningProgressStore {
  LearningProgressStore(this._prefs);

  static Future<LearningProgressStore> open() async =>
      LearningProgressStore(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;

  Set<String> get completed =>
      (_prefs.getStringList(learningProgressKey) ?? const <String>[]).toSet();

  bool isCompleted(String lessonId) => completed.contains(lessonId);

  Future<void> setCompleted(String lessonId, bool done) async {
    final ids = completed;
    if (done) {
      ids.add(lessonId);
    } else {
      ids.remove(lessonId);
    }
    await _prefs.setStringList(learningProgressKey, ids.toList()..sort());
  }
}

enum _LessonFilter { all, remaining, completed }

class LessonListScreen extends StatefulWidget {
  const LessonListScreen({super.key});

  @override
  State<LessonListScreen> createState() => _LessonListScreenState();
}

class _LessonListScreenState extends State<LessonListScreen> {
  final TextEditingController _search = TextEditingController();
  List<GrammarLesson> _lessons = const <GrammarLesson>[];
  LearningProgressStore? _progress;
  _LessonFilter _filter = _LessonFilter.all;
  String _query = '';
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final lessons = await loadGrammarLessons();
      final progress = await LearningProgressStore.open();
      if (!mounted) return;
      setState(() {
        _lessons = lessons;
        _progress = progress;
        _loading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _openLesson(GrammarLesson lesson) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => LessonDetailScreen(
          lesson: lesson,
          initiallyCompleted: _progress?.isCompleted(lesson.id) ?? false,
        ),
      ),
    );
    if (!mounted) return;
    // SharedPreferences is a singleton, so the store already sees the update.
    setState(() {});
  }

  Future<void> _openWordExplorer() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const WordExplorerScreen()),
    );
  }

  List<GrammarLesson> get _visibleLessons {
    final query = _query.trim().toLowerCase();
    return _lessons.where((lesson) {
      final completed = _progress?.isCompleted(lesson.id) ?? false;
      if (_filter == _LessonFilter.completed && !completed) return false;
      if (_filter == _LessonFilter.remaining && completed) return false;
      if (query.isEmpty) return true;
      return lesson.titleEn.toLowerCase().contains(query) ||
          lesson.titleUr.contains(query) ||
          lesson.bodyEn.toLowerCase().contains(query) ||
          lesson.bodyUr.contains(query);
    }).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final completed = _progress?.completed.length ?? 0;
    final total = _lessons.length;
    final visible = _visibleLessons;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.learning('learning.title')),
        actions: <Widget>[
          IconButton(
            tooltip: context.learning('learning.wordExplorer'),
            icon: const Icon(Icons.manage_search_rounded),
            onPressed: _openWordExplorer,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _loading
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const CircularProgressIndicator(),
                  const SizedBox(height: 14),
                  Text(context.learning('learning.loading'), style: theme.textTheme.bodySmall),
                ],
              ),
            )
          : _failed
              ? NoorEmptyState(
                  title: context.learning('learning.title'),
                  message: context.learning('learning.failed'),
                  glyph: NoorGlyph.book,
                )
              : NoorPage(
                  scrollable: true,
                  maxWidth: 780,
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
                              theme.colorScheme.primaryContainer
                                  .withValues(alpha: noor.isDark ? 0.32 : 0.6),
                              noor.cardGradient.last,
                            ],
                          ),
                          child: Row(
                            children: <Widget>[
                              NoorProgressRing(
                                value: total == 0 ? 0 : completed / total,
                                size: 66,
                                strokeWidth: 6,
                                child: Text(
                                  '$completed/$total',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      context.learning('learning.lessons'),
                                      style: theme.textTheme.titleMedium?.copyWith(
                                        fontFamily: NoorFonts.heading,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      context.learning(
                                        'learning.completedCount',
                                        <String, String>{
                                          'done': '$completed',
                                          'total': '$total',
                                        },
                                      ),
                                      style: theme.textTheme.bodySmall,
                                    ),
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: <Widget>[
                                        _ExplorerChip(
                                          label: context.learning('learning.wordExplorer'),
                                          onTap: _openWordExplorer,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      TextField(
                        controller: _search,
                        onChanged: (value) => setState(() => _query = value),
                        decoration: InputDecoration(
                          hintText: context.learning('learning.searchHint'),
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _query.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: MaterialLocalizations.of(context).clearButtonTooltip,
                                  icon: const Icon(Icons.close_rounded),
                                  onPressed: () {
                                    _search.clear();
                                    setState(() => _query = '');
                                  },
                                ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _LessonFilter.values.map((filter) {
                          return ChoiceChip(
                            label: Text(_filterLabel(context, filter)),
                            selected: _filter == filter,
                            onSelected: (_) => setState(() => _filter = filter),
                          );
                        }).toList(growable: false),
                      ),
                      const SizedBox(height: 20),
                      NoorFadeRise(
                        delay: const Duration(milliseconds: 80),
                        child: SectionHeader(
                          title: context.learning('learning.lessons'),
                          subtitle: context.learning('learning.lessonsSubtitle'),
                          arabic: 'العربية',
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (visible.isEmpty)
                        NoorEmptyState(
                          title: context.learning('learning.lessons'),
                          message: context.learning('learning.noResults'),
                          glyph: NoorGlyph.rehal,
                        )
                      else
                        ...visible.asMap().entries.map((entry) {
                          final lesson = entry.value;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: NoorFadeRise(
                              delay: Duration(
                                milliseconds: 100 + entry.key.clamp(0, 8).toInt() * 30,
                              ),
                              child: _LessonTile(
                                index: _lessons.indexOf(lesson) + 1,
                                lesson: lesson,
                                completed: _progress?.isCompleted(lesson.id) ?? false,
                                onTap: () => _openLesson(lesson),
                              ),
                            ),
                          );
                        }),
                    ],
                  ),
                ),
    );
  }

  String _filterLabel(BuildContext context, _LessonFilter filter) {
    switch (filter) {
      case _LessonFilter.all:
        return context.learning('learning.all');
      case _LessonFilter.remaining:
        return context.learning('learning.remaining');
      case _LessonFilter.completed:
        return context.learning('learning.completed');
    }
  }
}

class _LessonTile extends StatelessWidget {
  const _LessonTile({
    required this.index,
    required this.lesson,
    required this.completed,
    required this.onTap,
  });

  final int index;
  final GrammarLesson lesson;
  final bool completed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final urdu = context.isUrduUi;
    final accent = completed ? noor.accent : noor.gold;
    return SoftCard(
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: accent.withValues(alpha: 0.14),
              border: Border.all(color: accent.withValues(alpha: 0.45)),
            ),
            child: Center(
              child: completed
                  ? Icon(Icons.check_rounded, size: 20, color: accent)
                  : Text(
                      '$index',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(lesson.title(urdu: urdu), style: theme.textTheme.titleSmall),
                const SizedBox(height: 3),
                Text(
                  lesson.body(urdu: urdu),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Icon(Icons.menu_book_rounded, size: 13, color: noor.goldInk),
                    const SizedBox(width: 4),
                    Text(
                      context.learning(
                        'learning.exampleCount',
                        <String, String>{'count': '${lesson.examples.length}'},
                      ),
                      style: theme.textTheme.labelSmall,
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(NoorRadii.pill),
                        ),
                        child: Text(
                          completed
                              ? context.learning('learning.done')
                              : context.learning('learning.notStarted'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Icon(
            Directionality.of(context) == TextDirection.rtl
                ? Icons.chevron_left_rounded
                : Icons.chevron_right_rounded,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

class _ExplorerChip extends StatelessWidget {
  const _ExplorerChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(NoorRadii.pill),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(NoorRadii.pill),
            border: Border.all(color: noor.gold.withValues(alpha: 0.4)),
            color: noor.gold.withValues(alpha: 0.08),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.travel_explore_rounded, size: 14, color: noor.goldInk),
              const SizedBox(width: 5),
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: noor.goldInk,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
