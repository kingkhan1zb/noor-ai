import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n/home_strings.dart';
import '../../core/l10n/noor_l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/noor_icons.dart';
import 'noor_ornaments.dart';

/// Groups thousands: 6236 -> 6,236.
String _groupDigits(int value) {
  final digits = value.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

/// A fixed-width, shareable summary of the reader's Noor journey: streak,
/// verses read, Khatm progress, memorised verses and earned badges.
///
/// Same construction as `VerseShareCard`: asks for ~340 logical pixels and
/// shrinks to the available width when embedded somewhere narrower.
class ProgressShareCard extends StatelessWidget {
  const ProgressShareCard({
    super.key,
    required this.streak,
    required this.versesRead,
    required this.khatmPercent,
    required this.memorizedVerses,
    required this.badgesEarned,
  });

  final int streak;
  final int versesRead;
  final int khatmPercent;
  final int memorizedVerses;
  final int badgesEarned;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final strings = context.strings;
    final radius = BorderRadius.circular(NoorRadii.large);

    return Center(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth.isFinite && constraints.maxWidth < 340
              ? constraints.maxWidth
              : 340.0;
          return SizedBox(
            width: width,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: Semantics(
                label: strings.t('home.shareCardTitle'),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(color: noor.gold.withValues(alpha: 0.55)),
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
                              ? const <Color>[
                                  NoorColors.midnightSurface,
                                  NoorColors.midnightHigh,
                                  Color(0xFF12332B),
                                ]
                              : const <Color>[
                                  NoorColors.paperWarm,
                                  NoorColors.parchment,
                                  Color(0xFFE7F1E8),
                                ],
                        ),
                      ),
                      child: PatternBackdrop(
                        arabesque: true,
                        opacity: noor.isDark ? 0.07 : 0.05,
                        child: Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(22, 20, 22, 18),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  NoorLogoMark(size: 30),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          'Noor AI',
                                          style: theme.textTheme.labelLarge?.copyWith(
                                            fontFamily: NoorFonts.heading,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 0.4,
                                            color: noor.goldInk,
                                          ),
                                        ),
                                        Text(
                                          strings.t('home.shareCardTitle'),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  NoorIcon(NoorGlyph.star8, size: 18, color: noor.gold),
                                ],
                              ),
                              const SizedBox(height: 14),
                              GoldRule(),
                              const SizedBox(height: 14),
                              Row(
                                children: <Widget>[
                                  StreakLantern(streak: streak, size: 78),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          '$streak',
                                          style: theme.textTheme.headlineLarge?.copyWith(
                                            fontFamily: NoorFonts.heading,
                                            fontWeight: FontWeight.w700,
                                            height: 1,
                                            color: noor.isDark ? NoorColors.mintSoft : NoorColors.emeraldDeep,
                                            fontFeatures: const <FontFeature>[
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          strings.t('home.shareCardStreak'),
                                          style: theme.textTheme.bodySmall,
                                        ),
                                        const SizedBox(height: 8),
                                        NoorBadge(
                                          label: strings.home('home.badgesEarned', <String, Object>{
                                            'count': badgesEarned,
                                          }),
                                          glyph: NoorGlyph.medallion,
                                          tint: noor.goldInk,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: _ShareStat(
                                      value: '$khatmPercent%',
                                      label: strings.t('home.shareCardKhatm'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _ShareStat(
                                      value: _groupDigits(versesRead),
                                      label: strings.t('home.shareCardVerse'),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: _ShareStat(
                                      value: _groupDigits(memorizedVerses),
                                      label: strings.t('home.shareCardMemorized'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _ShareStat(
                                      value: '$badgesEarned',
                                      label: strings.t('home.shareCardBadges'),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              GoldRule(),
                              const SizedBox(height: 10),
                              Row(
                                children: <Widget>[
                                  NoorLogoMark(size: 18),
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
                                  NoorIcon(
                                    NoorGlyph.star8,
                                    size: 11,
                                    color: noor.gold.withValues(alpha: 0.7),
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

class _ShareStat extends StatelessWidget {
  const _ShareStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 9, 12, 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(NoorRadii.small),
        border: Border.all(color: noor.gold.withValues(alpha: 0.24)),
        color: noor.gold.withValues(alpha: noor.isDark ? 0.05 : 0.04),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontFamily: NoorFonts.heading,
              fontWeight: FontWeight.w700,
              height: 1.1,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}

/// A short plain-text version of the card, used for "Copy summary" and as the
/// web fallback (and share-sheet caption on mobile).
String progressSummaryText(
  BuildContext context, {
  required int streak,
  required int versesRead,
  required int khatmPercent,
  required int memorizedVerses,
  required int badgesEarned,
}) =>
    context.strings.home('home.progressSummary', <String, Object>{
      'streak': streak,
      'verses': _groupDigits(versesRead),
      'percent': khatmPercent,
      'memorized': _groupDigits(memorizedVerses),
      'badges': badgesEarned,
    });

/// Opens the progress card in a dialog with share, copy and close actions.
///
/// "Share" captures the card behind a [RepaintBoundary] as a PNG and hands it
/// to share_plus; on the web it falls back to sharing the text summary.
Future<void> showProgressShareCard(
  BuildContext context, {
  required int streak,
  required int versesRead,
  required int khatmPercent,
  required int memorizedVerses,
  required int badgesEarned,
}) {
  final boundaryKey = GlobalKey();
  final summary = progressSummaryText(
    context,
    streak: streak,
    versesRead: versesRead,
    khatmPercent: khatmPercent,
    memorizedVerses: memorizedVerses,
    badgesEarned: badgesEarned,
  );
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final strings = dialogContext.strings;
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                RepaintBoundary(
                  key: boundaryKey,
                  child: ProgressShareCard(
                    streak: streak,
                    versesRead: versesRead,
                    khatmPercent: khatmPercent,
                    memorizedVerses: memorizedVerses,
                    badgesEarned: badgesEarned,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  runSpacing: 6,
                  children: <Widget>[
                    FilledButton.icon(
                      icon: const Icon(Icons.share_rounded, size: 18),
                      label: Text(strings.t('home.share')),
                      onPressed: () => _shareProgress(dialogContext, boundaryKey, summary),
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: Text(strings.t('home.copySummary')),
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: summary));
                        if (!dialogContext.mounted) return;
                        ScaffoldMessenger.maybeOf(dialogContext)?.showSnackBar(
                          SnackBar(content: Text(strings.t('home.summaryCopied'))),
                        );
                      },
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      child: Text(strings.t('common.close')),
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

Future<void> _shareProgress(
  BuildContext context,
  GlobalKey boundaryKey,
  String summary,
) async {
  try {
    if (kIsWeb) {
      await SharePlus.instance.share(ShareParams(text: summary, subject: 'Noor AI'));
      return;
    }
    final renderObject = boundaryKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) return;
    // The boundary must have painted before it can be captured.
    await WidgetsBinding.instance.endOfFrame;
    final image = await renderObject.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) return;
    final bytes = data.buffer.asUint8List();
    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[
          XFile.fromData(bytes, mimeType: 'image/png', name: 'noor-progress.png'),
        ],
        // Some platforms ignore XFile.name; this keeps the file name stable.
        fileNameOverrides: <String>['noor-progress.png'],
        text: summary,
        subject: 'Noor AI',
      ),
    );
  } on Object {
    if (!context.mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(context.strings.t('home.shareFailed'))),
    );
  }
}
