import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/date_utils.dart';
import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/practice_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../data/sources/word_by_word_source.dart';
import '../../widgets/noor_ornaments.dart';
import 'vocab_srs.dart';

/// Spaced-repetition flashcards over the most frequent Qur'an words.
///
/// The deck is aggregated from `assets/quran/word_by_word.json` through
/// [WordByWordSource]; scheduling state is kept in SharedPreferences.
class VocabularyScreen extends StatefulWidget {
  const VocabularyScreen({super.key});

  @override
  State<VocabularyScreen> createState() => _VocabularyScreenState();
}

class _VocabularyScreenState extends State<VocabularyScreen> {
  static const String _srsKey = 'noor_vocab_srs_v1';
  static const String _streakKey = 'noor_vocab_streak_v1';
  static const String _lastDayKey = 'noor_vocab_last_day_v1';
  static const int _sessionSize = 20;

  final WordByWordSource _source = WordByWordSource();

  bool _loading = true;
  bool _error = false;
  List<VocabCard> _deck = const <VocabCard>[];
  Map<String, VocabCardState> _states = <String, VocabCardState>{};
  List<VocabCard> _session = const <VocabCard>[];
  int _index = 0;
  bool _revealed = false;
  int _streak = 0;
  String? _lastDay;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Map<String, VocabCardState> _readStates(SharedPreferences prefs) {
    final raw = prefs.getString(_srsKey);
    if (raw == null || raw.isEmpty) return <String, VocabCardState>{};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return <String, VocabCardState>{
        for (final entry in decoded.entries)
          entry.key: VocabCardState.fromJson(
            entry.value as Map<String, dynamic>,
          ),
      };
    } on Object {
      return <String, VocabCardState>{};
    }
  }

  Future<void> _load() async {
    try {
      SharedPreferences? prefs;
      try {
        prefs = await SharedPreferences.getInstance();
      } on Object {
        prefs = null;
      }
      await _source.load();
      final now = DateTime.now();
      final deck = buildVocabDeck(_source.allWords);
      final states = prefs == null
          ? <String, VocabCardState>{}
          : _readStates(prefs);
      final session = dueSession(deck, states, now, size: _sessionSize);
      if (!mounted) return;
      setState(() {
        _deck = deck;
        _states = states;
        _session = session;
        _streak = prefs?.getInt(_streakKey) ?? 0;
        _lastDay = prefs?.getString(_lastDayKey);
        _loading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = true;
      });
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _srsKey,
        jsonEncode(<String, dynamic>{
          for (final entry in _states.entries) entry.key: entry.value.toJson(),
        }),
      );
      await prefs.setInt(_streakKey, _streak);
      final lastDay = _lastDay;
      if (lastDay != null) await prefs.setString(_lastDayKey, lastDay);
    } on Object {
      // Preferences are unavailable in tests: the session still works.
    }
  }

  void _grade(VocabGrade grade) {
    if (_index >= _session.length) return;
    final card = _session[_index];
    final now = DateTime.now();
    final next = (_states[card.key] ?? VocabCardState.initial(now)).review(
      grade,
      now,
    );
    final streak = advanceStreak(streak: _streak, lastDay: _lastDay, now: now);
    setState(() {
      _states = <String, VocabCardState>{..._states, card.key: next};
      _index += 1;
      _revealed = false;
      _streak = streak;
      _lastDay = dayKey(now);
    });
    unawaited(_persist());
  }

  void _restart() {
    setState(() {
      _session = dueSession(_deck, _states, DateTime.now(), size: _sessionSize);
      _index = 0;
      _revealed = false;
    });
  }

  int get _learned =>
      _states.values.where((state) => state.repetitions > 0).length;

  int get _dueCount {
    final now = DateTime.now();
    return _deck.where((card) {
      final state = _states[card.key];
      return state != null && state.isDue(now);
    }).length;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.strings.practice('practice.vocab.title')),
      ),
      body: _loading
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const CircularProgressIndicator(),
                  const SizedBox(height: 12),
                  Text(context.strings.practice('practice.vocab.loading')),
                ],
              ),
            )
          : _error
          ? NoorPage(
              child: NoorEmptyState(
                title: context.strings.practice('practice.vocab.title'),
                message: context.strings.practice('practice.vocab.loadError'),
                glyph: NoorGlyph.book,
                action: OutlinedButton.icon(
                  onPressed: () {
                    setState(() {
                      _loading = true;
                      _error = false;
                    });
                    unawaited(_load());
                  },
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(
                    context.strings.practice('practice.vocab.restart'),
                  ),
                ),
              ),
            )
          : _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final strings = context.strings;
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final finished = _session.isEmpty || _index >= _session.length;
    return NoorPage(
      scrollable: true,
      maxWidth: 720,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SectionHeader(
            title: strings.practice('practice.vocab.title'),
            subtitle: strings.practice('practice.vocab.subtitle'),
          ),
          const SizedBox(height: 12),
          SoftCard(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: _StatTile(
                    value: '$_learned',
                    label: strings.practice('practice.vocab.learned'),
                    color: noor.accent,
                    glyph: Icons.school_rounded,
                  ),
                ),
                Expanded(
                  child: _StatTile(
                    value: '$_dueCount',
                    label: strings.practice('practice.vocab.dueToday'),
                    color: noor.goldInk,
                    glyph: Icons.schedule_rounded,
                  ),
                ),
                Expanded(
                  child: _StatTile(
                    value: '$_streak',
                    label: strings.practice('practice.vocab.streak'),
                    color: theme.colorScheme.primary,
                    glyph: Icons.local_fire_department_rounded,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SectionHeader(
            title: strings.practice('practice.vocab.session'),
            subtitle: strings.practice(
              'practice.vocab.deckSize',
              <String, Object>{'count': _deck.length},
            ),
            trailing: _session.isEmpty
                ? null
                : NoorBadge(
                    label: strings.practice(
                      'practice.vocab.progress',
                      <String, Object>{
                        'index': (_index + 1).clamp(1, _session.length),
                        'total': _session.length,
                      },
                    ),
                    glyph: NoorGlyph.star8,
                  ),
          ),
          const SizedBox(height: 12),
          if (finished) _buildSummary(context) else _buildCard(context),
        ],
      ),
    );
  }

  Widget _buildSummary(BuildContext context) {
    final strings = context.strings;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          NoorEmptyState(
            title: _session.isEmpty
                ? strings.practice('practice.vocab.emptyTitle')
                : strings.practice('practice.vocab.sessionDone'),
            message: _session.isEmpty
                ? strings.practice('practice.vocab.emptyBody')
                : strings.practice(
                    'practice.vocab.sessionDoneBody',
                    <String, Object>{'count': _session.length},
                  ),
            glyph: NoorGlyph.star8,
          ),
          FilledButton.icon(
            onPressed: _restart,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(strings.practice('practice.vocab.restart')),
          ),
        ],
      ),
    );
  }

  Widget _buildCard(BuildContext context) {
    final strings = context.strings;
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final card = _session[_index];
    final progress = _session.isEmpty ? 0.0 : _index / _session.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ClipRRect(
          borderRadius: BorderRadius.circular(NoorRadii.pill),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 5,
            backgroundColor: theme.colorScheme.outline.withValues(alpha: 0.2),
          ),
        ),
        const SizedBox(height: 12),
        SoftCard(
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 24),
          borderColor: noor.gold.withValues(alpha: 0.35),
          onTap: _revealed ? null : () => setState(() => _revealed = true),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Directionality(
                textDirection: TextDirection.rtl,
                child: Text(
                  card.arabic,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: NoorFonts.quran,
                    fontFamilyFallback: const <String>[NoorFonts.quranFallback],
                    fontSize: 46,
                    height: 1.9,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
              if (!_revealed) ...<Widget>[
                const SizedBox(height: 18),
                FilledButton.tonalIcon(
                  onPressed: () => setState(() => _revealed = true),
                  icon: const Icon(Icons.visibility_rounded),
                  label: Text(strings.practice('practice.vocab.reveal')),
                ),
              ] else ...<Widget>[
                const SizedBox(height: 10),
                const GoldRule(),
                if (card.transliteration.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 14),
                  Text(
                    strings.practice('practice.vocab.transliteration'),
                    style: theme.textTheme.labelSmall,
                    textAlign: TextAlign.center,
                  ),
                  Text(
                    card.transliteration,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontStyle: FontStyle.italic,
                      color: noor.goldInk,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  strings.practice('practice.vocab.meaning'),
                  style: theme.textTheme.labelSmall,
                  textAlign: TextAlign.center,
                ),
                Text(
                  card.meaning,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    NoorBadge(
                      label: strings.practice(
                        'practice.vocab.occurrences',
                        <String, Object>{'count': card.count},
                      ),
                      glyph: NoorGlyph.beads,
                    ),
                    if (card.exampleReference.isNotEmpty)
                      NoorBadge(
                        label: strings.practice(
                          'practice.vocab.example',
                          <String, Object>{'reference': card.exampleReference},
                        ),
                        glyph: NoorGlyph.book,
                        tint: noor.accent,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (_revealed) ...<Widget>[
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final stacked =
                  constraints.maxWidth < 330 ||
                  MediaQuery.textScalerOf(context).scale(1) > 1.3;
              final again = OutlinedButton(
                onPressed: () => _grade(VocabGrade.again),
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.colorScheme.error,
                ),
                child: Text(strings.practice('practice.vocab.again')),
              );
              final good = FilledButton(
                onPressed: () => _grade(VocabGrade.good),
                child: Text(strings.practice('practice.vocab.good')),
              );
              final easy = FilledButton.tonal(
                onPressed: () => _grade(VocabGrade.easy),
                child: Text(strings.practice('practice.vocab.easy')),
              );
              if (stacked) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    good,
                    const SizedBox(height: 8),
                    easy,
                    const SizedBox(height: 8),
                    again,
                  ],
                );
              }
              return Row(
                children: <Widget>[
                  Expanded(child: again),
                  const SizedBox(width: 8),
                  Expanded(child: good),
                  const SizedBox(width: 8),
                  Expanded(child: easy),
                ],
              );
            },
          ),
        ],
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.value,
    required this.label,
    required this.color,
    required this.glyph,
  });

  final String value;
  final String label;
  final Color color;
  final IconData glyph;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: <Widget>[
        Icon(glyph, size: 20, color: color),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontFamily: NoorFonts.heading,
            fontSize: 24,
            fontWeight: FontWeight.w700,
            height: 1,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          style: theme.textTheme.labelSmall,
        ),
      ],
    );
  }
}
