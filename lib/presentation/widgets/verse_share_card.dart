import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/reading_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/quran_models.dart';
import 'noor_ornaments.dart';

/// A fixed-width, shareable card for a single ayah: parchment/emerald palette,
/// ornamental pattern, the Uthmani text, its meaning, and the Noor AI mark.
///
/// The card is layout-safe: it asks for ~360 logical pixels but shrinks to the
/// available width when embedded somewhere narrower.
class VerseShareCard extends StatelessWidget {
  const VerseShareCard({super.key, required this.verse, required this.surah});

  final Verse verse;
  final SurahMeta surah;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final ink = theme.colorScheme.onSurface;
    final muted = theme.colorScheme.onSurfaceVariant;
    final radius = BorderRadius.circular(NoorRadii.large);

    return Center(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth.isFinite && constraints.maxWidth < 360
              ? constraints.maxWidth
              : 360.0;
          return SizedBox(
            width: width,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: Semantics(
                label: context.reading('reading.verseCardSemantics', <String, Object>{
                  'surah': surah.englishName,
                  'surahNumber': surah.number,
                  'verse': verse.numberInSurah,
                }),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(color: noor.gold.withValues(alpha: 0.5)),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: Colors.black.withValues(alpha: noor.isDark ? 0.35 : 0.12),
                        blurRadius: 26,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: radius,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: AlignmentDirectional.topStart,
                          end: AlignmentDirectional.bottomEnd,
                          colors: noor.isDark
                              ? const <Color>[NoorColors.midnightSurface, NoorColors.midnightHigh, Color(0xFF12332B)]
                              : const <Color>[NoorColors.paperWarm, NoorColors.parchment, Color(0xFFE7F1E8)],
                        ),
                      ),
                      child: PatternBackdrop(
                        arabesque: true,
                        opacity: noor.isDark ? 0.06 : 0.05,
                        child: Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(22, 20, 22, 18),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  RubElHizbBadge(number: surah.number, size: 38, highlight: true),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          surah.englishName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.titleMedium?.copyWith(
                                            fontFamily: NoorFonts.heading,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Text(
                                          '${surah.englishNameTranslation} · ${context.reading('reading.ayah')} ${verse.numberInSurah}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  AyahMedallion(number: verse.numberInSurah, size: 32),
                                ],
                              ),
                              const SizedBox(height: 14),
                              GoldRule(),
                              const SizedBox(height: 14),
                              Directionality(
                                textDirection: TextDirection.rtl,
                                child: Text(
                                  verse.arabic,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: NoorFonts.quran,
                                    fontFamilyFallback: const <String>[NoorFonts.quranFallback],
                                    fontSize: 20,
                                    height: 2.0,
                                    color: ink,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                verse.translation,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  height: 1.55,
                                  color: ink.withValues(alpha: 0.78),
                                ),
                              ),
                              const SizedBox(height: 16),
                              GoldRule(),
                              const SizedBox(height: 10),
                              Row(
                                children: <Widget>[
                                  NoorLogoMark(size: 20),
                                  const SizedBox(width: 7),
                                  Text(
                                    'Noor AI',
                                    style: theme.textTheme.labelMedium?.copyWith(
                                      fontFamily: NoorFonts.heading,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.4,
                                      color: noor.goldInk,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    '${surah.number}:${verse.numberInSurah}',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: muted,
                                      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Opens [VerseShareCard] in a dialog with a copy and a close action.
Future<void> showVerseShareCard(
  BuildContext context, {
  required Verse verse,
  required SurahMeta surah,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                VerseShareCard(verse: verse, surah: surah),
                const SizedBox(height: 14),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  runSpacing: 6,
                  children: <Widget>[
                    FilledButton.icon(
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: Text(context.reading('reading.copyText')),
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: _shareText(verse, surah)));
                        if (!dialogContext.mounted) return;
                        Navigator.of(dialogContext).pop();
                        if (!context.mounted) return;
                        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                          SnackBar(content: Text(context.reading('reading.verseCopied'))),
                        );
                      },
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      child: Text(context.reading('common.close')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

String _shareText(Verse verse, SurahMeta surah) {
  final reference = '${surah.englishName} ${surah.number}:${verse.numberInSurah}';
  return '${verse.arabic}\n\n${verse.translation}\n\n$reference · Noor AI'
      '\nOpen in Noor AI: noorai://surah/${surah.number}/${verse.numberInSurah}';
}
