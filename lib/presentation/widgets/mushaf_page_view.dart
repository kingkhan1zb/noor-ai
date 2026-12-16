import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../core/l10n/page_mode_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/quran_models.dart';
import '../../domain/repositories/quran_repository.dart';
import 'noor_ornaments.dart';

/// Hizb (1–60) that contains a 1-based hizb quarter (1–240).
int hizbOfQuarter(int quarter) => ((quarter - 1) ~/ 4) + 1;

/// Quarter within its hizb (1–4) for a 1-based hizb quarter.
int quarterInHizb(int quarter) => ((quarter - 1) % 4) + 1;

/// Lookup tables for mushaf page browsing, built once from the repository.
///
/// The bundled dataset stores the Madani page, juz and hizb quarter on every
/// verse, so the index is derived from the verified text itself.
class QuranPageIndex {
  QuranPageIndex._({
    required this.versesByPage,
    required this.juzStartPage,
    required this.hizbQuarterStartPage,
    required this.sajdaVerses,
    required this.totalPages,
  });

  factory QuranPageIndex.fromRepository(QuranRepository quran) {
    final versesByPage = <int, List<Verse>>{};
    final juzStartPage = <int, int>{};
    final hizbStartPage = <int, int>{};
    final sajda = <Verse>[];
    var totalPages = 1;
    for (final surah in quran.surahs) {
      for (final verse in quran.versesForSurah(surah.number)) {
        (versesByPage[verse.page] ??= <Verse>[]).add(verse);
        final juzPage = juzStartPage[verse.juz];
        if (juzPage == null || verse.page < juzPage) {
          juzStartPage[verse.juz] = verse.page;
        }
        final hizbPage = hizbStartPage[verse.hizbQuarter];
        if (hizbPage == null || verse.page < hizbPage) {
          hizbStartPage[verse.hizbQuarter] = verse.page;
        }
        if (verse.sajda) sajda.add(verse);
        if (verse.page > totalPages) totalPages = verse.page;
      }
    }
    return QuranPageIndex._(
      versesByPage: versesByPage,
      juzStartPage: juzStartPage,
      hizbQuarterStartPage: hizbStartPage,
      sajdaVerses: sajda,
      totalPages: totalPages,
    );
  }

  final Map<int, List<Verse>> versesByPage;
  final Map<int, int> juzStartPage;
  final Map<int, int> hizbQuarterStartPage;
  final List<Verse> sajdaVerses;
  final int totalPages;

  List<Verse> versesOnPage(int page) => versesByPage[page] ?? const <Verse>[];

  int pageForJuz(int juz) => juzStartPage[juz] ?? 1;

  int pageForHizbQuarter(int quarter) => hizbQuarterStartPage[quarter] ?? 1;
}

/// One Madani mushaf page: a cartouche header and a framed, justified Arabic
/// text block with inline ayah medallions.
///
/// The bundled dataset has no exact 15-line mushaf layout, so the page is an
/// approximation: continuous justified text inside the gold [MushafPageFrame],
/// with surah bands and the bismillah split out of the first verse the way the
/// dataset stores it.
class MushafPageView extends StatefulWidget {
  const MushafPageView({
    super.key,
    required this.page,
    required this.verses,
    required this.surahs,
    this.onVerseTap,
  });

  final int page;
  final List<Verse> verses;

  /// Surah metadata keyed by surah number, used for the page header.
  final Map<int, SurahMeta> surahs;

  /// Called when a verse's text or medallion is tapped.
  final ValueChanged<Verse>? onVerseTap;

  @override
  State<MushafPageView> createState() => _MushafPageViewState();
}

class _MushafPageViewState extends State<MushafPageView> {
  final Map<int, TapGestureRecognizer> _recognizers = <int, TapGestureRecognizer>{};

  @override
  void dispose() {
    for (final recognizer in _recognizers.values) {
      recognizer.dispose();
    }
    super.dispose();
  }

  TapGestureRecognizer _recognizerFor(Verse verse) {
    final recognizer = _recognizers.putIfAbsent(verse.globalNumber, TapGestureRecognizer.new);
    recognizer.onTap = () => widget.onVerseTap?.call(verse);
    return recognizer;
  }

  List<_PageSection> _sections() {
    final sections = <_PageSection>[];
    for (final verse in widget.verses) {
      if (sections.isEmpty || sections.last.surahNumber != verse.surahNumber) {
        sections.add(_PageSection(verse.surahNumber, verse));
      }
      sections.last.verses.add(verse);
    }
    return sections;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final sections = _sections();

    final surahNumbers = <int>[];
    for (final verse in widget.verses) {
      if (!surahNumbers.contains(verse.surahNumber)) surahNumbers.add(verse.surahNumber);
    }
    final arabicNames = surahNumbers
        .map((number) => widget.surahs[number]?.arabicName ?? '')
        .where((name) => name.isNotEmpty)
        .join(' · ');
    final englishNames = surahNumbers
        .map((number) => widget.surahs[number]?.englishName ?? '')
        .where((name) => name.isNotEmpty)
        .join(' · ');

    final first = widget.verses.isEmpty ? null : widget.verses.first;
    final quarter = first?.hizbQuarter ?? 1;
    final metaLine = <String>[
      context.pageMode('page.juzLine', <String, Object>{'juz': first?.juz ?? 1}),
      context.pageMode('page.hizbLine', <String, Object>{
        'hizb': hizbOfQuarter(quarter),
        'quarter': quarterInHizb(quarter),
      }),
    ].join(' · ');

    final arabicStyle = TextStyle(
      fontFamily: NoorFonts.quran,
      fontFamilyFallback: const <String>[NoorFonts.quranFallback],
      fontSize: 23,
      height: 2.05,
      color: theme.colorScheme.onSurface,
    );

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 6),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.4,
            child: SurahCartouche(
              arabicName: arabicNames,
              englishName: englishNames,
              metaLine: metaLine,
              badge: Semantics(
                label: context.pageMode('page.pageLine', <String, Object>{'page': widget.page}),
                child: ExcludeSemantics(
                  child: RubElHizbBadge(
                    number: widget.page,
                    size: 46,
                    highlight: true,
                    arabicDigits: true,
                  ),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 10),
            child: MushafPageFrame(
              child: SingleChildScrollView(
                padding: const EdgeInsetsDirectional.fromSTEB(24, 18, 24, 20),
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (widget.verses.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 40),
                          child: Text(
                            context.pageMode('page.emptyPage'),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium,
                          ),
                        )
                      else
                        for (final section in sections)
                          _SurahSectionView(
                            section: section,
                            surah: widget.surahs[section.surahNumber],
                            arabicStyle: arabicStyle,
                            recognizerFor: _recognizerFor,
                            onVerseTap: widget.onVerseTap,
                          ),
                      const SizedBox(height: 8),
                      Center(
                        child: Semantics(
                          label: context.pageMode('page.pageLine', <String, Object>{'page': widget.page}),
                          child: ExcludeSemantics(
                            child: Text(
                              toArabicIndic(widget.page),
                              style: TextStyle(
                                fontFamily: NoorFonts.arabicHeading,
                                fontSize: 15,
                                height: 1.4,
                                color: noor.goldInk,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PageSection {
  _PageSection(this.surahNumber, Verse first) : startsSurah = first.numberInSurah == 1;

  final int surahNumber;
  final bool startsSurah;
  final List<Verse> verses = <Verse>[];
}

class _SurahSectionView extends StatelessWidget {
  const _SurahSectionView({
    required this.section,
    required this.surah,
    required this.arabicStyle,
    required this.recognizerFor,
    required this.onVerseTap,
  });

  final _PageSection section;
  final SurahMeta? surah;
  final TextStyle arabicStyle;
  final TapGestureRecognizer Function(Verse verse) recognizerFor;
  final ValueChanged<Verse>? onVerseTap;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    final spans = <InlineSpan>[];
    String? bismillah;

    for (var i = 0; i < section.verses.length; i++) {
      final verse = section.verses[i];
      var text = verse.arabic;
      // The dataset folds the bismillah into the first ayah of a surah
      // (except Al-Fatiha, where it is ayah 1, and At-Tawbah, which has none).
      // Split it out so the page shows it as its own line, once.
      if (i == 0 && section.startsSurah && section.surahNumber != 1 && section.surahNumber != 9) {
        final split = _splitBismillah(text);
        if (split != null) {
          bismillah = split.bismillah;
          text = split.remainder;
        }
      }
      if (text.trim().isEmpty) text = verse.arabic;
      spans.add(TextSpan(
        text: '$text ',
        recognizer: onVerseTap == null ? null : recognizerFor(verse),
      ));
      spans.add(WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onVerseTap == null ? null : () => onVerseTap!(verse),
            child: AyahMedallion(number: verse.numberInSurah, size: 26),
          ),
        ),
      ));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (section.startsSurah) _SurahBand(surah: surah),
        if (bismillah != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: 2, bottom: 6),
            child: Text(
              bismillah,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: NoorFonts.quran,
                fontFamilyFallback: const <String>[NoorFonts.quranFallback],
                fontSize: 22,
                height: 1.9,
                color: noor.goldInk,
              ),
            ),
          ),
        Text.rich(
          TextSpan(children: spans),
          textAlign: TextAlign.justify,
          textDirection: TextDirection.rtl,
          style: arabicStyle,
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _SurahBand extends StatelessWidget {
  const _SurahBand({required this.surah});

  final SurahMeta? surah;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    final theme = Theme.of(context);
    final meta = surah;
    return Container(
      margin: const EdgeInsetsDirectional.only(top: 6, bottom: 10),
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: noor.gold.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(NoorRadii.small),
        border: Border.symmetric(
          horizontal: BorderSide(color: noor.gold.withValues(alpha: 0.4)),
        ),
      ),
      child: Row(
        children: <Widget>[
          _goldLine(noor),
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  meta?.arabicName ?? '',
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: NoorFonts.arabicHeading,
                    fontSize: 18,
                    height: 1.4,
                    color: noor.isDark ? NoorColors.mintSoft : NoorColors.emeraldDeep,
                  ),
                ),
                if (meta != null)
                  Text(
                    meta.englishName,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          _goldLine(noor),
        ],
      ),
    );
  }

  Widget _goldLine(NoorTheme noor) => Expanded(
        child: Container(height: 1, color: noor.gold.withValues(alpha: 0.35)),
      );
}

/// The bismillah exactly as the dataset stores it, and the ayah text after it.
typedef _BismillahSplit = ({String bismillah, String remainder});

const String _bismillahReference = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ';

/// Splits the bismillah prefix off a surah-opening ayah.
///
/// The dataset's bismillah differs by a couple of diacritics in a few surahs,
/// so both sides are compared with the marks removed. Returns null when the
/// text does not open with the bismillah.
_BismillahSplit? _splitBismillah(String text) {
  final target = _normalizeArabic(_bismillahReference);
  final normalized = _normalizeArabic(text);
  if (!normalized.startsWith(target)) return null;

  var consumed = 0;
  var cut = 0;
  for (var i = 0; i < text.length; i++) {
    final code = text.codeUnitAt(i);
    if (_isArabicMark(code)) continue;
    consumed++;
    if (consumed == target.length) {
      var end = i + 1;
      while (end < text.length && _isArabicMark(text.codeUnitAt(end))) {
        end++;
      }
      cut = end;
      break;
    }
  }
  if (cut == 0 || cut >= text.length) return null;

  final bismillah = text.substring(0, cut).trim();
  final remainder = text.substring(cut).trimLeft();
  if (bismillah.isEmpty || remainder.isEmpty) return null;
  return (bismillah: bismillah, remainder: remainder);
}

bool _isArabicMark(int code) =>
    (code >= 0x0610 && code <= 0x061A) ||
    (code >= 0x064B && code <= 0x065F) ||
    code == 0x0670 ||
    (code >= 0x06D6 && code <= 0x06DC) ||
    (code >= 0x06DF && code <= 0x06E8) ||
    (code >= 0x06EA && code <= 0x06ED) ||
    (code >= 0x08D3 && code <= 0x08E1) ||
    (code >= 0x08E3 && code <= 0x08FF);

String _normalizeArabic(String text) {
  final buffer = StringBuffer();
  for (final code in text.runes) {
    if (_isArabicMark(code)) continue;
    var normalized = code;
    if (normalized == 0x0622 || normalized == 0x0623 || normalized == 0x0625 || normalized == 0x0671) {
      normalized = 0x0627; // alef variations
    } else if (normalized == 0x0649) {
      normalized = 0x064A; // alef maksura
    }
    buffer.writeCharCode(normalized);
  }
  return buffer.toString();
}
