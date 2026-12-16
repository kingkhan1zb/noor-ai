import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/l10n/hifz_strings.dart';
import '../../../core/l10n/noor_l10n.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../core/theme/noor_motion.dart';
import '../../../data/models/quran_models.dart';
import '../../../data/models/user_models.dart';
import '../../../state/audio_controller.dart';
import '../../../state/study_controller.dart';
import '../../widgets/noor_ornaments.dart';

/// How a verse is presented during a Hifz practice session.
enum HifzTestMode { firstWords, listen, hidden, peek }

extension HifzTestModeL10n on HifzTestMode {
  String label(NoorStrings strings) => switch (this) {
    HifzTestMode.firstWords => strings.hifz('hifz.mode.firstWords'),
    HifzTestMode.listen => strings.hifz('hifz.mode.listen'),
    HifzTestMode.hidden => strings.hifz('hifz.mode.hidden'),
    HifzTestMode.peek => strings.hifz('hifz.mode.peek'),
  };

  String hint(NoorStrings strings) => switch (this) {
    HifzTestMode.firstWords => strings.hifz('hifz.mode.firstWordsHint'),
    HifzTestMode.listen => strings.hifz('hifz.mode.listenHint'),
    HifzTestMode.hidden => strings.hifz('hifz.mode.hiddenHint'),
    HifzTestMode.peek => strings.hifz('hifz.mode.peekHint'),
  };
}

/// A guided practice/test session over memorised verses.
///
/// Each verse is shown in one of three recall modes, the full Arabic text is
/// revealed on request, a self-grade is recorded through [StudyController],
/// and the session closes with a summary of recalled and needs-review verses.
class HifzTestScreen extends StatefulWidget {
  const HifzTestScreen({super.key, required this.verses, this.title});

  /// Verses to practise, usually [StudyController.dueVerses] or the
  /// memorised verses belonging to a single plan.
  final List<MemorizedVerse> verses;

  final String? title;

  @override
  State<HifzTestScreen> createState() => _HifzTestScreenState();
}

class _HifzTestScreenState extends State<HifzTestScreen> {
  late final List<MemorizedVerse> _verses;
  final List<_SessionAttempt> _attempts = <_SessionAttempt>[];

  int _index = 0;
  HifzTestMode _mode = HifzTestMode.firstWords;
  bool _revealed = false;
  bool _peekHidden = false;
  bool _busy = false;
  int _playedVerses = 0;

  @override
  void initState() {
    super.initState();
    _verses = List<MemorizedVerse>.unmodifiable(widget.verses);
  }

  MemorizedVerse? get _current =>
      _index >= 0 && _index < _verses.length ? _verses[_index] : null;

  bool get _finished => _index >= _verses.length;

  Verse? _quranVerse(StudyController study, MemorizedVerse verse) {
    final direct = study.quran.verseByGlobalNumber(verse.globalNumber);
    if (direct != null) return direct;
    for (final candidate in study.quran.versesForSurah(verse.surahNumber)) {
      if (candidate.numberInSurah == verse.verseNumber) return candidate;
    }
    return null;
  }

  String _surahName(
    StudyController study,
    int surahNumber,
    NoorStrings strings,
  ) {
    for (final surah in study.quran.surahs) {
      if (surah.number == surahNumber) return surah.englishName;
    }
    return strings.hifz('hifz.surahFallback', <String, Object>{
      'number': surahNumber,
    });
  }

  String _firstWords(String arabic) {
    final words = arabic
        .split(RegExp(r'\s+'))
        .where((word) => word.trim().isNotEmpty)
        .toList(growable: false);
    if (words.length <= 3) return arabic;
    return '${words.take(3).join(' ')} …';
  }

  void _selectMode(HifzTestMode mode) {
    if (mode == _mode) return;
    setState(() {
      _mode = mode;
      _revealed = false;
      _peekHidden = false;
    });
    if (mode == HifzTestMode.listen) unawaited(_playCurrentVerse());
  }

  /// Reads the shared player when the app provides one; tests can mount this
  /// screen without an [AudioController].
  AudioController? _audioOf(BuildContext context) {
    try {
      return context.read<AudioController>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  /// Plays the current verse for the "Listen & recall" mode and counts it.
  Future<void> _playCurrentVerse() async {
    final verse = _current;
    if (verse == null) return;
    final study = context.read<StudyController>();
    final quranVerse = _quranVerse(study, verse);
    if (quranVerse == null) return;
    final audio = _audioOf(context);
    if (audio == null) return;
    await audio.playVerse(quranVerse);
    if (!mounted) return;
    setState(() => _playedVerses++);
  }

  void _reveal() {
    setState(() {
      if (_mode == HifzTestMode.peek) {
        _peekHidden = false;
      } else {
        _revealed = true;
      }
    });
  }

  void _togglePeek() => setState(() => _peekHidden = !_peekHidden);

  void _skip() {
    setState(() {
      _index += 1;
      _revealed = false;
      _peekHidden = false;
    });
  }

  void _restart() {
    setState(() {
      _index = 0;
      _attempts.clear();
      _playedVerses = 0;
      _revealed = false;
      _peekHidden = false;
    });
  }

  Future<void> _grade(StudyController study, {required bool recalled}) async {
    final verse = _current;
    if (verse == null || _busy) return;
    // Practise-again keeps the original snapshot, so prefer the latest stored
    // record to keep the spaced-revision step accurate.
    final latest = study.memorizedVerses.firstWhere(
      (candidate) => candidate.globalNumber == verse.globalNumber,
      orElse: () => verse,
    );
    setState(() => _busy = true);
    try {
      await study.applyRevisionResult(latest, recalled: recalled);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.strings.hifz('hifz.test.saveError', <String, Object>{
              'error': error,
            }),
          ),
        ),
      );
      return;
    }
    if (!mounted) return;
    setState(() {
      _attempts.add(
        _SessionAttempt(
          verse: latest,
          recalled: recalled,
          surahName: _surahName(study, latest.surahNumber, context.strings),
        ),
      );
      _busy = false;
      _index += 1;
      _revealed = false;
      _peekHidden = false;
    });
    if (_mode == HifzTestMode.listen) unawaited(_playCurrentVerse());
  }

  @override
  Widget build(BuildContext context) {
    final study = context.watch<StudyController>();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title ?? context.strings.hifz('hifz.practiceTitle')),
        actions: <Widget>[
          IconButton(
            tooltip: context.strings.hifz('hifz.test.close'),
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _verses.isEmpty
          ? NoorPage(
              child: NoorEmptyState(
                title: context.strings.hifz('hifz.test.emptyTitle'),
                message: context.strings.hifz('hifz.test.emptyMessage'),
                glyph: NoorGlyph.hifz,
                action: OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_back_rounded),
                  label: Text(context.strings.hifz('hifz.test.back')),
                ),
              ),
            )
          : NoorPage(
              scrollable: true,
              maxWidth: 760,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _buildHeader(context),
                  const SizedBox(height: 16),
                  if (_finished)
                    _buildSummary(context)
                  else ...<Widget>[
                    _buildModeSelector(context),
                    const SizedBox(height: 16),
                    _buildPractice(context, study),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final theme = Theme.of(context);
    final progress = _verses.isEmpty ? 0.0 : _index / _verses.length;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(
        children: <Widget>[
          NoorProgressRing(
            value: progress,
            size: 52,
            strokeWidth: 5,
            semanticLabel: context.strings.hifz(
              'hifz.test.progress',
              <String, Object>{'percent': (progress * 100).round()},
            ),
            child: Text(
              '$_index/${_verses.length}',
              style: theme.textTheme.labelSmall,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  _finished
                      ? context.strings.hifz('hifz.test.sessionComplete')
                      : context.strings.hifz(
                          'hifz.test.verseOfTotal',
                          <String, Object>{
                            'index': _index + 1,
                            'total': _verses.length,
                          },
                        ),
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  _mode.hint(context.strings),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeSelector(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: HifzTestMode.values
          .map(
            (mode) => ChoiceChip(
              label: Text(mode.label(context.strings)),
              selected: mode == _mode,
              onSelected: (_) => _selectMode(mode),
            ),
          )
          .toList(growable: false),
    );
  }

  Widget _buildPractice(BuildContext context, StudyController study) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final verse = _current!;
    final quranVerse = _quranVerse(study, verse);
    final surahName = _surahName(study, verse.surahNumber, context.strings);
    final needsWork = verse.state == VerseMemoryState.needsReview;
    final canGrade = _mode == HifzTestMode.peek ? !_peekHidden : _revealed;

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              AyahMedallion(number: verse.verseNumber, size: 34),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(surahName, style: theme.textTheme.titleSmall),
                    Text(
                      context.strings.hifz('hifz.test.ayah', <String, Object>{
                        'number': verse.verseNumber,
                      }),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              NoorBadge(
                label: _stateLabel(context, verse.state),
                glyph: needsWork ? NoorGlyph.bookmark : NoorGlyph.star8,
                tint: needsWork ? theme.colorScheme.error : noor.goldInk,
              ),
            ],
          ),
          const SizedBox(height: 12),
          const GoldRule(),
          const SizedBox(height: 16),
          if (quranVerse == null)
            _buildMissingVerse(context)
          else ...<Widget>[
            AnimatedSwitcher(
              duration: noorReduceMotion(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 240),
              child: KeyedSubtree(
                key: ValueKey<String>(
                  '$_index-${_mode.name}-$_revealed-$_peekHidden',
                ),
                child: _buildVerseBody(
                  context,
                  theme: theme,
                  quranVerse: quranVerse,
                  surahName: surahName,
                  verseNumber: verse.verseNumber,
                ),
              ),
            ),
            if (_mode == HifzTestMode.peek) ...<Widget>[
              const SizedBox(height: 6),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  onPressed: _togglePeek,
                  icon: Icon(
                    _peekHidden
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded,
                    size: 18,
                  ),
                  label: Text(
                    _peekHidden
                        ? context.strings.hifz('hifz.test.showText')
                        : context.strings.hifz('hifz.test.hideText'),
                  ),
                ),
              ),
            ],
            if (_mode == HifzTestMode.listen) ...<Widget>[
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  OutlinedButton.icon(
                    onPressed: () => unawaited(_playCurrentVerse()),
                    icon: const Icon(Icons.replay_rounded, size: 18),
                    label: Text(context.strings.hifz('hifz.test.replayAyah')),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      context.strings.hifz('hifz.test.playedCount', <String, Object>{
                        'count': _playedVerses,
                      }),
                      style: theme.textTheme.labelSmall,
                      textAlign: TextAlign.end,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            _buildControls(context, study, canGrade: canGrade),
          ],
        ],
      ),
    );
  }

  Widget _buildVerseBody(
    BuildContext context, {
    required ThemeData theme,
    required Verse quranVerse,
    required String surahName,
    required int verseNumber,
  }) {
    final arabic = quranVerse.arabic;
    return switch (_mode) {
      HifzTestMode.firstWords =>
        _revealed
            ? _arabicText(context, arabic)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _arabicText(context, _firstWords(arabic)),
                  const SizedBox(height: 6),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Text(
                      context.strings.hifz('hifz.test.openingWords'),
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
                ],
              ),
      HifzTestMode.listen =>
        _revealed
            ? _arabicText(context, arabic)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _arabicText(context, _firstWords(arabic)),
                  const SizedBox(height: 6),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Text(
                      context.strings.hifz('hifz.test.listenThenRecall'),
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
                ],
              ),
      HifzTestMode.hidden =>
        _revealed
            ? _arabicText(context, arabic)
            : _buildHiddenPlaceholder(
                context,
                surahName: surahName,
                verseNumber: verseNumber,
                message: context.strings.hifz('hifz.test.recallThenReveal'),
              ),
      HifzTestMode.peek =>
        _peekHidden
            ? _buildHiddenPlaceholder(
                context,
                surahName: surahName,
                verseNumber: verseNumber,
                message: context.strings.hifz('hifz.test.textHidden'),
              )
            : _arabicText(context, arabic),
    };
  }

  Widget _arabicText(BuildContext context, String text) {
    final theme = Theme.of(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Text(
        text,
        textAlign: TextAlign.right,
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 2),
        style: TextStyle(
          fontFamily: NoorFonts.quran,
          fontFamilyFallback: const <String>[NoorFonts.quranFallback],
          fontSize: 28,
          height: 2.05,
          color: theme.colorScheme.onSurface,
        ),
      ),
    );
  }

  Widget _buildHiddenPlaceholder(
    BuildContext context, {
    required String surahName,
    required int verseNumber,
    required String message,
  }) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(
          alpha: 0.35,
        ),
        borderRadius: BorderRadius.circular(NoorRadii.medium),
        border: Border.all(color: noor.gold.withValues(alpha: 0.18)),
      ),
      child: Column(
        children: <Widget>[
          AyahMedallion(number: verseNumber, size: 42),
          const SizedBox(height: 10),
          Text(
            context.strings.hifz('hifz.test.surahAyah', <String, Object>{
              'surah': surahName,
              'ayah': verseNumber,
            }),
            style: theme.textTheme.titleSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            message,
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildMissingVerse(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return Column(
      children: <Widget>[
        const SizedBox(height: 8),
        NoorIcon(NoorGlyph.book, size: 36, color: noor.goldInk),
        const SizedBox(height: 10),
        Text(
          context.strings.hifz('hifz.test.missingVerse'),
          style: theme.textTheme.bodyMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: _skip,
          child: Text(context.strings.hifz('hifz.test.skip')),
        ),
      ],
    );
  }

  Widget _buildControls(
    BuildContext context,
    StudyController study, {
    required bool canGrade,
  }) {
    if (!canGrade) {
      return FilledButton.icon(
        onPressed: _reveal,
        icon: const Icon(Icons.visibility_rounded),
        label: Text(context.strings.hifz('hifz.test.reveal')),
      );
    }
    final needsReview = OutlinedButton.icon(
      onPressed: _busy ? null : () => _grade(study, recalled: false),
      icon: const Icon(Icons.replay_rounded, size: 18),
      label: Text(context.strings.hifz('hifz.test.needsReview')),
    );
    final recalled = FilledButton.icon(
      onPressed: _busy ? null : () => _grade(study, recalled: true),
      icon: const Icon(Icons.check_rounded, size: 18),
      label: Text(context.strings.hifz('hifz.test.recalled')),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked =
            constraints.maxWidth < 320 ||
            MediaQuery.textScalerOf(context).scale(1) > 1.3;
        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              recalled,
              const SizedBox(height: 8),
              needsReview,
            ],
          );
        }
        return Row(
          children: <Widget>[
            Expanded(child: needsReview),
            const SizedBox(width: 12),
            Expanded(child: recalled),
          ],
        );
      },
    );
  }

  Widget _buildSummary(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final total = _attempts.length;
    final recalledCount = _attempts.where((attempt) => attempt.recalled).length;
    final needsReview = _attempts
        .where((attempt) => !attempt.recalled)
        .toList(growable: false);

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Center(
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: noor.gold.withValues(alpha: 0.14),
                border: Border.all(color: noor.gold.withValues(alpha: 0.35)),
              ),
              child: Center(
                child: NoorIcon(
                  needsReview.isEmpty ? NoorGlyph.star8 : NoorGlyph.lantern,
                  size: 30,
                  color: noor.goldInk,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            needsReview.isEmpty
                ? context.strings.hifz('hifz.test.summaryPerfect')
                : context.strings.hifz('hifz.test.sessionComplete'),
            style: theme.textTheme.headlineSmall?.copyWith(
              fontFamily: NoorFonts.heading,
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            total == 0
                ? context.strings.hifz('hifz.test.noneGraded')
                : total == 1
                ? context.strings.hifz(
                    'hifz.test.practisedOne',
                    <String, Object>{'count': total},
                  )
                : context.strings.hifz(
                    'hifz.test.practisedMany',
                    <String, Object>{'count': total},
                  ),
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              Expanded(
                child: _SummaryStat(
                  value: recalledCount,
                  label: context.strings.hifz('hifz.test.recalled'),
                  glyph: NoorGlyph.star8,
                  color: noor.accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _SummaryStat(
                  value: needsReview.length,
                  label: context.strings.hifz('hifz.test.needsReview'),
                  glyph: NoorGlyph.bookmark,
                  color: theme.colorScheme.error,
                ),
              ),
            ],
          ),
          if (needsReview.isNotEmpty) ...<Widget>[
            const SizedBox(height: 20),
            const GoldRule(),
            const SizedBox(height: 14),
            SectionHeader(
              title: context.strings.hifz('hifz.test.needsReview'),
              subtitle: context.strings.hifz('hifz.test.revisit'),
              trailing: NoorBadge(
                label: '${needsReview.length}',
                glyph: NoorGlyph.bookmark,
                tint: theme.colorScheme.error,
              ),
            ),
            const SizedBox(height: 8),
            ...needsReview.map(
              (attempt) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: <Widget>[
                    NoorIcon(
                      NoorGlyph.bookmark,
                      size: 15,
                      color: theme.colorScheme.error,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        attempt.surahName,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    Text(
                      '${attempt.verse.surahNumber}:${attempt.verse.verseNumber}',
                      style: theme.textTheme.labelMedium,
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 22),
          LayoutBuilder(
            builder: (context, constraints) {
              final stacked =
                  constraints.maxWidth < 320 ||
                  MediaQuery.textScalerOf(context).scale(1) > 1.3;
              final exit = OutlinedButton(
                onPressed: () => Navigator.of(context).maybePop(),
                child: Text(context.strings.hifz('hifz.test.exit')),
              );
              final restart = FilledButton.icon(
                onPressed: _restart,
                icon: const Icon(Icons.refresh_rounded),
                label: Text(context.strings.hifz('hifz.test.practiseAgain')),
              );
              if (stacked) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[restart, const SizedBox(height: 8), exit],
                );
              }
              return Row(
                children: <Widget>[
                  Expanded(child: exit),
                  const SizedBox(width: 12),
                  Expanded(child: restart),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

String _stateLabel(BuildContext context, VerseMemoryState state) =>
    context.strings.hifz(
      state == VerseMemoryState.memorized
          ? 'hifz.state.memorized'
          : 'hifz.state.needsReview',
    );

class _SessionAttempt {
  const _SessionAttempt({
    required this.verse,
    required this.recalled,
    required this.surahName,
  });

  final MemorizedVerse verse;
  final bool recalled;
  final String surahName;
}

class _SummaryStat extends StatelessWidget {
  const _SummaryStat({
    required this.value,
    required this.label,
    required this.glyph,
    required this.color,
  });

  final int value;
  final String label;
  final NoorGlyph glyph;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(NoorRadii.medium),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Column(
        children: <Widget>[
          NoorIcon(glyph, size: 20, color: color),
          const SizedBox(height: 6),
          Text(
            '$value',
            style: TextStyle(
              fontFamily: NoorFonts.heading,
              fontSize: 26,
              fontWeight: FontWeight.w700,
              height: 1,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.labelSmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
