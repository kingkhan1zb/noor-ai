import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/date_utils.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../core/theme/waveform_painter.dart';
import '../../../data/models/quran_models.dart';
import '../../../state/audio_controller.dart';
import '../../../state/settings_controller.dart';
import '../../../state/study_controller.dart';
import '../../widgets/noor_ornaments.dart';

enum AuxDisplay { translation, transliteration, both, none }

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({
    super.key,
    required this.surahNumber,
    this.initialVerse,
  });

  final int surahNumber;
  final int? initialVerse;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  final ScrollController _scroll = ScrollController();
  AuxDisplay _aux = AuxDisplay.translation;
  bool _didJump = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _jumpToVerse(int verseNumber, int verseCount) {
    final index = (verseNumber - 1).clamp(0, verseCount - 1).toInt();
    if (_scroll.hasClients) _scroll.jumpTo(index * 210.0);
  }

  String _auxText(Verse verse) => switch (_aux) {
        AuxDisplay.translation => verse.translation,
        AuxDisplay.transliteration => verse.transliteration,
        AuxDisplay.both => '${verse.translation}\n\n${verse.transliteration}',
        AuxDisplay.none => '',
      };

  @override
  Widget build(BuildContext context) {
    final study = context.watch<StudyController>();
    final settings = context.watch<SettingsController>();
    final audio = context.watch<AudioController>();
    final night = settings.readerTheme == 'night';
    final page = night ? NoorColors.readerNightPage : NoorColors.readerDayPage;
    final readerSurface = night ? const Color(0xFF11241F) : NoorColors.paperWarm;
    final readerInk = night ? NoorColors.readerNightInk : NoorColors.readerDayInk;
    final readerMuted = night ? const Color(0xFFA8BCB2) : NoorColors.mutedInk;
    final gold = night ? NoorColors.goldLight : NoorColors.gold;
    final readerTheme = _readerTheme(
      night: night,
      page: page,
      surface: readerSurface,
      ink: readerInk,
      muted: readerMuted,
    );
    final meta = study.quran.surahs.where((s) => s.number == widget.surahNumber).firstOrNull;
    final verses = study.quran.versesForSurah(widget.surahNumber);

    if (!study.quranLoaded && study.error == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (meta == null || verses.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Reading')),
        body: Center(child: Text(study.error ?? 'This surah is not available in the bundled verified text.')),
      );
    }

    if (!_didJump && widget.initialVerse != null && verses.isNotEmpty) {
      _didJump = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _jumpToVerse(widget.initialVerse!, verses.length);
      });
    }

    return AnimatedTheme(
      data: readerTheme,
      duration: const Duration(milliseconds: 420),
      child: Scaffold(
        backgroundColor: page,
        appBar: AppBar(
          backgroundColor: page,
          title: Text(meta.englishName, maxLines: 1, overflow: TextOverflow.ellipsis),
          actions: <Widget>[
            IconButton(
              tooltip: 'Adjust text and theme',
              icon: const Icon(Icons.tune_rounded),
              onPressed: () => _showReaderSettings(context),
            ),
            IconButton(
              tooltip: 'Play a verse range',
              icon: const NoorIcon(NoorGlyph.headphones, size: 22),
              onPressed: () => _showRangeSheet(context, verses),
            ),
            PopupMenuButton<String>(
              tooltip: 'More options',
              onSelected: (value) {
                if (value == 'resume' && study.lastRead != null) {
                  _jumpToVerse(study.lastRead!.verseNumber, verses.length);
                }
                if (value == 'sources') _showSources(context);
              },
              itemBuilder: (context) => const <PopupMenuEntry<String>>[
                PopupMenuItem<String>(value: 'resume', child: Text('Jump to last read')),
                PopupMenuItem<String>(value: 'sources', child: Text('Verified data sources')),
              ],
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.5,
                child: SurahCartouche(
                arabicName: meta.arabicName,
                englishName: meta.englishName,
                metaLine:
                    '${meta.englishNameTranslation} · ${meta.numberOfAyahs} ayahs · ${meta.revelationType} · ${meta.juzLabel}',
                badge: NoorHero(
                  tag: 'surah_badge_${widget.surahNumber}',
                  child: RubElHizbBadge(number: meta.number, size: 46, highlight: true),
                ),
              ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.5,
                child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SegmentedButton<AuxDisplay>(
                  showSelectedIcon: false,
                  segments: const <ButtonSegment<AuxDisplay>>[
                    ButtonSegment<AuxDisplay>(value: AuxDisplay.translation, label: Text('Meaning')),
                    ButtonSegment<AuxDisplay>(value: AuxDisplay.transliteration, label: Text('Transliteration')),
                    ButtonSegment<AuxDisplay>(value: AuxDisplay.both, label: Text('Both')),
                    ButtonSegment<AuxDisplay>(value: AuxDisplay.none, label: Text('Arabic only')),
                  ],
                  selected: <AuxDisplay>{_aux},
                  onSelectionChanged: (values) => setState(() => _aux = values.first),
                ),
              ),
              ),
            ),
            Expanded(
              child: MushafPageFrame(
                child: ListView.separated(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(26, 18, 26, 26),
                  itemCount: verses.length,
                  separatorBuilder: (_, index) => _VerseDivider(gold: gold),
                  itemBuilder: (context, index) {
                    final verse = verses[index];
                    final bookmarked = study.isBookmarked(verse.globalNumber);
                    final aux = _auxText(verse);
                    final playing = audio.currentReference == verse.reference;
                    return Semantics(
                      label: 'Surah ${widget.surahNumber} verse ${verse.numberInSurah}. Tap to mark as last read.',
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 450),
                        curve: Curves.easeOutCubic,
                        decoration: BoxDecoration(
                          color: playing ? gold.withValues(alpha: night ? 0.10 : 0.08) : Colors.transparent,
                          borderRadius: BorderRadius.circular(NoorRadii.medium),
                          border: playing
                              ? Border.all(color: gold.withValues(alpha: 0.35))
                              : Border.all(color: Colors.transparent),
                        ),
                        child: InkWell(
                          key: Key('verse_${verse.globalNumber}'),
                          borderRadius: BorderRadius.circular(NoorRadii.medium),
                          onTap: () => study.recordReading(verse),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Directionality(
                                  textDirection: TextDirection.rtl,
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Expanded(
                                        child: Text(
                                          verse.arabic,
                                          key: Key('arabic_${verse.globalNumber}'),
                                          textAlign: TextAlign.right,
                                          textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 2),
                                          style: TextStyle(
                                            fontFamily: NoorFonts.quran,
                                            fontFamilyFallback: const <String>[NoorFonts.quranFallback],
                                            fontSize: settings.fontSize,
                                            height: 2.1,
                                            color: readerInk,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Padding(
                                        padding: const EdgeInsets.only(top: 10),
                                        child: AyahMedallion(number: verse.numberInSurah, size: 30),
                                      ),
                                    ],
                                  ),
                                ),
                                if (aux.isNotEmpty) ...<Widget>[
                                  const SizedBox(height: 10),
                                  Text(
                                    aux,
                                    style: readerTheme.textTheme.bodyMedium?.copyWith(
                                      color: readerInk.withValues(alpha: 0.74),
                                      height: 1.55,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 4),
                                Row(
                                  children: <Widget>[
                                    Text(
                                      '${verse.surahNumber}:${verse.numberInSurah}',
                                      style: TextStyle(
                                        fontFamily: NoorFonts.body,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 0.3,
                                        color: readerMuted,
                                        fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                                      ),
                                    ),
                                    if (verse.sajda) ...<Widget>[
                                      const SizedBox(width: 8),
                                      _SajdaBadge(gold: gold),
                                    ],
                                    const Spacer(),
                                    IconButton(
                                      key: Key('bookmark_${verse.globalNumber}'),
                                      tooltip: bookmarked ? 'Remove bookmark' : 'Bookmark this verse',
                                      iconSize: 20,
                                      icon: Icon(
                                        bookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                                        color: bookmarked ? gold : readerMuted,
                                      ),
                                      onPressed: () => study.toggleBookmark(verse),
                                    ),
                                    IconButton(
                                      key: Key('play_${verse.globalNumber}'),
                                      tooltip: 'Play verified recitation',
                                      iconSize: 20,
                                      icon: Icon(
                                        Icons.play_circle_outline_rounded,
                                        color: playing ? gold : readerMuted,
                                      ),
                                      onPressed: () => audio.playVerse(verse),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            if (audio.currentReference != null)
              _AudioBar(audio: audio, surface: readerSurface, ink: readerInk, gold: gold),
              ],
            ),
          ),
        ),
      ),
    );
  }

  ThemeData _readerTheme({
    required bool night,
    required Color page,
    required Color surface,
    required Color ink,
    required Color muted,
  }) {
    final base = buildTheme(night ? Brightness.dark : Brightness.light);
    return base.copyWith(
      scaffoldBackgroundColor: page,
      canvasColor: page,
      colorScheme: base.colorScheme.copyWith(
        surface: surface,
        onSurface: ink,
        onSurfaceVariant: muted,
      ),
      textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink),
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: page,
        foregroundColor: ink,
        titleTextStyle: base.appBarTheme.titleTextStyle?.copyWith(color: ink),
        iconTheme: IconThemeData(color: ink),
      ),
      cardTheme: base.cardTheme.copyWith(color: surface),
      iconTheme: IconThemeData(color: ink),
    );
  }

  void _showReaderSettings(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => const _ReaderSettingsSheet(),
    );
  }

  void _showRangeSheet(BuildContext context, List<Verse> verses) {
    var start = 1;
    var end = verses.length;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, 8, 24, 32 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('Play a verse range', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(
                'Recitation audio follows the verified verse references you select.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 20),
              Row(
                children: <Widget>[
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: start,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'From verse'),
                      items: <int>[for (var v = 1; v <= verses.length; v++) v]
                          .map((v) => DropdownMenuItem<int>(value: v, child: Text('$v')))
                          .toList(),
                      onChanged: (value) => setState(() => start = value ?? 1),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: end,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'To verse'),
                      items: <int>[for (var v = 1; v <= verses.length; v++) v]
                          .map((v) => DropdownMenuItem<int>(value: v, child: Text('$v')))
                          .toList(),
                      onChanged: (value) => setState(() => end = value ?? verses.length),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text('Play verses $start–${end < start ? start : end}'),
                onPressed: () {
                  final from = start - 1;
                  final to = (end < start ? start : end);
                  context.read<AudioController>().playVerses(
                        verses.sublist(from, to),
                        label: 'Surah ${widget.surahNumber} · $start–$to',
                      );
                  Navigator.of(context).pop();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSources(BuildContext context) {
    final quran = context.read<StudyController>().quran;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Verified data sources'),
        content: SingleChildScrollView(
          child: Text(
            quran.sourceAttribution.entries
                .map((entry) => '${entry.key}: ${entry.value}')
                .join('\n\n'),
          ),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close')),
        ],
      ),
    );
  }
}

class _VerseDivider extends StatelessWidget {
  const _VerseDivider({required this.gold});

  final Color gold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: <Widget>[
          Expanded(child: Container(height: 0.7, color: gold.withValues(alpha: 0.20))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: NoorIcon(NoorGlyph.star8, size: 11, color: gold.withValues(alpha: 0.45), strokeWidth: 1.2),
          ),
          Expanded(child: Container(height: 0.7, color: gold.withValues(alpha: 0.20))),
        ],
      ),
    );
  }
}

class _SajdaBadge extends StatelessWidget {
  const _SajdaBadge({required this.gold});

  final Color gold;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: gold.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(NoorRadii.pill),
        border: Border.all(color: gold.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          NoorIcon(NoorGlyph.medallion, size: 10, color: gold, strokeWidth: 1.4),
          const SizedBox(width: 4),
          Text(
            'Sajdah',
            style: TextStyle(
              fontFamily: NoorFonts.body,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: gold,
            ),
          ),
        ],
      ),
    );
  }
}

class _AudioBar extends StatelessWidget {
  const _AudioBar({
    required this.audio,
    required this.surface,
    required this.ink,
    required this.gold,
  });

  final AudioController audio;
  final Color surface;
  final Color ink;
  final Color gold;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxSeconds = audio.duration.inSeconds > 0 ? audio.duration.inSeconds.toDouble() : 1.0;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(NoorRadii.card),
        border: Border.all(color: gold.withValues(alpha: 0.30)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.10),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (audio.error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(audio.error!, style: TextStyle(color: theme.colorScheme.error, fontSize: 12)),
            ),
          Row(
            children: <Widget>[
              SizedBox(
                width: 44,
                height: 22,
                child: AnimatedWaveform(
                  color: gold,
                  secondaryColor: theme.colorScheme.primary,
                  active: audio.playing,
                  height: 22,
                  layers: 2,
                  strokeWidth: 1.4,
                  opacity: 0.8,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  audio.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: NoorFonts.body,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: ink,
                  ),
                ),
              ),
            ],
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Text(
              '${formatClock(audio.position)} / ${formatClock(audio.duration)}',
              style: TextStyle(
                fontFamily: NoorFonts.body,
                fontSize: 11.5,
                color: ink.withValues(alpha: 0.65),
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
            ),
            child: Slider(
              value: audio.position.inSeconds.toDouble().clamp(0.0, maxSeconds),
              max: maxSeconds,
              onChanged: audio.duration.inSeconds > 0
                  ? (value) => audio.seek(Duration(seconds: value.toInt()))
                  : null,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              IconButton(
                tooltip: 'Previous verse',
                icon: const Icon(Icons.skip_previous_rounded),
                onPressed: audio.canSkipBack ? () => audio.skip(delta: -1) : null,
              ),
              IconButton.filled(
                tooltip: audio.playing ? 'Pause' : 'Resume',
                icon: Icon(audio.playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                onPressed: audio.toggle,
              ),
              IconButton(
                tooltip: 'Next verse',
                icon: const Icon(Icons.skip_next_rounded),
                onPressed: audio.canSkipForward ? () => audio.skip(delta: 1) : null,
              ),
              IconButton(
                tooltip: 'Stop',
                icon: const Icon(Icons.stop_circle_outlined),
                onPressed: audio.stop,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

const _arabicSpecimen = 'ا ب ت ث ج ح خ د ذ ر ز س ش ص ض ط ظ ع غ ف ق ك ل م ن ه و ي';

class _ReaderSettingsSheet extends StatelessWidget {
  const _ReaderSettingsSheet();

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final night = settings.readerTheme == 'night';
    final page = night ? NoorColors.readerNightPage : NoorColors.readerDayPage;
    final ink = night ? NoorColors.readerNightInk : NoorColors.readerDayInk;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text('Reading display', style: theme.textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
            'A mushaf-like page: adjust type size and the day or night mood.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: BoxDecoration(
              color: page,
              borderRadius: BorderRadius.circular(NoorRadii.medium),
              border: Border.all(color: noor.gold.withValues(alpha: 0.35)),
            ),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Text(
                _arabicSpecimen,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontFamily: NoorFonts.quran,
                  fontFamilyFallback: const <String>[NoorFonts.quranFallback],
                  fontSize: settings.fontSize,
                  height: 2.1,
                  color: ink,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text('Arabic text size: ${settings.fontSize.round()}'),
          Slider(
            value: settings.fontSize,
            min: 18,
            max: 44,
            divisions: 13,
            label: settings.fontSize.round().toString(),
            onChanged: settings.setFontSize,
          ),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const <ButtonSegment<String>>[
              ButtonSegment<String>(
                value: 'night',
                label: Text('Night'),
                icon: Icon(Icons.dark_mode_rounded),
              ),
              ButtonSegment<String>(
                value: 'day',
                label: Text('Day'),
                icon: Icon(Icons.light_mode_rounded),
              ),
            ],
            selected: <String>{settings.readerTheme},
            onSelectionChanged: (values) => context.read<SettingsController>().setReaderTheme(values.first),
          ),
        ],
      ),
    );
  }
}
