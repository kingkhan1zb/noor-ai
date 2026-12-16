import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/l10n/page_mode_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../data/models/quran_models.dart';
import '../../../state/study_controller.dart';
import '../../widgets/mushaf_page_view.dart';
import '../../widgets/noor_ornaments.dart';
import 'reader_screen.dart';

/// Every verse of prostration in the bundled Qur'an, in mushaf order.
///
/// Tapping an entry opens it in the reader at that ayah.
class SajdaListScreen extends StatefulWidget {
  const SajdaListScreen({super.key});

  @override
  State<SajdaListScreen> createState() => _SajdaListScreenState();
}

class _SajdaListScreenState extends State<SajdaListScreen> {
  QuranPageIndex? _index;
  Map<int, SurahMeta> _surahs = const <int, SurahMeta>{};
  bool _loadScheduled = false;

  void _scheduleLoad(StudyController study) {
    if (_loadScheduled) return;
    _loadScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      study.loadQuran();
    });
  }

  @override
  Widget build(BuildContext context) {
    final study = context.watch<StudyController>();
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);

    if (!study.quranLoaded && study.error == null) _scheduleLoad(study);
    if (study.quranLoaded) {
      _index ??= QuranPageIndex.fromRepository(study.quran);
      if (_surahs.isEmpty) {
        _surahs = <int, SurahMeta>{
          for (final surah in study.quran.surahs) surah.number: surah,
        };
      }
    }
    final pageIndex = _index;
    final verses = pageIndex?.sajdaVerses ?? const <Verse>[];

    return Scaffold(
      appBar: AppBar(title: Text(context.pageMode('page.sajdaVerses'))),
      body: study.error != null
          ? Center(
              child: Text(
                context.pageMode('page.error'),
                style: TextStyle(color: theme.colorScheme.error),
              ),
            )
          : pageIndex == null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const CircularProgressIndicator(),
                      const SizedBox(height: 16),
                      Text(context.pageMode('page.loading'), style: theme.textTheme.bodyMedium),
                    ],
                  ),
                )
              : verses.isEmpty
                  ? Center(
                      child: NoorEmptyState(
                        title: context.pageMode('page.noSajda'),
                        message: context.pageMode('page.sajdaSubtitle'),
                        glyph: NoorGlyph.medallion,
                      ),
                    )
                  : Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 780),
                        child: ListView.separated(
                          padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 20, 32),
                          itemCount: verses.length + 1,
                          separatorBuilder: (_, index) => const SizedBox(height: 10),
                          itemBuilder: (context, i) {
                            if (i == 0) {
                              return Padding(
                                padding: const EdgeInsetsDirectional.only(bottom: 4),
                                child: Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        context.pageMode('page.sajdaSubtitle'),
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ),
                                    NoorBadge(
                                      label: context.pageMode('page.sajdaCount', <String, Object>{
                                        'count': verses.length,
                                      }),
                                      glyph: NoorGlyph.medallion,
                                      tint: noor.goldInk,
                                    ),
                                  ],
                                ),
                              );
                            }
                            final verse = verses[i - 1];
                            final surah = _surahs[verse.surahNumber];
                            return SoftCard(
                              key: Key('sajda_${verse.globalNumber}'),
                              padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 12, 12),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => ReaderScreen(
                                    surahNumber: verse.surahNumber,
                                    initialVerse: verse.numberInSurah,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: <Widget>[
                                  AyahMedallion(number: verse.numberInSurah, size: 44),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Row(
                                          crossAxisAlignment: CrossAxisAlignment.baseline,
                                          textBaseline: TextBaseline.alphabetic,
                                          children: <Widget>[
                                            Expanded(
                                              child: Text(
                                                surah?.englishName ?? 'Surah ${verse.surahNumber}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: theme.textTheme.titleMedium?.copyWith(
                                                  fontFamily: NoorFonts.heading,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                            if (surah != null) ...<Widget>[
                                              const SizedBox(width: 8),
                                              Text(
                                                surah.arabicName,
                                                textDirection: TextDirection.rtl,
                                                style: TextStyle(
                                                  fontFamily: NoorFonts.arabicHeading,
                                                  fontSize: 16,
                                                  height: 1.4,
                                                  color: noor.isDark
                                                      ? NoorColors.mintSoft
                                                      : NoorColors.emeraldDeep,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '${verse.reference} · ${context.pageMode('page.pageLine', <String, Object>{'page': verse.page})}',
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  NoorIcon(NoorGlyph.medallion, size: 18, color: noor.goldInk),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
    );
  }
}
