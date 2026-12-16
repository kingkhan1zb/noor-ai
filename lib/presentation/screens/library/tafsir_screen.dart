import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/l10n/library_strings.dart';
import '../../../core/l10n/noor_l10n.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../data/models/quran_models.dart';
import '../../../data/sources/tafsir_source.dart';
import '../../../state/study_controller.dart';
import '../../widgets/noor_ornaments.dart';

/// The Arabic ayah, its translation and the tafsir, with a switch between the
/// English Ibn Kathir and Urdu Bayan ul Quran editions.
///
/// The tafsir is loaded cache-first by [TafsirSource]; the verse itself comes
/// from the bundled, verified Qur'an dataset through [StudyController].
class TafsirScreen extends StatefulWidget {
  const TafsirScreen({
    super.key,
    required this.surahNumber,
    required this.verseNumber,
  });

  final int surahNumber;
  final int verseNumber;

  @override
  State<TafsirScreen> createState() => _TafsirScreenState();
}

class _TafsirScreenState extends State<TafsirScreen> {
  final TafsirSource _source = TafsirSource();
  TafsirEdition _edition = TafsirEdition.englishIbnKathir;
  late Future<String> _tafsir;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    final study = context.read<StudyController>();
    if (!study.quranLoaded) {
      study.loadQuran().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    // Start with the edition that matches the interface language; the switch
    // below still lets the reader pick the other one.
    _edition = context.strings.isUrdu
        ? TafsirEdition.urduBayanUlQuran
        : TafsirEdition.englishIbnKathir;
    _tafsir = _source.load(
      widget.surahNumber,
      widget.verseNumber,
      edition: _edition,
    );
  }

  void _selectEdition(TafsirEdition edition) {
    if (edition.id == _edition.id) return;
    setState(() {
      _edition = edition;
      _tafsir = _source.load(
        widget.surahNumber,
        widget.verseNumber,
        edition: edition,
      );
    });
  }

  void _retry() {
    setState(() {
      _tafsir = _source.load(
        widget.surahNumber,
        widget.verseNumber,
        edition: _edition,
        forceRefresh: true,
      );
    });
  }

  Verse? get _verse {
    final verses = context.read<StudyController>().quran.versesForSurah(widget.surahNumber);
    return verses.where((verse) => verse.numberInSurah == widget.verseNumber).firstOrNull;
  }

  String? get _surahName {
    final surahs = context.read<StudyController>().quran.surahs;
    return surahs.where((surah) => surah.number == widget.surahNumber).firstOrNull?.englishName;
  }

  String _editionLabel(BuildContext context, TafsirEdition edition) {
    final key = switch (edition.languageCode) {
      'ur' => 'library.tafsir.editionUrdu',
      'hi' => 'library.tafsir.editionHindi',
      'id' => 'library.tafsir.editionIndonesian',
      'tr' => 'library.tafsir.editionTurkish',
      _ => 'library.tafsir.editionEnglish',
    };
    return context.strings.library(key);
  }

  String _editionHeading(BuildContext context, TafsirEdition edition) {
    if (edition.isUrdu) return context.strings.library('library.tafsir.urduHeading');
    if (edition.languageCode == 'en') return context.strings.library('library.tafsir.ibnKathir');
    return edition.nameEn;
  }

  String _editionAttribution(BuildContext context, TafsirEdition edition) {
    if (edition.isUrdu) return context.strings.library('library.tafsir.attributionUrdu');
    if (edition.languageCode == 'en') return context.strings.library('library.tafsir.attribution');
    return '${edition.nameEn} via Quran.com';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final verse = _verse;
    final rtl = _edition.isRtl;
    return Scaffold(
      appBar: AppBar(title: Text(context.strings.library('library.tafsir.title'))),
      body: NoorPage(
        scrollable: true,
        maxWidth: 680,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _VerseCard(
              verse: verse,
              surahName: _surahName,
              surahNumber: widget.surahNumber,
              ayahNumber: widget.verseNumber,
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final edition in TafsirEdition.all)
                  ChoiceChip(
                    label: Text(_editionLabel(context, edition)),
                    selected: edition.id == _edition.id,
                    onSelected: (_) => _selectEdition(edition),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            SectionHeader(
              title: _editionHeading(context, _edition),
              arabic: 'تفسير',
            ),
            const SizedBox(height: 12),
            FutureBuilder<String>(
              future: _tafsir,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return SoftCard(
                    child: Row(
                      children: <Widget>[
                        const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.2),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            context.strings.library('library.tafsir.loading'),
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  );
                }
                if (snapshot.hasError) {
                  final failure = snapshot.error is TafsirException
                      ? (snapshot.error! as TafsirException).failure
                      : TafsirFailure.offline;
                  return _TafsirError(failure: failure, onRetry: _retry);
                }
                final text = snapshot.data ?? '';
                final paragraphs = text
                    .split(RegExp(r'\n+'))
                    .where((paragraph) => paragraph.trim().isNotEmpty)
                    .toList(growable: false);
                final body = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (var i = 0; i < paragraphs.length; i++) ...<Widget>[
                      if (i > 0) const SizedBox(height: 12),
                      Text(
                        paragraphs[i].trim(),
                        textAlign: rtl ? TextAlign.right : TextAlign.start,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          height: rtl ? 1.9 : 1.65,
                          fontFamilyFallback:
                              rtl ? const <String>[NoorFonts.quranFallback] : null,
                        ),
                      ),
                    ],
                  ],
                );
                return SoftCard(
                  padding: const EdgeInsetsDirectional.fromSTEB(18, 18, 18, 18),
                  child: rtl
                      ? Directionality(textDirection: TextDirection.rtl, child: body)
                      : body,
                );
              },
            ),
            const SizedBox(height: 16),
            _AttributionCard(
              url: TafsirSource.quranComPage(widget.surahNumber, widget.verseNumber),
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Icon(Icons.circle, size: 8, color: noor.gold),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _editionAttribution(context, _edition),
                    style: theme.textTheme.labelSmall,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _VerseCard extends StatelessWidget {
  const _VerseCard({
    required this.verse,
    required this.surahName,
    required this.surahNumber,
    required this.ayahNumber,
  });

  final Verse? verse;
  final String? surahName;
  final int surahNumber;
  final int ayahNumber;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final current = verse;
    if (current == null) {
      return SoftCard(
        child: Row(
          children: <Widget>[
            NoorIcon(NoorGlyph.book, size: 20, color: noor.goldInk),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                context.strings.library('library.tafsir.verseUnavailable'),
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      );
    }
    return SoftCard(
      padding: const EdgeInsetsDirectional.fromSTEB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              AyahMedallion(number: current.numberInSurah, size: 30),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  surahName ?? '$surahNumber',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              NoorBadge(
                label: context.strings.library(
                  'library.tafsir.ayahLabel',
                  <String, Object>{
                    'surah': surahName ?? surahNumber,
                    'ayah': ayahNumber,
                  },
                ),
                glyph: NoorGlyph.star8,
                tint: noor.goldInk,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Directionality(
            textDirection: TextDirection.rtl,
            child: Text(
              current.arabic,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontFamily: NoorFonts.quran,
                fontFamilyFallback: const <String>[NoorFonts.quranFallback],
                fontSize: 25,
                height: 2.0,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(current.translation, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}

class _TafsirError extends StatelessWidget {
  const _TafsirError({required this.failure, required this.onRetry});

  final TafsirFailure failure;
  final VoidCallback onRetry;

  String _message(BuildContext context) => switch (failure) {
        TafsirFailure.notFound => context.strings.library('library.tafsir.notFound'),
        TafsirFailure.empty => context.strings.library('library.tafsir.empty'),
        TafsirFailure.offline => context.strings.library('library.tafsir.offline'),
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(Icons.cloud_off_rounded, size: 20, color: theme.colorScheme.error),
              const SizedBox(width: 10),
              Expanded(child: Text(_message(context), style: theme.textTheme.bodyMedium)),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(context.strings.library('library.tafsir.retry')),
            ),
          ),
        ],
      ),
    );
  }
}

/// Quran.com URL as selectable text with a copy action: the app intentionally
/// has no URL launcher dependency.
class _AttributionCard extends StatelessWidget {
  const _AttributionCard({required this.url});

  final String url;

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.strings.library('library.tafsir.linkCopied'))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SoftCard(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 8, 12),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  context.strings.library('library.tafsir.quranComLink'),
                  style: theme.textTheme.labelSmall,
                ),
                const SizedBox(height: 2),
                SelectableText(url, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          IconButton(
            tooltip: context.strings.library('library.tafsir.copyLink'),
            icon: const Icon(Icons.copy_rounded, size: 18),
            onPressed: () => _copy(context),
          ),
        ],
      ),
    );
  }
}
