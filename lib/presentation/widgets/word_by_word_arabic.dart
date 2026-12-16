import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/noor_l10n.dart';
import '../../core/l10n/practice_strings.dart';
import '../../core/l10n/reading_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../data/sources/word_by_word_source.dart';
import '../../state/audio_controller.dart';

/// The Arabic ayah rendered as individually tappable words.
///
/// Uses a [RichText] with one [TapGestureRecognizer] per word (owned and
/// disposed by the state, never created per build). The stored word list is
/// aligned to the verse text with [alignVerseWords]; words without a stored
/// entry still render and open the meaning sheet with the full verse list.
class WordByWordArabic extends StatefulWidget {
  const WordByWordArabic({
    super.key,
    required this.arabic,
    required this.entries,
    required this.style,
    required this.onWordTap,
    this.textScaler,
  });

  final String arabic;
  final List<WordByWordEntry> entries;
  final TextStyle style;
  final void Function(int index, String word) onWordTap;
  final TextScaler? textScaler;

  @override
  State<WordByWordArabic> createState() => _WordByWordArabicState();
}

class _WordByWordArabicState extends State<WordByWordArabic> {
  final List<TapGestureRecognizer> _recognizers = <TapGestureRecognizer>[];
  List<AlignedWord> _words = const <AlignedWord>[];

  @override
  void initState() {
    super.initState();
    _words = alignVerseWords(widget.arabic, widget.entries);
  }

  @override
  void didUpdateWidget(WordByWordArabic oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.arabic != widget.arabic || !identical(oldWidget.entries, widget.entries)) {
      _words = alignVerseWords(widget.arabic, widget.entries);
    }
  }

  void _ensureRecognizers(int count) {
    while (_recognizers.length > count) {
      _recognizers.removeLast().dispose();
    }
    while (_recognizers.length < count) {
      _recognizers.add(TapGestureRecognizer());
    }
  }

  @override
  void dispose() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _ensureRecognizers(_words.length);
    final spans = <InlineSpan>[];
    for (var i = 0; i < _words.length; i++) {
      final word = _words[i];
      _recognizers[i].onTap = () => widget.onWordTap(i, word.text);
      spans.add(TextSpan(text: word.text, recognizer: _recognizers[i]));
      if (i != _words.length - 1) spans.add(const TextSpan(text: ' '));
    }
    return RichText(
      textAlign: TextAlign.right,
      textDirection: TextDirection.rtl,
      textScaler: widget.textScaler ?? TextScaler.noScaling,
      text: TextSpan(style: widget.style, children: spans),
    );
  }
}

/// Compact sheet with one word's Arabic text, transliteration and meaning.
///
/// When the stored list and the verse text do not line up, the full stored
/// word list is shown as well so nothing is lost.
Future<void> showWordMeaningSheet(
  BuildContext context, {
  required String reference,
  required String arabic,
  required int wordIndex,
  required List<WordByWordEntry> entries,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => _WordMeaningSheet(
      reference: reference,
      arabic: arabic,
      wordIndex: wordIndex,
      entries: entries,
    ),
  );
}

class _WordMeaningSheet extends StatelessWidget {
  const _WordMeaningSheet({
    required this.reference,
    required this.arabic,
    required this.wordIndex,
    required this.entries,
  });

  final String reference;
  final String arabic;
  final int wordIndex;
  final List<WordByWordEntry> entries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final aligned = alignVerseWords(arabic, entries);
    final selected = wordIndex >= 0 && wordIndex < aligned.length ? aligned[wordIndex] : null;
    final entry = selected?.entry;
    final mismatched = aligned.length != entries.length;
    // Full verse word list for the mismatch fallback: every displayed token
    // paired with its stored meaning, plus stored entries the text has no
    // token for.
    final fullList = <WordByWordEntry>[
      for (final word in aligned)
        WordByWordEntry(
          arabic: word.text,
          meaning: word.entry?.meaning ?? '',
          transliteration: word.entry?.transliteration ?? '',
          audioPath: word.entry?.audioPath ?? '',
        ),
      if (entries.length > aligned.length) ...entries.sublist(aligned.length),
    ];

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsetsDirectional.fromSTEB(
          24,
          8,
          24,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(reference, style: theme.textTheme.titleLarge),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                color: noor.cardGradient.first,
                borderRadius: BorderRadius.circular(NoorRadii.medium),
                border: Border.all(color: noor.gold.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Directionality(
                      textDirection: TextDirection.rtl,
                      child: Text(
                        selected?.text ?? '',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontFamily: NoorFonts.quran,
                          fontFamilyFallback: const <String>[
                            NoorFonts.quranFallback,
                          ],
                          fontSize: 30,
                          height: 2,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                  if (entry?.audioUrl != null)
                    IconButton(
                      tooltip: context.strings.practice(
                        'practice.wordAudio.play',
                      ),
                      icon: const Icon(Icons.volume_up_rounded),
                      color: noor.goldInk,
                      onPressed: () => _playWord(context, entry!),
                    ),
                ],
              ),
            ),
            if (entry != null) ...<Widget>[
              if (entry.transliteration.isNotEmpty) ...<Widget>[
                const SizedBox(height: 16),
                _FieldLabel(text: context.reading('reading.wordTransliteration')),
                Text(
                  entry.transliteration,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontStyle: FontStyle.italic,
                    color: noor.goldInk,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              _FieldLabel(text: context.reading('reading.wordMeaning')),
              Text(entry.meaning, style: theme.textTheme.bodyLarge),
            ] else ...<Widget>[
              const SizedBox(height: 14),
              Text(
                context.reading('reading.wordNoMeaning'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (mismatched) ...<Widget>[
              const SizedBox(height: 20),
              Text(
                context.reading('reading.wordsMismatch'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              _FieldLabel(text: context.reading('reading.verseWords')),
              ...fullList.map(
                (item) => Padding(
                  padding: const EdgeInsetsDirectional.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        flex: 2,
                        child: Directionality(
                          textDirection: TextDirection.rtl,
                          child: Text(
                            item.arabic,
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              fontFamily: NoorFonts.quran,
                              fontFamilyFallback: <String>[NoorFonts.quranFallback],
                              fontSize: 20,
                              height: 1.8,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 3,
                        child: Text(
                          item.meaning,
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                      if (item.audioUrl != null)
                        IconButton(
                          tooltip: context.strings.practice(
                            'practice.wordAudio.play',
                          ),
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.volume_up_rounded, size: 18),
                          color: noor.goldInk,
                          onPressed: () => _playWord(context, item),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Plays one word's recitation clip through the shared audio controller.
///
/// The controller is optional (widget tests mount the sheet without one), and
/// entries without a stored path are ignored.
void _playWord(BuildContext context, WordByWordEntry entry) {
  final url = entry.audioUrl;
  if (url == null) return;
  AudioController? audio;
  try {
    audio = context.read<AudioController>();
  } on ProviderNotFoundException {
    audio = null;
  }
  if (audio == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.strings.practice('practice.wordAudio.unavailable')),
      ),
    );
    return;
  }
  unawaited(
    audio.playUrl(
      url,
      label: entry.transliteration.isNotEmpty
          ? entry.transliteration
          : entry.arabic,
    ),
  );
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 4),
      child: Text(
        text.toUpperCase(),
        style: theme.textTheme.labelSmall?.copyWith(
          letterSpacing: 1.1,
          fontWeight: FontWeight.w700,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
