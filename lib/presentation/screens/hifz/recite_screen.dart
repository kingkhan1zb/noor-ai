import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/practice_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/quran_models.dart';
import '../../../data/models/user_models.dart';
import '../../../data/sources/transcription_client.dart';
import '../../../state/study_controller.dart';
import '../../widgets/noor_ornaments.dart';
import 'recite_diff.dart';

/// Recite a verse out loud, transcribe it with Whisper and compare what was
/// heard with the written ayah.
///
/// The comparison is an approximate word-level check ([diffRecitation]), not a
/// tajweed grade.
class ReciteScreen extends StatefulWidget {
  const ReciteScreen({super.key});

  @override
  State<ReciteScreen> createState() => _ReciteScreenState();
}

class _ReciteScreenState extends State<ReciteScreen> {
  final TranscriptionClient _transcription = TranscriptionClient();

  int _surahNumber = 112;
  int _ayahNumber = 1;
  String? _planId;
  bool _recording = false;
  bool _transcribing = false;
  ReciteDiffResult? _diff;

  @override
  void dispose() {
    unawaited(_disposeTranscription());
    super.dispose();
  }

  Future<void> _disposeTranscription() async {
    await _transcription.cancel();
    await _transcription.dispose();
  }

  bool get _busy => _recording || _transcribing;

  Verse? _verseFor(StudyController study) {
    final verses = study.quran.versesForSurah(_surahNumber);
    for (final verse in verses) {
      if (verse.numberInSurah == _ayahNumber) return verse;
    }
    return verses.isEmpty ? null : verses.first;
  }

  String _surahName(StudyController study, int surahNumber) {
    for (final surah in study.quran.surahs) {
      if (surah.number == surahNumber) return surah.englishName;
    }
    return '#$surahNumber';
  }

  String _planLabel(StudyController study, HifzPlan plan) =>
      '${_surahName(study, plan.surahNumber)} ${plan.startVerse}–${plan.endVerse}';

  void _select(int surahNumber, int ayahNumber) {
    if (_busy) return;
    setState(() {
      _surahNumber = surahNumber;
      _ayahNumber = ayahNumber;
      _planId = null;
      _diff = null;
    });
  }

  void _selectPlan(HifzPlan? plan) {
    if (plan == null || _busy) return;
    setState(() {
      _planId = plan.id;
      _surahNumber = plan.surahNumber;
      _ayahNumber = plan.startVerse;
      _diff = null;
    });
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String _errorText(TranscriptionException error) {
    final strings = context.strings;
    return switch (error.code) {
      TranscriptionError.unsupported => strings.practice(
        'practice.recite.unsupported',
      ),
      TranscriptionError.notConfigured => strings.practice(
        'practice.recite.notConfigured',
      ),
      TranscriptionError.permission => strings.practice(
        'practice.recite.permission',
      ),
      TranscriptionError.empty => strings.practice('practice.recite.empty'),
      TranscriptionError.network ||
      TranscriptionError.timeout => strings.practice('practice.recite.network'),
      TranscriptionError.failed => strings.practice(
        'practice.recite.failed',
        <String, Object>{'reason': error.message},
      ),
    };
  }

  Future<void> _startRecording() async {
    try {
      await _transcription.start();
      if (!mounted) {
        await _transcription.cancel();
        return;
      }
      setState(() {
        _recording = true;
        _diff = null;
      });
    } on TranscriptionException catch (error) {
      if (mounted) _showMessage(_errorText(error));
    }
  }

  Future<void> _stopAndCheck(Verse verse) async {
    setState(() {
      _recording = false;
      _transcribing = true;
    });
    try {
      final text = await _transcription.stopAndTranscribe(
        language: 'ar',
        prompt: verse.arabic,
      );
      if (!mounted) return;
      setState(() {
        _diff = diffRecitation(expected: verse.arabic, spoken: text);
      });
    } on TranscriptionException catch (error) {
      if (mounted) _showMessage(_errorText(error));
    } on Object catch (error) {
      if (mounted) {
        _showMessage(
          context.strings.practice('practice.recite.failed', <String, Object>{
            'reason': error,
          }),
        );
      }
    } finally {
      if (mounted) setState(() => _transcribing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final study = context.watch<StudyController>();
    final verse = study.quran.surahs.isEmpty ? null : _verseFor(study);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.strings.practice('practice.recite.title')),
      ),
      body: NoorPage(
        scrollable: true,
        maxWidth: 760,
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SectionHeader(
              title: context.strings.practice('practice.recite.title'),
              subtitle: context.strings.practice('practice.recite.subtitle'),
            ),
            const SizedBox(height: 12),
            if (study.quran.surahs.isEmpty)
              SoftCard(
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.menu_book_rounded,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        context.strings.practice('practice.recite.noQuran'),
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              )
            else ...<Widget>[
              _buildPicker(context, study),
              const SizedBox(height: 16),
              if (verse == null)
                SoftCard(
                  child: Text(
                    context.strings.practice('practice.recite.noVerse'),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                )
              else ...<Widget>[
                _buildVerseCard(context, study, verse),
                const SizedBox(height: 12),
                _buildRecorder(context, verse),
                if (_diff != null) ...<Widget>[
                  const SizedBox(height: 16),
                  _buildResult(context, _diff!),
                ],
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPicker(BuildContext context, StudyController study) {
    final strings = context.strings;
    final theme = Theme.of(context);
    final dueVerses = <Verse>[];
    for (final item in study.dueVerses()) {
      final verse = study.quran.verseByGlobalNumber(item.globalNumber);
      if (verse != null) dueVerses.add(verse);
    }
    final surahs = study.quran.surahs;
    SurahMeta? surah;
    for (final meta in surahs) {
      if (meta.number == _surahNumber) {
        surah = meta;
        break;
      }
    }
    surah ??= surahs.first;
    final ayahCount = surah.numberOfAyahs;
    HifzPlan? plan;
    for (final candidate in study.plans) {
      if (candidate.id == _planId) {
        plan = candidate;
        break;
      }
    }

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            strings.practice('practice.recite.chooseVerse'),
            style: theme.textTheme.titleSmall,
          ),
          if (dueVerses.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              strings.practice('practice.recite.due'),
              style: theme.textTheme.labelSmall,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final verse in dueVerses.take(8))
                  ActionChip(
                    label: Text(verse.reference),
                    onPressed: _busy
                        ? null
                        : () => _select(verse.surahNumber, verse.numberInSurah),
                  ),
              ],
            ),
          ],
          if (study.plans.isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              key: ValueKey<String?>('plan-$_planId'),
              initialValue: _planId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: strings.practice('practice.recite.fromPlan'),
              ),
              items: <DropdownMenuItem<String>>[
                for (final item in study.plans)
                  DropdownMenuItem<String>(
                    value: item.id,
                    child: Text(_planLabel(study, item)),
                  ),
              ],
              onChanged: _busy
                  ? null
                  : (value) {
                      for (final item in study.plans) {
                        if (item.id == value) {
                          _selectPlan(item);
                          return;
                        }
                      }
                    },
            ),
            if (plan != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  strings.practice(
                    'practice.recite.planRange',
                    <String, Object>{
                      'name': _planLabel(study, plan),
                      'start': plan.startVerse,
                      'end': plan.endVerse,
                    },
                  ),
                  style: theme.textTheme.bodySmall,
                ),
              ),
          ],
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: DropdownButtonFormField<int>(
                  key: ValueKey<int>(_surahNumber),
                  initialValue: surah.number,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: strings.practice('practice.recite.pickSurah'),
                  ),
                  items: <DropdownMenuItem<int>>[
                    for (final meta in surahs)
                      DropdownMenuItem<int>(
                        value: meta.number,
                        child: Text('${meta.number}. ${meta.englishName}'),
                      ),
                  ],
                  onChanged: _busy
                      ? null
                      : (value) {
                          if (value != null) _select(value, 1);
                        },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<int>(
                  key: ValueKey<int>(_ayahNumber),
                  initialValue: _ayahNumber,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: strings.practice('practice.recite.pickAyah'),
                  ),
                  items: <DropdownMenuItem<int>>[
                    for (var ayah = 1; ayah <= ayahCount; ayah++)
                      DropdownMenuItem<int>(value: ayah, child: Text('$ayah')),
                  ],
                  onChanged: _busy
                      ? null
                      : (value) {
                          if (value != null) _select(_surahNumber, value);
                        },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildVerseCard(
    BuildContext context,
    StudyController study,
    Verse verse,
  ) {
    final theme = Theme.of(context);
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              AyahMedallion(number: verse.numberInSurah, size: 32),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.strings.practice(
                    'practice.recite.verseRef',
                    <String, Object>{
                      'surah': _surahName(study, verse.surahNumber),
                      'ayah': verse.numberInSurah,
                    },
                  ),
                  style: theme.textTheme.titleSmall,
                ),
              ),
              if (_recording)
                Icon(
                  Icons.mic_rounded,
                  size: 18,
                  color: theme.colorScheme.error,
                ),
            ],
          ),
          const SizedBox(height: 10),
          const GoldRule(),
          const SizedBox(height: 12),
          Directionality(
            textDirection: TextDirection.rtl,
            child: Text(
              verse.arabic,
              textAlign: TextAlign.right,
              textScaler: MediaQuery.textScalerOf(context)
                  .clamp(maxScaleFactor: 2),
              style: TextStyle(
                fontFamily: NoorFonts.quran,
                fontFamilyFallback: const <String>[NoorFonts.quranFallback],
                fontSize: 26,
                height: 2.1,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecorder(BuildContext context, Verse verse) {
    final strings = context.strings;
    final theme = Theme.of(context);
    if (!_transcription.supported || !_transcription.configured) {
      return SoftCard(
        child: Row(
          children: <Widget>[
            Icon(
              Icons.mic_off_rounded,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _transcription.supported
                    ? strings.practice('practice.recite.notConfigured')
                    : strings.practice('practice.recite.unsupported'),
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      );
    }
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          FilledButton.icon(
            onPressed: _transcribing
                ? null
                : _recording
                ? () => unawaited(_stopAndCheck(verse))
                : () => unawaited(_startRecording()),
            icon: Icon(_recording ? Icons.stop_rounded : Icons.mic_rounded),
            label: Text(
              _transcribing
                  ? strings.practice('practice.recite.transcribing')
                  : _recording
                  ? strings.practice('practice.recite.stop')
                  : strings.practice('practice.recite.record'),
            ),
          ),
          if (_recording) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              strings.practice('practice.recite.listening'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildResult(BuildContext context, ReciteDiffResult diff) {
    final strings = context.strings;
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final percent = (diff.accuracy * 100).round();
    final lapis = noor.isDark ? NoorColors.lapisLight : NoorColors.lapis;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      borderColor: noor.gold.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              NoorProgressRing(
                value: diff.accuracy,
                size: 58,
                strokeWidth: 5,
                semanticLabel: strings.practice(
                  'practice.recite.accuracy',
                  <String, Object>{'percent': percent},
                ),
                child: Text('$percent%', style: theme.textTheme.labelSmall),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      strings.practice(
                        'practice.recite.accuracy',
                        <String, Object>{'percent': percent},
                      ),
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      strings.practice(
                        'practice.recite.matchedCount',
                        <String, Object>{
                          'count': diff.matched,
                          'total': diff.total,
                        },
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: <Widget>[
              _LegendDot(
                color: noor.goldInk,
                label: strings.practice('practice.recite.legendMatched'),
              ),
              _LegendDot(
                color: theme.colorScheme.error,
                label: strings.practice('practice.recite.legendMissing'),
              ),
              _LegendDot(
                color: lapis,
                label: strings.practice('practice.recite.legendReplaced'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Directionality(
            textDirection: TextDirection.rtl,
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                for (final word in diff.words) _WordResult(word: word),
              ],
            ),
          ),
          if (diff.extraWords.isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            Text(
              strings.practice('practice.recite.extraWords'),
              style: theme.textTheme.labelSmall,
            ),
            const SizedBox(height: 4),
            Directionality(
              textDirection: TextDirection.rtl,
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: <Widget>[
                  for (final word in diff.extraWords)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: lapis.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(NoorRadii.small),
                        border: Border.all(color: lapis.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        word,
                        style: TextStyle(
                          fontFamily: NoorFonts.quran,
                          fontFamilyFallback: const <String>[
                            NoorFonts.quranFallback,
                          ],
                          fontSize: 18,
                          height: 1.6,
                          color: lapis,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (diff.transcript.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            Text(
              strings.practice('practice.recite.transcript'),
              style: theme.textTheme.labelSmall,
            ),
            const SizedBox(height: 4),
            Text(diff.transcript, style: theme.textTheme.bodySmall),
          ],
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.35,
              ),
              borderRadius: BorderRadius.circular(NoorRadii.small),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    strings.practice('practice.recite.disclaimer'),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => setState(() => _diff = null),
            icon: const Icon(Icons.mic_rounded, size: 18),
            label: Text(strings.practice('practice.recite.tryAgain')),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: theme.textTheme.labelSmall),
      ],
    );
  }
}

class _WordResult extends StatelessWidget {
  const _WordResult({required this.word});

  final ReciteWordResult word;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final color = switch (word.status) {
      ReciteWordStatus.matched => noor.goldInk,
      ReciteWordStatus.missing => theme.colorScheme.error,
      ReciteWordStatus.replaced =>
        noor.isDark ? NoorColors.lapisLight : NoorColors.lapis,
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          word.expected,
          style: TextStyle(
            fontFamily: NoorFonts.quran,
            fontFamilyFallback: const <String>[NoorFonts.quranFallback],
            fontSize: 26,
            height: 1.7,
            color: color,
          ),
        ),
        if (word.status == ReciteWordStatus.replaced && word.spoken != null)
          Text(
            context.strings.practice(
              'practice.recite.spokenAs',
              <String, Object>{'word': word.spoken!},
            ),
            style: theme.textTheme.labelSmall?.copyWith(
              color: color.withValues(alpha: 0.85),
            ),
          ),
      ],
    );
  }
}
