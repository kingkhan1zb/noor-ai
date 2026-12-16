import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/audio/reciter.dart';
import '../../../core/date_utils.dart';
import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/reading_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../core/theme/waveform_painter.dart';
import '../../../data/models/quran_models.dart';
import '../../../data/models/user_models.dart';
import '../../../data/sources/indopak_source.dart';
import '../../../data/sources/quran_translation_source.dart';
import '../../../data/sources/word_by_word_source.dart';
import '../../../state/audio_controller.dart';
import '../../../state/settings_controller.dart';
import '../../../state/study_controller.dart';
import '../../widgets/noor_ornaments.dart';
import '../../widgets/verse_share_card.dart';
import '../library/tafsir_screen.dart';
import '../../widgets/word_by_word_arabic.dart';
import 'verse_note_sheet.dart';

enum AuxDisplay { translation, transliteration, both, none }

/// Which Arabic script the reader renders.
///
/// [uthmani] is the verified default bundled in the Qur'an dataset;
/// [indopak] is the optional South Asian mushaf convention loaded from
/// `assets/quran/quran_indopak.json`.
enum ReaderScript {
  uthmani('uthmani'),
  indopak('indopak');

  const ReaderScript(this.id);

  /// Stable identifier persisted in SharedPreferences.
  final String id;

  static ReaderScript fromId(String? id) =>
      id == indopak.id ? indopak : uthmani;
}

/// Bundled IndoPak face (OFL), registered in `pubspec.yaml` under
/// `flutter.fonts`. Falls back to the Uthmani faces when it is unavailable.
const String _indoPakFontFamily = 'DigitalKhattIndoPak';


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
  /// SharedPreferences key holding the chosen reader script.
  static const String _scriptPreferenceKey = 'noor_reader_script';

  final ScrollController _scroll = ScrollController();
  final QuranTranslationSource _translations = QuranTranslationSource();
  final WordByWordSource _wordByWord = WordByWordSource();
  final IndoPakSource _indoPak = IndoPakSource();
  AuxDisplay _aux = AuxDisplay.translation;
  ReaderScript _script = ReaderScript.uthmani;
  bool _didJump = false;

  /// Edition id whose translation asset was last requested.
  String? _translationRequested;
  bool _wordsRequested = false;
  bool _indoPakRequested = false;
  AudioController? _audio;
  int? _lastScrolledVerse;
  String? _downloadStatusRequested;

  @override
  void initState() {
    super.initState();
    unawaited(_restoreScript());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final audio = context.read<AudioController>();
    if (!identical(audio, _audio)) {
      _audio?.removeListener(_onAudioChanged);
      _audio = audio;
      _audio!.addListener(_onAudioChanged);
    }
  }

  @override
  void dispose() {
    _audio?.removeListener(_onAudioChanged);
    _scroll.dispose();
    super.dispose();
  }

  void _jumpToVerse(int verseNumber, int verseCount) {
    final index = (verseNumber - 1).clamp(0, verseCount - 1).toInt();
    if (_scroll.hasClients) _scroll.jumpTo(index * 210.0);
  }

  /// Follows whole-surah playback: scrolls to the reciting ayah once per verse.
  void _onAudioChanged() {
    final audio = _audio;
    if (!mounted || audio == null) return;
    if (!audio.isSurahMode || audio.surahNumber != widget.surahNumber) {
      _lastScrolledVerse = null;
      return;
    }
    final reference = audio.currentReference;
    if (reference == null) return;
    final verseNumber = int.tryParse(reference.split(':').last);
    if (verseNumber == null || verseNumber == _lastScrolledVerse) return;
    _lastScrolledVerse = verseNumber;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scrollToVerse(verseNumber);
    });
  }

  void _scrollToVerse(int verseNumber) {
    if (!_scroll.hasClients) return;
    final index = (verseNumber - 1).clamp(0, 100000).toInt();
    final offset = (index * 210.0).clamp(0.0, _scroll.position.maxScrollExtent);
    _scroll.animateTo(
      offset,
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
    );
  }

  /// Lazily loads the translation / word-by-word / IndoPak assets when first needed.
  void _ensureAuxData(SettingsController settings) {
    final edition = TranslationEdition.resolve(settings.translationEdition);
    if (!edition.isBundled && _translationRequested != edition.id) {
      _translationRequested = edition.id;
      unawaited(_loadTranslations(edition));
    }
    if (settings.wordByWord && !_wordsRequested) {
      _wordsRequested = true;
      unawaited(_loadWords());
    }
    if (_script == ReaderScript.indopak) _requestIndoPak();
  }

  /// Starts the one-time IndoPak asset load.
  void _requestIndoPak() {
    if (_indoPakRequested) return;
    _indoPakRequested = true;
    unawaited(_loadIndoPak());
  }

  Future<void> _loadTranslations(TranslationEdition edition) async {
    try {
      await _translations.ensureLoaded(edition.id);
    } on Object {
      // Keep the bundled English fallback rather than retrying every rebuild.
    }
    if (mounted) setState(() {});
  }

  Future<void> _loadWords() async {
    try {
      await _wordByWord.load();
    } on Object {
      // Words still render tappable; the sheet explains when nothing is stored.
    }
    if (mounted) setState(() {});
  }

  Future<void> _loadIndoPak() async {
    try {
      await _indoPak.load();
    } on Object {
      // The reader keeps the verified Uthmani text when the asset is missing.
    }
    if (mounted) setState(() {});
  }

  /// Restores the persisted script choice; Uthmani stays the default.
  Future<void> _restoreScript() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final script = ReaderScript.fromId(prefs.getString(_scriptPreferenceKey));
      if (!mounted || script == _script) return;
      setState(() => _script = script);
      if (script == ReaderScript.indopak) _requestIndoPak();
    } on Object {
      // Preferences are unavailable in tests and restricted hosts: keep Uthmani.
    }
  }

  /// Applies and persists the chosen script.
  Future<void> _setScript(ReaderScript script) async {
    if (script == _script) return;
    setState(() => _script = script);
    if (script == ReaderScript.indopak) _requestIndoPak();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_scriptPreferenceKey, script.id);
    } on Object {
      // The choice still applies for this session.
    }
  }

  Widget? _auxContent({
    required Verse verse,
    required TranslationEdition edition,
    required ThemeData readerTheme,
    required Color readerInk,
  }) {
    final style = readerTheme.textTheme.bodyMedium?.copyWith(
      color: readerInk.withValues(alpha: 0.74),
      height: 1.55,
    );
    switch (_aux) {
      case AuxDisplay.none:
        return null;
      case AuxDisplay.translation:
        return _translationText(verse, edition, style);
      case AuxDisplay.transliteration:
        return Text(verse.transliteration, style: style);
      case AuxDisplay.both:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _translationText(verse, edition, style),
            const SizedBox(height: 8),
            Text(verse.transliteration, style: style),
          ],
        );
    }
  }

  Widget _translationText(Verse verse, TranslationEdition edition, TextStyle? style) {
    final translated = edition.isBundled
        ? null
        : _translations.translation(edition.id, verse.reference);
    final text = translated ?? verse.translation;
    final rtl = translated != null && edition.isRtl;
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Text(
        text,
        textAlign: rtl ? TextAlign.right : TextAlign.start,
        style: rtl
            ? style?.copyWith(
                fontFamily: NoorFonts.quranFallback,
                fontSize: 19,
                height: 1.9,
              )
            : style,
      ),
    );
  }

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
    _ensureAuxData(settings);
    final edition = TranslationEdition.resolve(settings.translationEdition);

    if (!study.quranLoaded && study.error == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (meta == null || verses.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(context.reading('reading.title'))),
        body: Center(child: Text(study.error ?? context.reading('reading.surahUnavailable'))),
      );
    }

    if (!_didJump && widget.initialVerse != null && verses.isNotEmpty) {
      _didJump = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _jumpToVerse(widget.initialVerse!, verses.length);
      });
    }

    // Check the surah's offline state once per surah/reciter so the reader can
    // show "Available offline" without probing the cache on every rebuild.
    final downloadKey = '${widget.surahNumber}:${audio.reciter.id}';
    if (audio.downloadsSupported && _downloadStatusRequested != downloadKey) {
      _downloadStatusRequested = downloadKey;
      unawaited(audio.refreshSurahDownloadStatus(widget.surahNumber, verses));
    }
    final downloadStatus = audio.surahDownloadStatus(widget.surahNumber);

    return AnimatedTheme(
      data: readerTheme,
      duration: const Duration(milliseconds: 420),
      child: Scaffold(
        backgroundColor: page,
        appBar: AppBar(
          backgroundColor: page,
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Flexible(
                child: Text(meta.englishName, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              if (_script == ReaderScript.indopak) ...<Widget>[
                const SizedBox(width: 8),
                _ScriptBadge(
                  label: context.reading('reading.scriptIndoPakBadge'),
                  gold: gold,
                ),
              ],
            ],
          ),
          actions: <Widget>[
            IconButton(
              tooltip: context.reading('reading.adjustTextTheme'),
              icon: const Icon(Icons.tune_rounded),
              onPressed: () => _showReaderSettings(context),
            ),
            PopupMenuButton<ReaderScript>(
              tooltip: context.reading('reading.script'),
              icon: const Icon(Icons.text_fields_rounded),
              onSelected: (value) => unawaited(_setScript(value)),
              itemBuilder: (context) => <PopupMenuEntry<ReaderScript>>[
                CheckedPopupMenuItem<ReaderScript>(
                  value: ReaderScript.uthmani,
                  checked: _script == ReaderScript.uthmani,
                  child: Text(context.reading('reading.scriptUthmani')),
                ),
                CheckedPopupMenuItem<ReaderScript>(
                  value: ReaderScript.indopak,
                  checked: _script == ReaderScript.indopak,
                  child: Text(context.reading('reading.scriptIndoPak')),
                ),
              ],
            ),
            IconButton(
              tooltip: context.reading('reading.playSurah'),
              icon: const Icon(Icons.playlist_play_rounded),
              onPressed: () => audio.playSurah(
                widget.surahNumber,
                verses,
                label: context.reading('reading.playingSurah', <String, Object>{
                  'surah': meta.englishName,
                }),
              ),
            ),
            IconButton(
              tooltip: context.reading('reading.playVerseRange'),
              icon: const NoorIcon(NoorGlyph.headphones, size: 22),
              onPressed: () => _showRangeSheet(context, verses),
            ),
            PopupMenuButton<String>(
              tooltip: context.reading('reading.moreOptions'),
              onSelected: (value) {
                if (value == 'resume' && study.lastRead != null) {
                  _jumpToVerse(study.lastRead!.verseNumber, verses.length);
                }
                if (value == 'sources') _showSources(context);
                if (value == 'download') {
                  unawaited(audio.downloadSurah(widget.surahNumber, verses));
                }
                if (value == 'deleteDownload') {
                  unawaited(audio.deleteSurahDownload(widget.surahNumber, verses));
                }
              },
              itemBuilder: (context) => <PopupMenuEntry<String>>[
                PopupMenuItem<String>(value: 'resume', child: Text(context.reading('reading.jumpToLastRead'))),
                PopupMenuItem<String>(value: 'sources', child: Text(context.reading('reading.verifiedSources'))),
                if (audio.downloadsSupported) ...<PopupMenuEntry<String>>[
                  if (downloadStatus?.inProgress ?? false)
                    PopupMenuItem<String>(
                      enabled: false,
                      child: Text(
                        context.reading('reading.downloadingSurah', <String, Object>{
                          'done': downloadStatus!.downloaded,
                          'total': downloadStatus.total,
                        }),
                      ),
                    )
                  else if (downloadStatus?.complete ?? false)
                    PopupMenuItem<String>(
                      value: 'deleteDownload',
                      child: Text(context.reading('reading.deleteSurahDownload')),
                    )
                  else
                    PopupMenuItem<String>(
                      value: 'download',
                      child: Text(context.reading('reading.downloadSurah')),
                    ),
                ],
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
              padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 0),
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.5,
                child: SurahCartouche(
                arabicName: meta.arabicName,
                englishName: meta.englishName,
                metaLine:
                    '${meta.englishNameTranslation} · ${meta.numberOfAyahs} ${context.reading('reading.ayahs')} · ${readingRevelationType(context, meta.revelationType)} · ${meta.juzLabel}',
                badge: NoorHero(
                  tag: 'surah_badge_${widget.surahNumber}',
                  child: RubElHizbBadge(number: meta.number, size: 46, highlight: true),
                ),
              ),
              ),
            ),
            if (downloadStatus != null &&
                (downloadStatus.inProgress || downloadStatus.hasAny))
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 0),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: _SurahDownloadBanner(
                    status: downloadStatus,
                    gold: gold,
                    ink: readerInk,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 16, 4),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.5,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: SegmentedButton<AuxDisplay>(
                          showSelectedIcon: false,
                          segments: <ButtonSegment<AuxDisplay>>[
                            ButtonSegment<AuxDisplay>(value: AuxDisplay.translation, label: Text(context.reading('reading.meaning'))),
                            ButtonSegment<AuxDisplay>(value: AuxDisplay.transliteration, label: Text(context.reading('reading.transliteration'))),
                            ButtonSegment<AuxDisplay>(value: AuxDisplay.both, label: Text(context.reading('reading.both'))),
                            ButtonSegment<AuxDisplay>(value: AuxDisplay.none, label: Text(context.reading('reading.arabicOnly'))),
                          ],
                          selected: <AuxDisplay>{_aux},
                          onSelectionChanged: (values) => setState(() => _aux = values.first),
                        ),
                      ),
                    ),
                  ),
                  if (_aux == AuxDisplay.translation || _aux == AuxDisplay.both) ...<Widget>[
                    const SizedBox(width: 8),
                    PopupMenuButton<TranslationEdition>(
                      tooltip: context.reading('reading.chooseTranslation'),
                      icon: const Icon(Icons.translate_rounded),
                      onSelected: (value) =>
                          context.read<SettingsController>().setTranslationEdition(value.id),
                      itemBuilder: (_) => <PopupMenuEntry<TranslationEdition>>[
                        for (final translation in TranslationEdition.all)
                          PopupMenuItem<TranslationEdition>(
                            value: translation,
                            child: Text(context.reading(translation.labelKey)),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: MushafPageFrame(
                child: ListView.separated(
                  controller: _scroll,
                  padding: const EdgeInsetsDirectional.fromSTEB(26, 18, 26, 26),
                  itemCount: verses.length,
                  separatorBuilder: (_, index) => _VerseDivider(gold: gold),
                  itemBuilder: (context, index) {
                    final verse = verses[index];
                    final bookmarked = study.isBookmarked(verse.globalNumber);
                    final note = study.verseNotes[verse.globalNumber];
                    final noteTint = note == null ? null : verseNoteColor(note.color, night: night);
                    final aux = _auxContent(
                      verse: verse,
                      edition: edition,
                      readerTheme: readerTheme,
                      readerInk: readerInk,
                    );
                    final playing = audio.currentReference == verse.reference;
                    final indoPakText = _script == ReaderScript.indopak
                        ? _indoPak.textFor(verse.surahNumber, verse.numberInSurah)
                        : null;
                    final showingIndoPak = indoPakText != null && indoPakText.trim().isNotEmpty;
                    final arabicText = showingIndoPak ? indoPakText : verse.arabic;
                    final arabicStyle = TextStyle(
                      fontFamily: showingIndoPak ? _indoPakFontFamily : NoorFonts.quran,
                      fontFamilyFallback: showingIndoPak
                          ? const <String>[NoorFonts.quran, NoorFonts.quranFallback]
                          : const <String>[NoorFonts.quranFallback],
                      fontSize: settings.fontSize,
                      height: 2.1,
                      color: readerInk,
                    );
                    final wordEntries = _wordByWord.wordsFor(verse.reference);
                    return Semantics(
                      label: context.reading('reading.verseSemantics', <String, Object>{
                        'surah': widget.surahNumber,
                        'verse': verse.numberInSurah,
                      }),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 450),
                        curve: Curves.easeOutCubic,
                        decoration: BoxDecoration(
                          color: noteTint != null
                              ? noteTint.withValues(alpha: night ? 0.16 : 0.10)
                              : playing
                                  ? gold.withValues(alpha: night ? 0.10 : 0.08)
                                  : Colors.transparent,
                          borderRadius: BorderRadius.circular(NoorRadii.medium),
                          border: playing
                              ? Border.all(color: gold.withValues(alpha: 0.35))
                              : noteTint != null
                                  ? Border.all(color: noteTint.withValues(alpha: 0.28))
                                  : Border.all(color: Colors.transparent),
                        ),
                        child: InkWell(
                          key: Key('verse_${verse.globalNumber}'),
                          borderRadius: BorderRadius.circular(NoorRadii.medium),
                          onTap: () => study.recordReading(verse),
                          child: Padding(
                            padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Directionality(
                                  textDirection: TextDirection.rtl,
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Expanded(
                                        child: settings.wordByWord && !showingIndoPak
                                            ? WordByWordArabic(
                                                key: Key('arabic_${verse.globalNumber}'),
                                                arabic: verse.arabic,
                                                entries: wordEntries,
                                                textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 2),
                                                style: arabicStyle,
                                                onWordTap: (wordIndex, _) => showWordMeaningSheet(
                                                  context,
                                                  reference: verse.reference,
                                                  arabic: verse.arabic,
                                                  wordIndex: wordIndex,
                                                  entries: wordEntries,
                                                ),
                                              )
                                            : Text(
                                                arabicText,
                                                key: Key('arabic_${verse.globalNumber}'),
                                                textAlign: TextAlign.right,
                                                textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 2),
                                                style: arabicStyle,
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
                                if (aux != null) ...<Widget>[
                                  const SizedBox(height: 10),
                                  aux,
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
                                    GestureDetector(
                                      onLongPress: () => _showBookmarkCollectionDialog(context, verse),
                                      child: IconButton(
                                        key: Key('bookmark_${verse.globalNumber}'),
                                        tooltip: bookmarked
                                            ? context.reading('reading.removeBookmark')
                                            : context.reading('reading.bookmarkVerse'),
                                        iconSize: 20,
                                        icon: Icon(
                                          bookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                                          color: bookmarked ? gold : readerMuted,
                                        ),
                                        onPressed: () => study.toggleBookmark(verse),
                                      ),
                                    ),
                                    IconButton(
                                      key: Key('note_${verse.globalNumber}'),
                                      tooltip: note == null
                                          ? context.reading('reading.addNote')
                                          : context.reading('reading.editNote'),
                                      iconSize: 20,
                                      icon: Icon(
                                        note == null
                                            ? Icons.edit_note_rounded
                                            : Icons.sticky_note_2_rounded,
                                        color: noteTint ?? readerMuted,
                                      ),
                                      onPressed: () => showVerseNoteSheet(context, verse: verse),
                                    ),
                                    IconButton(
                                      key: Key('play_${verse.globalNumber}'),
                                      tooltip: context.reading('reading.playRecitation'),
                                      iconSize: 20,
                                      icon: Icon(
                                        Icons.play_circle_outline_rounded,
                                        color: playing ? gold : readerMuted,
                                      ),
                                      onPressed: () => audio.playVerse(verse),
                                    ),
                                    IconButton(
                                      key: Key('share_${verse.globalNumber}'),
                                      tooltip: context.reading('reading.shareVerse'),
                                      iconSize: 20,
                                      icon: Icon(Icons.ios_share_rounded, color: readerMuted),
                                      onPressed: () =>
                                          showVerseShareCard(context, verse: verse, surah: meta),
                                    ),
                                    IconButton(
                                      key: Key('tafsir_${verse.globalNumber}'),
                                      tooltip: context.strings.t('library.tafsir.title'),
                                      iconSize: 20,
                                      icon: Icon(Icons.menu_book_rounded, color: readerMuted),
                                      onPressed: () => Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) => TafsirScreen(
                                            surahNumber: verse.surahNumber,
                                            verseNumber: verse.numberInSurah,
                                          ),
                                        ),
                                      ),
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
    var repeat = false;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => SingleChildScrollView(
          padding: EdgeInsetsDirectional.fromSTEB(24, 8, 24, 32 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(context.reading('reading.playVerseRange'), style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(
                context.reading('reading.recitationFollowsRefs'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 20),
              Row(
                children: <Widget>[
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: start,
                      isExpanded: true,
                      decoration: InputDecoration(labelText: context.reading('reading.fromVerse')),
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
                      decoration: InputDecoration(labelText: context.reading('reading.toVerse')),
                      items: <int>[for (var v = 1; v <= verses.length; v++) v]
                          .map((v) => DropdownMenuItem<int>(value: v, child: Text('$v')))
                          .toList(),
                      onChanged: (value) => setState(() => end = value ?? verses.length),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(context.reading('reading.repeatRange')),
                value: repeat,
                onChanged: (value) => setState(() => repeat = value),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(context.reading('reading.playVerses', <String, Object>{
                  'start': start,
                  'end': end < start ? start : end,
                })),
                onPressed: () {
                  final from = start - 1;
                  final to = (end < start ? start : end);
                  final audio = context.read<AudioController>();
                  audio.playVerses(
                        verses.sublist(from, to),
                        label: context.reading('reading.surahRange', <String, Object>{
                          'surah': widget.surahNumber,
                          'start': start,
                          'end': to,
                        }),
                      );
                  if (repeat) audio.repeatRange(start: from, end: to - 1);
                  Navigator.of(context).pop();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSources(BuildContext context) {    final quran = context.read<StudyController>().quran;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.reading('reading.verifiedSources')),
        content: SingleChildScrollView(
          child: Text(
            quran.sourceAttribution.entries
                .map((entry) => '${entry.key}: ${entry.value}')
                .join('\n\n'),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.reading('common.close')),
          ),
        ],
      ),
    );
  }

  /// Lets the reader file a bookmark into an existing or brand-new collection.
  /// Long-pressing the bookmark icon opens it.
  Future<void> _showBookmarkCollectionDialog(BuildContext context, Verse verse) async {
    final study = context.read<StudyController>();
    final existing = study.bookmarkFor(verse.globalNumber);
    final collections = study.bookmarkCollections;
    final controller = TextEditingController(text: existing?.collection ?? '');
    var selected = existing?.collection ?? Bookmark.defaultCollection;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(context.reading('reading.bookmarkCollection')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: <Widget>[
                  for (final name in collections)
                    ChoiceChip(
                      label: Text(
                        name == Bookmark.defaultCollection
                            ? context.reading('reading.collectionGeneral')
                            : name,
                      ),
                      selected: selected == name,
                      onSelected: (_) => setDialogState(() {
                        selected = name;
                        controller.text = name;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: context.reading('reading.collectionNameHint'),
                ),
                onChanged: (value) => setDialogState(() => selected = value.trim()),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(context.reading('common.cancel')),
            ),
            FilledButton(
              onPressed: () async {
                final name = controller.text.trim();
                await study.setBookmarkCollection(
                  verse,
                  name.isEmpty ? Bookmark.defaultCollection : name,
                );
                if (dialogContext.mounted) Navigator.of(dialogContext).pop();
              },
              child: Text(context.reading('reading.save')),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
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
            context.reading('reading.sajdah'),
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

/// Small pill noting the active Arabic script beside the surah name.
class _ScriptBadge extends StatelessWidget {
  const _ScriptBadge({required this.label, required this.gold});

  final String label;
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
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: NoorFonts.body,
          fontFamilyFallback: const <String>[NoorFonts.quranFallback],
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: gold,
        ),
      ),
    );
  }
}

/// Compact pill showing a surah's offline availability or download progress.
class _SurahDownloadBanner extends StatelessWidget {
  const _SurahDownloadBanner({
    required this.status,
    required this.gold,
    required this.ink,
  });

  final SurahDownloadStatus status;
  final Color gold;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    final text = status.inProgress
        ? context.reading('reading.downloadingSurah', <String, Object>{
            'done': status.downloaded,
            'total': status.total,
          })
        : status.complete
        ? context.reading('reading.surahAvailableOffline')
        : context.reading('reading.surahPartialOffline', <String, Object>{
            'done': status.downloaded,
            'total': status.total,
          });
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: gold.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(NoorRadii.pill),
        border: Border.all(color: gold.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            status.inProgress
                ? Icons.cloud_download_rounded
                : status.complete
                ? Icons.offline_pin_rounded
                : Icons.download_for_offline_rounded,
            size: 15,
            color: gold,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: NoorFonts.body,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: ink.withValues(alpha: 0.8),
              ),
            ),
          ),
          if (status.inProgress) ...<Widget>[
            const SizedBox(width: 8),
            SizedBox(
              width: 70,
              child: LinearProgressIndicator(
                value: status.progress,
                minHeight: 3,
                backgroundColor: gold.withValues(alpha: 0.15),
                color: gold,
              ),
            ),
          ],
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
      margin: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 10),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 14, 10),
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
              PopupMenuButton<Reciter>(
                tooltip: context.reading('reading.chooseReciter'),
                onSelected: audio.setReciter,
                itemBuilder: (_) => <PopupMenuEntry<Reciter>>[
                  for (final reciter in audio.reciters)
                    PopupMenuItem<Reciter>(value: reciter, child: Text(reciter.name)),
                ],
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      audio.reciter.name,
                      style: TextStyle(
                        fontFamily: NoorFonts.body,
                        fontSize: 12,
                        color: ink.withValues(alpha: 0.75),
                      ),
                    ),
                    Icon(Icons.arrow_drop_down_rounded, size: 18, color: ink.withValues(alpha: 0.75)),
                  ],
                ),
              ),
            ],
          ),
          if (audio.isSurahMode && audio.currentVerseNumber != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                context.reading('reading.ayahProgress', <String, Object>{
                  'verse': audio.currentVerseNumber!,
                  'total': audio.queueLength,
                }),
                style: TextStyle(
                  fontFamily: NoorFonts.body,
                  fontSize: 11.5,
                  color: ink.withValues(alpha: 0.65),
                  fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                ),
              ),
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
                tooltip: context.reading('reading.previousVerse'),
                icon: const Icon(Icons.skip_previous_rounded),
                onPressed: audio.canSkipBack ? () => audio.skip(delta: -1) : null,
              ),
              IconButton.filled(
                tooltip: audio.playing ? context.reading('reading.pause') : context.reading('reading.resume'),
                icon: Icon(audio.playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                onPressed: audio.toggle,
              ),
              IconButton(
                tooltip: context.reading('reading.nextVerse'),
                icon: const Icon(Icons.skip_next_rounded),
                onPressed: audio.canSkipForward ? () => audio.skip(delta: 1) : null,
              ),
              IconButton(
                tooltip: context.reading('reading.stop'),
                icon: const Icon(Icons.stop_circle_outlined),
                onPressed: audio.stop,
              ),
              if (audio.downloadsSupported)
                IconButton(
                  tooltip: audio.currentDownloaded
                      ? context.reading('reading.availableOffline')
                      : audio.currentDownloading
                          ? context.reading('reading.downloading')
                          : context.reading('reading.downloadAyah'),
                  icon: audio.currentDownloading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          audio.currentDownloaded
                              ? Icons.download_done_rounded
                              : Icons.download_rounded,
                        ),
                  onPressed: audio.currentDownloaded || audio.currentDownloading
                      ? null
                      : audio.downloadCurrent,
                ),
            ],
          ),
          const SizedBox(height: 2),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.center,
            children: <Widget>[
              _AudioChipMenu<int>(
                tooltip: context.reading('reading.repeat'),
                icon: audio.repeatActive ? Icons.repeat_one_rounded : Icons.repeat_rounded,
                label: audio.repeatTimes == null
                    ? context.reading('reading.repeatOff')
                    : audio.repeatInfinite
                        ? context.reading('reading.repeatInfinite')
                        : context.reading('reading.repeatTimes', <String, Object>{
                            'times': audio.repeatTimes!,
                          }),
                selected: audio.repeatActive,
                ink: ink,
                accent: gold,
                onSelected: (value) => audio.repeatCurrentVerse(times: value == 1 ? null : value),
                items: <PopupMenuEntry<int>>[
                  PopupMenuItem<int>(value: 1, child: Text(context.reading('reading.repeatOff'))),
                  PopupMenuItem<int>(
                    value: 3,
                    child: Text(context.reading('reading.repeatTimes', <String, Object>{'times': 3})),
                  ),
                  PopupMenuItem<int>(
                    value: 5,
                    child: Text(context.reading('reading.repeatTimes', <String, Object>{'times': 5})),
                  ),
                  PopupMenuItem<int>(value: 0, child: Text(context.reading('reading.repeatInfinite'))),
                ],
              ),
              _AudioChipMenu<double>(
                tooltip: context.reading('reading.playbackSpeed'),
                icon: Icons.speed_rounded,
                label: '${_speedLabel(audio.playbackSpeed)}×',
                selected: audio.playbackSpeed != 1.0,
                ink: ink,
                accent: gold,
                onSelected: audio.setPlaybackSpeed,
                items: <PopupMenuEntry<double>>[
                  for (final speed in AudioController.playbackSpeeds)
                    PopupMenuItem<double>(
                      value: speed,
                      child: Text('${_speedLabel(speed)}×'),
                    ),
                ],
              ),
              _AudioChipMenu<int>(
                tooltip: context.reading('reading.sleepTimer'),
                icon: Icons.bedtime_rounded,
                label: audio.sleepTimerActive
                    ? formatClock(audio.sleepTimerRemaining!)
                    : context.reading('reading.sleepTimerOff'),
                selected: audio.sleepTimerActive,
                ink: ink,
                accent: gold,
                onSelected: (minutes) => minutes == 0
                    ? audio.cancelSleepTimer()
                    : audio.startSleepTimer(Duration(minutes: minutes)),
                items: <PopupMenuEntry<int>>[
                  PopupMenuItem<int>(value: 0, child: Text(context.reading('reading.sleepTimerOff'))),
                  for (final minutes in const <int>[15, 30, 45, 60])
                    PopupMenuItem<int>(
                      value: minutes,
                      child: Text(context.reading('reading.sleepMinutes', <String, Object>{
                        'minutes': minutes,
                      })),
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _speedLabel(double speed) =>
      speed == speed.roundToDouble() ? speed.toStringAsFixed(0) : '$speed';
}

/// A compact pill that opens a popup menu, used by the reader audio bar.
class _AudioChipMenu<T> extends StatelessWidget {
  const _AudioChipMenu({
    required this.tooltip,
    required this.icon,
    required this.label,
    required this.items,
    required this.onSelected,
    required this.ink,
    required this.accent,
    this.selected = false,
  });

  final String tooltip;
  final IconData icon;
  final String label;
  final List<PopupMenuEntry<T>> items;
  final ValueChanged<T> onSelected;
  final Color ink;
  final Color accent;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final color = selected ? accent : ink.withValues(alpha: 0.70);
    return PopupMenuButton<T>(
      tooltip: tooltip,
      onSelected: onSelected,
      itemBuilder: (_) => items,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(NoorRadii.pill),
          border: Border.all(color: color.withValues(alpha: selected ? 0.45 : 0.22)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontFamily: NoorFonts.body,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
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
      padding: const EdgeInsetsDirectional.fromSTEB(24, 8, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(context.reading('reading.readingDisplay'), style: theme.textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
            context.reading('reading.readingDisplayBody'),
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
          Text(context.reading('reading.arabicTextSize', <String, Object>{'size': settings.fontSize.round()})),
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
            segments: <ButtonSegment<String>>[
              ButtonSegment<String>(
                value: 'night',
                label: Text(context.reading('reading.night')),
                icon: const Icon(Icons.dark_mode_rounded),
              ),
              ButtonSegment<String>(
                value: 'day',
                label: Text(context.reading('reading.day')),
                icon: const Icon(Icons.light_mode_rounded),
              ),
            ],
            selected: <String>{settings.readerTheme},
            onSelectionChanged: (values) => context.read<SettingsController>().setReaderTheme(values.first),
          ),
          const SizedBox(height: 20),
          Text(context.reading('reading.translationEdition'), style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: settings.translationEdition,
            isExpanded: true,
            decoration: InputDecoration(labelText: context.reading('reading.translationEdition')),
            items: <DropdownMenuItem<String>>[
              for (final edition in TranslationEdition.all)
                DropdownMenuItem<String>(
                  value: edition.id,
                  child: Text(context.reading(edition.labelKey)),
                ),
            ],
            onChanged: (value) {
              if (value != null) settings.setTranslationEdition(value);
            },
          ),
          const SizedBox(height: 8),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text(context.reading('reading.wordByWord')),
            subtitle: Text(context.reading('reading.wordByWordBody')),
            value: settings.wordByWord,
            onChanged: settings.setWordByWord,
          ),
        ],
      ),
    );
  }
}
