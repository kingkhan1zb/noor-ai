import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n/home_strings.dart';
import '../../core/l10n/noor_l10n.dart';
import '../../core/prayer/hijri_calendar.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/noor_icons.dart';
import 'noor_ornaments.dart';

const String _certificateFileName = 'noor-khatm-certificate.png';

String _groupDigits(int value) {
  final digits = value.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

/// The first day the cumulative reading log reached a full Khatm, or null
/// when it never did.
///
/// The reading log stores verses per day (`yyyy-MM-dd`), so summing the days
/// in order gives the day the app's Khatm progress first hit 100%.
DateTime? khatmCompletionDate(Map<String, int> readingLog, {int target = 6236}) {
  final keys = readingLog.keys.toList()..sort();
  var total = 0;
  for (final key in keys) {
    total += readingLog[key] ?? 0;
    if (total < target) continue;
    final parts = key.split('-');
    if (parts.length != 3) return null;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return null;
    return DateTime(year, month, day);
  }
  return null;
}

/// A shareable certificate for a completed Khatm: the reader's name, the
/// completion date in both calendars, gold ornaments and the Noor AI seal.
///
/// Same construction as `ProgressShareCard`: fixed ~340 logical pixels wide,
/// shrinking to the available width when embedded somewhere narrower.
class KhatmCertificateCard extends StatelessWidget {
  const KhatmCertificateCard({
    super.key,
    required this.name,
    required this.completedOn,
    this.versesRead = 6236,
  });

  final String name;
  final DateTime completedOn;
  final int versesRead;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final strings = context.strings;
    final urdu = strings.isUrdu;
    final hijri = HijriDate.fromGregorian(completedOn);
    final hijriLabel = urdu
        ? '${hijri.day} ${hijri.monthNameArabic} ${hijri.year} ${strings.home('home.hijriEra')}'
        : '${hijri.day} ${hijri.monthNameEnglish} ${hijri.year} ${strings.home('home.hijriEra')}';
    final gregorianLabel = MaterialLocalizations.of(context).formatMediumDate(completedOn);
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
                label: strings.home('home.khatmCertificate'),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(color: noor.gold.withValues(alpha: 0.6)),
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
                        child: CustomPaint(
                          painter: _CertificateFramePainter(gold: noor.gold),
                          child: Padding(
                            padding: const EdgeInsetsDirectional.fromSTEB(24, 22, 24, 20),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    NoorLogoMark(size: 26),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Noor AI',
                                        style: theme.textTheme.labelLarge?.copyWith(
                                          fontFamily: NoorFonts.heading,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.4,
                                          color: noor.goldInk,
                                        ),
                                      ),
                                    ),
                                    NoorIcon(NoorGlyph.star8, size: 16, color: noor.gold),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                GoldRule(),
                                const SizedBox(height: 16),
                                Center(
                                  child: NoorIcon(
                                    NoorGlyph.medallion,
                                    size: 30,
                                    color: noor.goldInk,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  strings.home('home.khatmCertificateTitle'),
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontFamily: NoorFonts.heading,
                                    fontWeight: FontWeight.w700,
                                    color: noor.goldInk,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  strings.home('home.khatmCertificateIntro'),
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodySmall,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  name,
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.headlineSmall?.copyWith(
                                    fontFamily: NoorFonts.heading,
                                    fontWeight: FontWeight.w700,
                                    height: 1.25,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  strings.home('home.khatmCertificateBody'),
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodySmall,
                                ),
                                const SizedBox(height: 16),
                                Center(
                                  child: NoorProgressRing(
                                    value: 1,
                                    size: 58,
                                    strokeWidth: 4,
                                    child: NoorIcon(
                                      NoorGlyph.book,
                                      size: 22,
                                      color: noor.goldInk,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Center(
                                  child: NoorBadge(
                                    label: strings.home(
                                      'home.khatmCertificateVerses',
                                      <String, Object>{'count': _groupDigits(versesRead)},
                                    ),
                                    glyph: NoorGlyph.star8,
                                    tint: noor.goldInk,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                _CertificateDate(
                                  icon: Icons.calendar_month_rounded,
                                  label: strings.home('home.khatmCompletedOn'),
                                  value: gregorianLabel,
                                ),
                                const SizedBox(height: 6),
                                _CertificateDate(
                                  icon: Icons.nightlight_round,
                                  label: strings.home('home.khatmHijriLabel'),
                                  value: hijriLabel,
                                ),
                                const SizedBox(height: 16),
                                GoldRule(),
                                const SizedBox(height: 14),
                                Center(child: _NoorSeal(label: strings.home('home.khatmSeal'))),
                                const SizedBox(height: 8),
                                Text(
                                  strings.home('home.khatmAlhamdulillah'),
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontStyle: FontStyle.italic,
                                    color: noor.goldInk,
                                  ),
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
            ),
          );
        },
      ),
    );
  }
}

class _CertificateDate extends StatelessWidget {
  const _CertificateDate({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: <Widget>[
        Icon(icon, size: 15, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            '$label · $value',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall,
          ),
        ),
      ],
    );
  }
}

/// The round gold "Noor AI" seal at the bottom of the certificate.
class _NoorSeal extends StatelessWidget {
  const _NoorSeal({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(NoorRadii.pill),
        border: Border.all(color: noor.gold.withValues(alpha: 0.65)),
        color: noor.gold.withValues(alpha: 0.08),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          NoorLogoMark(size: 22),
          const SizedBox(width: 7),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Noor AI',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontFamily: NoorFonts.heading,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                  color: noor.goldInk,
                ),
              ),
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(fontSize: 9),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Double gold hairline with corner diamonds, drawn inside the certificate.
class _CertificateFramePainter extends CustomPainter {
  const _CertificateFramePainter({required this.gold});

  final Color gold;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 60 || size.height < 60) return;
    final outerPaint = Paint()
      ..color = gold.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final innerPaint = Paint()
      ..color = gold.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    final outer = RRect.fromRectAndRadius(
      Rect.fromLTWH(9, 9, size.width - 18, size.height - 18),
      const Radius.circular(20),
    );
    final inner = RRect.fromRectAndRadius(
      Rect.fromLTWH(14, 14, size.width - 28, size.height - 28),
      const Radius.circular(16),
    );
    canvas.drawRRect(outer, outerPaint);
    canvas.drawRRect(inner, innerPaint);

    final diamondPaint = Paint()..color = gold.withValues(alpha: 0.55);
    for (final corner in <Offset>[
      Offset(9, 9),
      Offset(size.width - 9, 9),
      Offset(9, size.height - 9),
      Offset(size.width - 9, size.height - 9),
    ]) {
      final path = Path()
        ..moveTo(corner.dx, corner.dy - 4)
        ..lineTo(corner.dx + 4, corner.dy)
        ..lineTo(corner.dx, corner.dy + 4)
        ..lineTo(corner.dx - 4, corner.dy)
        ..close();
      canvas.drawPath(path, diamondPaint);
    }
  }

  @override
  bool shouldRepaint(_CertificateFramePainter oldDelegate) => oldDelegate.gold != gold;
}

/// Opens the Khatm certificate in a dialog with share, copy and close actions.
///
/// "Share" captures the certificate behind a [RepaintBoundary] as a PNG and
/// hands it to share_plus; on the web it falls back to sharing the text.
Future<void> showKhatmCertificate(
  BuildContext context, {
  required String name,
  DateTime? completedOn,
  int versesRead = 6236,
}) {
  final boundaryKey = GlobalKey();
  final date = completedOn ?? DateTime.now();
  final hijri = HijriDate.fromGregorian(date);
  final summary = _certificateSummary(context, name: name, date: date, hijri: hijri);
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
                  child: KhatmCertificateCard(
                    name: name,
                    completedOn: date,
                    versesRead: versesRead,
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
                      label: Text(strings.home('home.share')),
                      onPressed: () => _shareCertificate(dialogContext, boundaryKey, summary),
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: Text(strings.home('home.copyCertificateText')),
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: summary));
                        if (!dialogContext.mounted) return;
                        ScaffoldMessenger.maybeOf(dialogContext)?.showSnackBar(
                          SnackBar(content: Text(strings.home('home.certificateCopied'))),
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

String _certificateSummary(
  BuildContext context, {
  required String name,
  required DateTime date,
  required HijriDate hijri,
}) {
  final strings = context.strings;
  final urdu = strings.isUrdu;
  final hijriLabel = urdu
      ? '${hijri.day} ${hijri.monthNameArabic} ${hijri.year} ${strings.home('home.hijriEra')}'
      : '${hijri.day} ${hijri.monthNameEnglish} ${hijri.year} ${strings.home('home.hijriEra')}';
  return strings.home('home.khatmCertificateSummary', <String, Object>{
    'name': name,
    'date': MaterialLocalizations.of(context).formatMediumDate(date),
    'hijri': hijriLabel,
  });
}

Future<void> _shareCertificate(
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
          XFile.fromData(bytes, mimeType: 'image/png', name: _certificateFileName),
        ],
        // Some platforms ignore XFile.name; this keeps the file name stable.
        fileNameOverrides: <String>[_certificateFileName],
        text: summary,
        subject: 'Noor AI',
      ),
    );
  } on Object {
    if (!context.mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(context.strings.home('home.shareFailed'))),
    );
  }
}
