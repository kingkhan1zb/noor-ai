import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/l10n/home_strings.dart';
import '../../../core/l10n/noor_l10n.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../core/theme/waveform_painter.dart';
import '../../../data/models/quran_models.dart';
import '../../../domain/entities/media.dart';
import '../../../state/audio_controller.dart';
import '../../../state/media_controller.dart';
import '../../../state/study_controller.dart';
import '../../widgets/noor_ornaments.dart';

/// A/B listening practice for one saved recording: toggle between your own
/// recitation (played from its signed storage URL through [AudioController])
/// and the reciter reference for a chosen ayah ([AudioController.playVerse]).
class CompareRecitationScreen extends StatefulWidget {
  const CompareRecitationScreen({
    super.key,
    required this.item,
    this.initialSurahNumber,
    this.initialVerseNumber,
  });

  final RecordingItem item;

  /// Optional starting ayah, e.g. the reader's last position.
  final int? initialSurahNumber;
  final int? initialVerseNumber;

  @override
  State<CompareRecitationScreen> createState() => _CompareRecitationScreenState();
}

class _CompareRecitationScreenState extends State<CompareRecitationScreen> {
  /// Label the [AudioController] shows while the user's recording plays.
  /// [AudioController.playUrl] clears the verse queue, so a null
  /// `currentReference` plus this label identifies the "A" side.
  static const String _mineLabel = 'compare:my-recitation';

  late int _surahNumber = widget.initialSurahNumber ?? 1;
  late int _verseNumber = widget.initialVerseNumber ?? 1;
  bool _loadingMine = false;

  Future<void> _playMine() async {
    if (_loadingMine) return;
    final media = context.read<MediaController>();
    final audio = context.read<AudioController>();
    setState(() => _loadingMine = true);
    try {
      final url = await media.signedUrl(widget.item);
      if (!mounted) return;
      if (url == null) {
        final message = media.error;
        if (message != null) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(message)));
        }
        return;
      }
      await audio.playUrl(url, label: _mineLabel);
    } finally {
      if (mounted) setState(() => _loadingMine = false);
    }
  }

  Future<void> _playReference(Verse? verse) async {
    if (verse == null) return;
    await context.read<AudioController>().playVerse(verse);
  }

  @override
  Widget build(BuildContext context) {
    final study = context.watch<StudyController>();
    final audio = context.watch<AudioController>();
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final strings = context.strings;

    final surahs = study.quran.surahs;
    final SurahMeta? surah = surahs.where((s) => s.number == _surahNumber).firstOrNull;
    final verses = surah == null ? const <Verse>[] : study.quran.versesForSurah(_surahNumber);
    // The starting ayah can come from the reader's last position, which may be
    // past the end of the selected surah: clamp instead of showing nothing.
    final int effectiveVerse = verses.isEmpty ? 1 : _verseNumber.clamp(1, verses.length).toInt();
    final verse = verses.where((v) => v.numberInSurah == effectiveVerse).firstOrNull;

    final String? referenceRef = verse == null ? null : '${verse.surahNumber}:${verse.numberInSurah}';
    final bool mineActive = audio.currentReference == null && audio.label == _mineLabel;
    final bool referenceActive = referenceRef != null && audio.currentReference == referenceRef;
    final bool minePlaying = mineActive && audio.playing;
    final bool referencePlaying = referenceActive && audio.playing;
    final String referenceLabel = verse == null
        ? strings.t('home.reciterReference')
        : '${surah?.englishName ?? strings.t('home.surahLabel')} ${verse.numberInSurah}';

    final String status;
    if (minePlaying) {
      status = strings.home('home.playingNow', <String, Object>{'name': strings.t('home.myRecitation')});
    } else if (referencePlaying) {
      status = strings.home('home.playingNow', <String, Object>{'name': referenceLabel});
    } else if (audio.playing) {
      status = strings.home('home.playingNow', <String, Object>{'name': audio.label});
    } else {
      status = strings.t('home.nothingPlaying');
    }

    return Scaffold(
      appBar: AppBar(title: Text(strings.t('home.compareTitle'))),
      body: NoorPage(
        scrollable: true,
        maxWidth: 760,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SoftCard(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 14),
              child: Row(
                children: <Widget>[
                  NoorIcon(NoorGlyph.microphone, size: 22, color: noor.goldInk),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          widget.item.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          strings.t('home.compareIntro'),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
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
                      NoorIcon(NoorGlyph.book, size: 19, color: noor.goldInk),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          strings.t('home.referenceAyah'),
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (surahs.isEmpty)
                    Text(
                      strings.t('home.compareQuranLoading'),
                      style: theme.textTheme.bodyMedium,
                    )
                  else
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: _surahNumber,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: strings.t('home.surahLabel'),
                            ),
                            items: <DropdownMenuItem<int>>[
                              for (final meta in surahs)
                                DropdownMenuItem<int>(
                                  value: meta.number,
                                  child: Text(
                                    '${meta.number}. ${meta.englishName}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (value) {
                              if (value == null) return;
                              setState(() {
                                _surahNumber = value;
                                _verseNumber = 1;
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            // Rebuild the field when the surah (and therefore
                            // the ayah list) changes.
                            key: ValueKey<int>(_surahNumber),
                            initialValue: verses.isEmpty
                                ? null
                                : effectiveVerse,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: strings.t('home.ayahLabel'),
                            ),
                            items: <DropdownMenuItem<int>>[
                              for (final item in verses)
                                DropdownMenuItem<int>(
                                  value: item.numberInSurah,
                                  child: Text('${item.numberInSurah}'),
                                ),
                            ],
                            onChanged: verses.isEmpty
                                ? null
                                : (value) {
                                    if (value == null) return;
                                    setState(() => _verseNumber = value);
                                  },
                          ),
                        ),
                      ],
                    ),
                  if (verse != null) ...<Widget>[
                    const SizedBox(height: 14),
                    GoldRule(),
                    const SizedBox(height: 10),
                    Directionality(
                      textDirection: TextDirection.rtl,
                      child: Text(
                        verse.arabic,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: NoorFonts.quran,
                          fontFamilyFallback: const <String>[NoorFonts.quranFallback],
                          fontSize: 19,
                          height: 2.0,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      verse.translation,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  child: _CompareSideCard(
                    title: strings.t('home.myRecitation'),
                    subtitle: widget.item.displayName,
                    glyph: NoorGlyph.microphone,
                    active: mineActive,
                    playing: minePlaying,
                    busy: _loadingMine,
                    onPressed: () {
                      if (minePlaying) {
                        audio.pause();
                      } else {
                        _playMine();
                      }
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _CompareSideCard(
                    title: strings.t('home.reciterReference'),
                    subtitle: referenceLabel,
                    glyph: NoorGlyph.headphones,
                    active: referenceActive,
                    playing: referencePlaying,
                    busy: false,
                    onPressed: verse == null
                        ? null
                        : () {
                            if (referencePlaying) {
                              audio.pause();
                            } else {
                              _playReference(verse);
                            }
                          },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SoftCard(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 8, 8),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 36,
                    height: 20,
                    child: audio.playing
                        ? AnimatedWaveform(
                            color: noor.gold,
                            secondaryColor: theme.colorScheme.primary,
                            active: true,
                            height: 20,
                            layers: 2,
                            strokeWidth: 1.4,
                          )
                        : Icon(
                            Icons.graphic_eq_rounded,
                            size: 20,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      status,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: audio.playing || mineActive || referenceActive
                        ? () => context.read<AudioController>().stop()
                        : null,
                    icon: const Icon(Icons.stop_circle_outlined, size: 18),
                    label: Text(strings.t('home.stop')),
                  ),
                ],
              ),
            ),
            if (audio.error != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                audio.error!,
                style: TextStyle(color: theme.colorScheme.error, fontSize: 12),
              ),
            ],
            const SizedBox(height: 16),
            SoftCard(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  NoorIcon(NoorGlyph.tajweed, size: 22, color: noor.goldInk),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          strings.t('home.compareHintTitle'),
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          strings.t('home.compareHint'),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompareSideCard extends StatelessWidget {
  const _CompareSideCard({
    required this.title,
    required this.subtitle,
    required this.glyph,
    required this.active,
    required this.playing,
    required this.busy,
    required this.onPressed,
  });

  final String title;
  final String subtitle;
  final NoorGlyph glyph;
  final bool active;
  final bool playing;
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final strings = context.strings;
    final tint = active ? noor.goldInk : theme.colorScheme.onSurfaceVariant;
    return SoftCard(
      padding: const EdgeInsets.all(14),
      borderColor: active ? noor.gold.withValues(alpha: 0.6) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              NoorIcon(glyph, size: 20, color: tint),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              IconButton.filledTonal(
                tooltip: playing ? strings.t('home.pause') : strings.t('home.play'),
                onPressed: busy ? null : onPressed,
                icon: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: playing
                    ? NoorBadge(
                        label: strings.t('home.playing'),
                        glyph: NoorGlyph.waveform,
                        tint: noor.goldInk,
                      )
                    : Text(
                        active ? strings.t('home.ready') : strings.t('home.tapToListen'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall,
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
