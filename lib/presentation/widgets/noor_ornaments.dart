import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/noor_icons.dart';
import '../../core/theme/noor_motion.dart';

/// Converts Western digits to Arabic-Indic digits for display-only ornaments
/// (ayah medallions, counters). Never used to change Qur'anic text.
String toArabicIndic(int value) {
  const digits = <String>['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return value
      .toString()
      .split('')
      .map((char) {
        final index = int.tryParse(char);
        return index == null ? char : digits[index];
      })
      .join();
}

/// Low-opacity Islamic geometric pattern used only in margins, headers and
/// backgrounds.
class PatternBackdrop extends StatelessWidget {
  const PatternBackdrop({
    super.key,
    required this.child,
    this.opacity,
    this.arabesque = false,
    this.cell = 68,
  });

  final Widget child;
  final double? opacity;
  final bool arabesque;
  final double cell;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: arabesque
                  ? ArabesquePainter(
                      color: noor.gold,
                      opacity: opacity ?? noor.patternOpacity,
                    )
                  : IslamicPatternPainter(
                      color: noor.gold,
                      opacity: opacity ?? noor.patternOpacity,
                      cell: cell,
                    ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class IslamicPatternPainter extends CustomPainter {
  const IslamicPatternPainter({
    required this.color,
    this.opacity = 0.06,
    this.cell = 68,
    this.strokeWidth = 1,
  });

  final Color color;
  final double opacity;
  final double cell;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final paint = Paint()
      ..color = color.withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final cols = (size.width / cell).ceil() + 1;
    final rows = (size.height / cell).ceil() + 1;
    for (var cx = 0; cx < cols; cx++) {
      for (var cy = 0; cy < rows; cy++) {
        final center = Offset(cx * cell + cell / 2, cy * cell + cell / 2);
        _star(canvas, center, cell * 0.22, paint);

        // Lattice links to the next star.
        final r = cell * 0.22;
        canvas.drawLine(center + Offset(r, 0), center + Offset(cell - r, 0), paint);
        canvas.drawLine(center + Offset(0, r), center + Offset(0, cell - r), paint);
        canvas.drawLine(
          center + Offset(r * 0.7, r * 0.7),
          center + Offset(cell - r * 0.7, cell - r * 0.7),
          paint,
        );
        canvas.drawLine(
          center + Offset(cell - r * 0.7, r * 0.7),
          center + Offset(r * 0.7, cell - r * 0.7),
          paint,
        );

        // Corner diamonds complete the tiling.
        final corner = Offset(cx * cell, cy * cell);
        final diamond = Path()
          ..moveTo(corner.dx, corner.dy - 4)
          ..lineTo(corner.dx + 4, corner.dy)
          ..lineTo(corner.dx, corner.dy + 4)
          ..lineTo(corner.dx - 4, corner.dy)
          ..close();
        canvas.drawPath(diamond, paint);
      }
    }
  }

  void _star(Canvas canvas, Offset center, double radius, Paint paint) {
    final path = Path();
    for (var i = 0; i < 16; i++) {
      final r = i.isEven ? radius : radius * 0.6;
      final angle = -math.pi / 2 + i * math.pi / 8;
      final point = center + Offset(math.cos(angle), math.sin(angle)) * r;
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(IslamicPatternPainter old) =>
      old.color != color || old.opacity != opacity || old.cell != cell;
}

/// A vegetal arabesque scroll, used in corners and behind hero content.
class ArabesquePainter extends CustomPainter {
  const ArabesquePainter({required this.color, this.opacity = 0.06, this.flip = false});

  final Color color;
  final double opacity;
  final bool flip;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;
    final w = size.width;
    final h = size.height;
    if (w <= 4 || h <= 4) return;

    final stem = Path()
      ..moveTo(0, h * 0.15)
      ..cubicTo(w * 0.32, h * 0.1, w * 0.3, h * 0.5, w * 0.16, h * 0.72)
      ..cubicTo(w * 0.06, h * 0.88, w * 0.24, h * 0.98, w * 0.46, h * 0.9);
    canvas.drawPath(stem, paint);

    for (var i = 0; i < 5; i++) {
      final t = (i + 1) / 6;
      final base = Offset(w * (0.08 + t * 0.28), h * (0.2 + t * 0.56));
      final leaf = Path()
        ..moveTo(base.dx, base.dy)
        ..quadraticBezierTo(base.dx + 26, base.dy - 18, base.dx + 40, base.dy + 2)
        ..quadraticBezierTo(base.dx + 20, base.dy + 10, base.dx, base.dy);
      canvas.drawPath(leaf, paint);
      canvas.drawCircle(base + const Offset(40, 2), 2.2, paint);
    }

    final bloom = Offset(w * 0.16, h * 0.72);
    for (var i = 0; i < 6; i++) {
      final angle = i * math.pi / 3;
      canvas.drawOval(
        Rect.fromCenter(
          center: bloom + Offset(math.cos(angle), math.sin(angle)) * 8,
          width: 12,
          height: 7,
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(ArabesquePainter old) => old.color != color || old.opacity != opacity;
}

/// A soft paper card with a hairline border, used across the app.
class SoftCard extends StatelessWidget {
  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.onTap,
    this.radius,
    this.gradient,
    this.borderColor,
    this.semanticLabel,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double? radius;
  final Gradient? gradient;
  final Color? borderColor;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    final theme = Theme.of(context);
    final r = radius ?? NoorRadii.card;
    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(r),
        gradient: gradient ??
            LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: noor.cardGradient,
            ),
        border: Border.all(color: borderColor ?? theme.colorScheme.outline.withValues(alpha: 0.8)),
      ),
      child: child,
    );
    final wrapped = onTap == null
        ? content
        : Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(r),
              onTap: onTap,
              child: content,
            ),
          );
    return Semantics(
      label: semanticLabel,
      container: semanticLabel != null,
      button: onTap != null,
      child: wrapped,
    );
  }
}

/// A small gold rule with a central diamond, for section breaks.
class GoldRule extends StatelessWidget {
  const GoldRule({super.key, this.width});

  final double? width;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Expanded(child: _line(noor.gold.withValues(alpha: 0.35))),
            Transform.rotate(
              angle: math.pi / 4,
              child: Container(
                width: 7,
                height: 7,
                margin: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: noor.gold.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(1.5),
                ),
              ),
            ),
            Expanded(child: _line(noor.gold.withValues(alpha: 0.35))),
          ],
        ),
      ),
    );
  }

  Widget _line(Color color) => Container(height: 1, color: color);
}

/// Section heading in the Noor style: Lora title with an optional trailing.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.arabic,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final String? arabic;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 4,
                    height: 18,
                    margin: const EdgeInsetsDirectional.only(end: 10),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[noor.gold, noor.accent],
                      ),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Flexible(child: Text(title, style: theme.textTheme.titleMedium)),
                  if (arabic != null) ...<Widget>[
                    const SizedBox(width: 10),
                    Text(
                      arabic!,
                      style: TextStyle(
                        fontFamily: NoorFonts.arabicHeading,
                        fontSize: 17,
                        color: noor.goldInk,
                      ),
                    ),
                  ],
                ],
              ),
              if (subtitle != null) ...<Widget>[
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 14),
                  child: Text(subtitle!, style: theme.textTheme.bodySmall),
                ),
              ],
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// Surah-number badge built from the rub el hizb (eight-point star).
class RubElHizbBadge extends StatelessWidget {
  const RubElHizbBadge({
    super.key,
    required this.number,
    this.size = 48,
    this.highlight = false,
    this.arabicDigits = false,
  });

  final int number;
  final double size;
  final bool highlight;
  final bool arabicDigits;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    final theme = Theme.of(context);
    final label = arabicDigits ? toArabicIndic(number) : '$number';
    return Semantics(
      label: 'Surah number $number',
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            CustomPaint(
              size: Size.square(size),
              painter: _StarBadgePainter(
                fill: highlight
                    ? noor.gold.withValues(alpha: 0.22)
                    : theme.colorScheme.primaryContainer.withValues(alpha: noor.isDark ? 0.55 : 0.9),
                border: noor.gold.withValues(alpha: 0.55),
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontFamily: arabicDigits ? NoorFonts.arabicHeading : NoorFonts.body,
                fontSize: size * 0.3,
                fontWeight: FontWeight.w700,
                color: noor.isDark ? NoorColors.mintSoft : NoorColors.emeraldDeep,
                height: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StarBadgePainter extends CustomPainter {
  const _StarBadgePainter({required this.fill, required this.border});

  final Color fill;
  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 1;
    final path = Path();
    for (var i = 0; i < 16; i++) {
      final r = i.isEven ? radius : radius * 0.72;
      final angle = -math.pi / 2 + i * math.pi / 8;
      final point = center + Offset(math.cos(angle), math.sin(angle)) * r;
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(_StarBadgePainter old) => old.fill != fill || old.border != border;
}

/// Ornamental ayah-end medallion showing the verse number in Arabic-Indic
/// digits (display only).
class AyahMedallion extends StatelessWidget {
  const AyahMedallion({super.key, required this.number, this.size = 30});

  final int number;
  final double size;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    return Semantics(
      label: 'Verse $number',
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            CustomPaint(
              size: Size.square(size),
              painter: _MedallionPainter(color: noor.gold),
            ),
            Padding(
              padding: EdgeInsets.only(top: size * 0.02),
              child: Text(
                toArabicIndic(number),
                style: TextStyle(
                  fontFamily: NoorFonts.arabicHeading,
                  fontSize: size * 0.33,
                  height: 1,
                  color: noor.goldInk,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MedallionPainter extends CustomPainter {
  const _MedallionPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 1;
    final stroke = Paint()
      ..color = color.withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final path = Path();
    for (var i = 0; i < 16; i++) {
      final radius = i.isEven ? r : r * 0.76;
      final angle = -math.pi / 2 + i * math.pi / 8;
      final point = center + Offset(math.cos(angle), math.sin(angle)) * radius;
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    canvas.drawPath(path, stroke);
    canvas.drawCircle(center, r * 0.62, stroke);
  }

  @override
  bool shouldRepaint(_MedallionPainter old) => old.color != color;
}

/// A mushaf-style surah header cartouche.
class SurahCartouche extends StatelessWidget {
  const SurahCartouche({
    super.key,
    required this.arabicName,
    required this.englishName,
    required this.metaLine,
    this.badge,
  });

  final String arabicName;
  final String englishName;
  final String metaLine;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    final theme = Theme.of(context);
    return CustomPaint(
      painter: _CartouchePainter(gold: noor.gold, fill: noor.isDark ? NoorColors.midnightHigh : NoorColors.paperWarm),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
        child: Row(
          children: <Widget>[
            if (badge != null) ...<Widget>[badge!, const SizedBox(width: 14)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    arabicName,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontFamily: NoorFonts.arabicHeading,
                      fontSize: 24,
                      height: 1.4,
                      color: noor.isDark ? NoorColors.mintSoft : NoorColors.emeraldDeep,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    englishName,
                    style: theme.textTheme.titleMedium?.copyWith(fontFamily: NoorFonts.heading),
                  ),
                  const SizedBox(height: 2),
                  Text(metaLine, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CartouchePainter extends CustomPainter {
  const _CartouchePainter({required this.gold, required this.fill});

  final Color gold;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final outer = Path()
      ..moveTo(10, h - 4)
      ..lineTo(10, 16)
      ..quadraticBezierTo(10, 10, 18, 9)
      ..lineTo(w / 2 - 8, 9)
      ..quadraticBezierTo(w / 2, 2, w / 2 + 8, 9)
      ..lineTo(w - 18, 9)
      ..quadraticBezierTo(w - 10, 10, w - 10, 16)
      ..lineTo(w - 10, h - 4)
      ..close();
    canvas.drawPath(outer, Paint()..color = fill);
    canvas.drawPath(
      outer,
      Paint()
        ..color = gold.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
    final inner = Path()
      ..moveTo(14, h - 8)
      ..lineTo(14, 17)
      ..quadraticBezierTo(14, 13, 21, 12.4)
      ..lineTo(w / 2 - 6, 12.4)
      ..quadraticBezierTo(w / 2, 6.5, w / 2 + 6, 12.4)
      ..lineTo(w - 21, 12.4)
      ..quadraticBezierTo(w - 14, 13, w - 14, 17)
      ..lineTo(w - 14, h - 8);
    canvas.drawPath(
      inner,
      Paint()
        ..color = gold.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
    // Finial
    final finial = Path()
      ..moveTo(w / 2, 0)
      ..lineTo(w / 2 + 4, 6)
      ..lineTo(w / 2, 10)
      ..lineTo(w / 2 - 4, 6)
      ..close();
    canvas.drawPath(finial, Paint()..color = gold.withValues(alpha: 0.7));
    // Bottom diamonds
    for (final x in <double>[w * 0.3, w * 0.5, w * 0.7]) {
      final diamond = Path()
        ..moveTo(x, h - 7)
        ..lineTo(x + 3, h - 4)
        ..lineTo(x, h - 1)
        ..lineTo(x - 3, h - 4)
        ..close();
      canvas.drawPath(diamond, Paint()..color = gold.withValues(alpha: 0.45));
    }
  }

  @override
  bool shouldRepaint(_CartouchePainter old) => old.gold != gold || old.fill != fill;
}

/// A static double gold hairline frame with arabesque corners, drawn behind
/// the mushaf page content.
class MushafPageFrame extends StatelessWidget {
  const MushafPageFrame({super.key, required this.child, this.ornate = true});

  final Widget child;
  final bool ornate;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    return CustomPaint(
      painter: _PageFramePainter(gold: noor.gold, ornate: ornate),
      child: child,
    );
  }
}

class _PageFramePainter extends CustomPainter {
  const _PageFramePainter({required this.gold, required this.ornate});

  final Color gold;
  final bool ornate;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 40 || size.height < 40) return;
    final paint = Paint()
      ..color = gold.withValues(alpha: 0.34)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    final outer = RRect.fromRectAndRadius(
      Rect.fromLTWH(6, 6, size.width - 12, size.height - 12),
      const Radius.circular(18),
    );
    final inner = RRect.fromRectAndRadius(
      Rect.fromLTWH(11, 11, size.width - 22, size.height - 22),
      const Radius.circular(14),
    );
    canvas.drawRRect(outer, paint);
    canvas.drawRRect(inner, paint..color = gold.withValues(alpha: 0.16));
    if (!ornate) return;
    // Corner flourishes
    for (final corner in <Offset>[
      const Offset(20, 20),
      Offset(size.width - 20, 20),
      Offset(20, size.height - 20),
      Offset(size.width - 20, size.height - 20),
    ]) {
      final sx = corner.dx < size.width / 2 ? 1 : -1;
      final sy = corner.dy < size.height / 2 ? 1 : -1;
      final path = Path()
        ..moveTo(corner.dx, corner.dy + 10 * sy)
        ..quadraticBezierTo(
          corner.dx + 2 * sx,
          corner.dy + 2 * sy,
          corner.dx + 10 * sx,
          corner.dy,
        );
      canvas.drawPath(
        path,
        Paint()
          ..color = gold.withValues(alpha: 0.4)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
      canvas.drawCircle(
        corner + Offset(6.0 * sx, 6.0 * sy),
        1.6,
        Paint()..color = gold.withValues(alpha: 0.4),
      );
    }
  }

  @override
  bool shouldRepaint(_PageFramePainter old) => old.gold != gold || old.ornate != ornate;
}

/// Time-of-day sky for the home and auth hero. Purely cosmetic.
class NoorSky {
  const NoorSky._(this.colors, this.horizon, this.stars, this.moon);

  final List<Color> colors;
  final Color horizon;
  final double stars;
  final bool moon;

  static NoorSky forContext(BuildContext context, {DateTime? now}) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hour = (now ?? DateTime.now()).hour;
    if (dark) {
      return const NoorSky._(
        <Color>[Color(0xFF0A1A16), Color(0xFF0F2420), Color(0xFF13302A)],
        Color(0xFF1E4A3E),
        1,
        true,
      );
    }
    if (hour >= 5 && hour < 8) {
      return const NoorSky._(
        <Color>[Color(0xFFFBEBD7), Color(0xFFF6DFC8), Color(0xFFE4EEE3)],
        Color(0xFFB9CDBB),
        0.35,
        true,
      );
    }
    if (hour >= 8 && hour < 16) {
      return const NoorSky._(
        <Color>[Color(0xFFF7F1DF), Color(0xFFE9F0E1), Color(0xFFDBEAE1)],
        Color(0xFFAFC9B8),
        0.12,
        false,
      );
    }
    if (hour >= 16 && hour < 19) {
      return const NoorSky._(
        <Color>[Color(0xFFF8E7D4), Color(0xFFEFD9CF), Color(0xFFDCE5E6)],
        Color(0xFFB8A9A0),
        0.4,
        true,
      );
    }
    return const NoorSky._(
      <Color>[Color(0xFFE8EEE9), Color(0xFFDDE8E5), Color(0xFFD3E2DF)],
      Color(0xFF9DB8AE),
      0.6,
      true,
    );
  }
}

/// Layered dome-and-moon hero scene painted entirely with vectors.
class DomeHeroScene extends StatelessWidget {
  const DomeHeroScene({super.key, this.height = 190, this.showPattern = true});

  final double height;
  final bool showPattern;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    final sky = NoorSky.forContext(context);
    final reduce = noorReduceMotion(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(NoorRadii.large),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: sky.colors,
          ),
        ),
        child: Stack(
          children: <Widget>[
            if (showPattern)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: IslamicPatternPainter(
                      color: noor.isDark ? noor.gold : NoorColors.emeraldDeep,
                      opacity: noor.patternOpacity,
                      cell: 54,
                    ),
                  ),
                ),
              ),
            Positioned.fill(
              child: CustomPaint(
                painter: _DomeScenePainter(
                  horizon: sky.horizon,
                  gold: noor.gold,
                  ink: noor.isDark ? NoorColors.mintSoft : NoorColors.emeraldDeep,
                  stars: sky.stars,
                  moon: sky.moon,
                  phase: reduce ? 0 : 0.6,
                ),
              ),
            ),
            if (!reduce)
              Positioned(
                top: 18,
                right: 22,
                child: NoorTwinkle(
                  minOpacity: 0.35,
                  maxOpacity: 0.8,
                  child: Icon(Icons.star_rounded, size: 10, color: noor.gold),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DomeScenePainter extends CustomPainter {
  const _DomeScenePainter({
    required this.horizon,
    required this.gold,
    required this.ink,
    required this.stars,
    required this.moon,
    required this.phase,
  });

  final Color horizon;
  final Color gold;
  final Color ink;
  final double stars;
  final bool moon;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // stars
    if (stars > 0) {
      final starPaint = Paint()..color = gold.withValues(alpha: 0.55 * stars);
      const points = <Offset>[
        Offset(0.14, 0.18),
        Offset(0.24, 0.32),
        Offset(0.36, 0.14),
        Offset(0.48, 0.26),
        Offset(0.62, 0.12),
        Offset(0.74, 0.3),
        Offset(0.86, 0.17),
        Offset(0.92, 0.34),
        Offset(0.2, 0.44),
        Offset(0.68, 0.4),
      ];
      for (var i = 0; i < points.length; i++) {
        final p = Offset(points[i].dx * w, points[i].dy * h);
        final r = i.isEven ? 1.6 : 1.1;
        canvas.drawCircle(p, r, starPaint);
      }
    }

    // moon
    if (moon) {
      final center = Offset(w * 0.8, h * 0.24);
      final r = h * 0.09;
      final outer = Path()..addOval(Rect.fromCircle(center: center, radius: r));
      final cut = Path()
        ..addOval(Rect.fromCircle(center: center + Offset(r * 0.45, -r * 0.25), radius: r * 0.9));
      canvas.drawPath(
        Path.combine(PathOperation.difference, outer, cut),
        Paint()..color = gold.withValues(alpha: 0.85),
      );
    }

    // distant skyline
    final skyline = Paint()..color = horizon.withValues(alpha: 0.75);
    final baseY = h * 0.82;
    final skylinePath = Path()..moveTo(0, baseY);
    for (var x = 0.0; x < w; x += w / 7) {
      skylinePath
        ..lineTo(x + w / 14, baseY - 10)
        ..lineTo(x + w / 7, baseY);
    }
    skylinePath
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(skylinePath, skyline);

    // main dome
    final centerX = w * 0.5;
    final domeTop = h * 0.3;
    final domeBase = h * 0.82;
    final domeRadius = w * 0.17;
    final dome = Path()
      ..moveTo(centerX - domeRadius, domeBase)
      ..lineTo(centerX - domeRadius, domeTop + domeRadius * 0.55)
      ..arcToPoint(
        Offset(centerX + domeRadius, domeTop + domeRadius * 0.55),
        radius: Radius.circular(domeRadius),
        clockwise: true,
      )
      ..lineTo(centerX + domeRadius, domeBase)
      ..close();
    canvas.drawPath(dome, Paint()..color = ink.withValues(alpha: 0.85));

    // dome arch window
    final arch = Path()
      ..moveTo(centerX - domeRadius * 0.28, domeBase)
      ..lineTo(centerX - domeRadius * 0.28, domeBase - domeRadius * 0.55)
      ..arcToPoint(
        Offset(centerX + domeRadius * 0.28, domeBase - domeRadius * 0.55),
        radius: Radius.circular(domeRadius * 0.28),
      )
      ..lineTo(centerX + domeRadius * 0.28, domeBase)
      ..close();
    canvas.drawPath(arch, Paint()..color = gold.withValues(alpha: 0.35));

    // finial
    canvas.drawLine(
      Offset(centerX, domeTop - 2),
      Offset(centerX, domeTop + domeRadius * 0.4),
      Paint()
        ..color = gold.withValues(alpha: 0.8)
        ..strokeWidth = 2,
    );
    canvas.drawCircle(Offset(centerX, domeTop - 4), 3, Paint()..color = gold.withValues(alpha: 0.8));

    // side domes
    for (final side in <double>[-1, 1]) {
      final cx = centerX + side * w * 0.28;
      final r = w * 0.085;
      final top = h * 0.6;
      final path = Path()
        ..moveTo(cx - r, baseY)
        ..lineTo(cx - r, top + r * 0.5)
        ..arcToPoint(Offset(cx + r, top + r * 0.5), radius: Radius.circular(r))
        ..lineTo(cx + r, baseY)
        ..close();
      canvas.drawPath(path, Paint()..color = ink.withValues(alpha: 0.55));
      canvas.drawCircle(Offset(cx, top - 2), 2, Paint()..color = gold.withValues(alpha: 0.6));
    }

    // minarets
    for (final side in <double>[-1, 1]) {
      final x = centerX + side * w * 0.4;
      final top = h * 0.34;
      final paint = Paint()..color = ink.withValues(alpha: 0.5);
      canvas.drawRect(Rect.fromLTRB(x - 3, top + 12, x + 3, baseY), paint);
      canvas.drawPath(
        Path()
          ..moveTo(x - 6, top + 12)
          ..lineTo(x, top)
          ..lineTo(x + 6, top + 12)
          ..close(),
        paint,
      );
      canvas.drawCircle(Offset(x, top - 2), 1.8, Paint()..color = gold.withValues(alpha: 0.7));
    }

    // foreground ground
    canvas.drawRect(
      Rect.fromLTRB(0, baseY, w, h),
      Paint()..color = ink.withValues(alpha: 0.16),
    );
  }

  @override
  bool shouldRepaint(_DomeScenePainter old) =>
      old.horizon != horizon ||
      old.gold != gold ||
      old.ink != ink ||
      old.stars != stars ||
      old.moon != moon ||
      old.phase != phase;
}

/// Animated progress ring used for plan progress and metrics.
class NoorProgressRing extends StatelessWidget {
  const NoorProgressRing({
    super.key,
    required this.value,
    this.size = 54,
    this.strokeWidth = 5,
    this.color,
    this.trackColor,
    this.child,
    this.semanticLabel,
  });

  final double value;
  final double size;
  final double strokeWidth;
  final Color? color;
  final Color? trackColor;
  final Widget? child;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    final theme = Theme.of(context);
    final clamped = value.clamp(0.0, 1.0);
    final reduce = noorReduceMotion(context);
    final ring = TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: clamped),
      duration: reduce ? Duration.zero : const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, animated, _) => SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            CustomPaint(
              size: Size.square(size),
              painter: _RingPainter(
                value: animated,
                strokeWidth: strokeWidth,
                color: color ?? noor.accent,
                track: trackColor ?? theme.colorScheme.outline.withValues(alpha: 0.3),
                gold: noor.gold,
              ),
            ),
            ?child,
          ],
        ),
      ),
    );
    return semanticLabel == null ? ring : Semantics(label: semanticLabel, child: ring);
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.value,
    required this.strokeWidth,
    required this.color,
    required this.track,
    required this.gold,
  });

  final double value;
  final double strokeWidth;
  final Color color;
  final Color track;
  final Color gold;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - strokeWidth / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );
    if (value <= 0) return;
    final sweep = math.pi * 2 * value.clamp(0.0, 1.0);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..shader = SweepGradient(
          startAngle: -math.pi / 2,
          endAngle: math.pi * 1.5,
          colors: <Color>[color, gold, color],
          transform: const GradientRotation(-math.pi / 2),
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color || old.track != track || old.gold != gold;
}

/// A lantern whose glow grows with the streak length.
class StreakLantern extends StatelessWidget {
  const StreakLantern({super.key, required this.streak, this.size = 92});

  final int streak;
  final double size;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    final intensity = (streak / 21).clamp(0.0, 1.0);
    return Semantics(
      label: '$streak day streak',
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            Container(
              width: size * 0.74,
              height: size * 0.74,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: <Color>[
                    noor.gold.withValues(alpha: 0.16 + intensity * 0.28),
                    noor.gold.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
            NoorBreathing(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  NoorIcon(NoorGlyph.lantern, size: size * 0.52, color: noor.goldInk),
                  Text(
                    '$streak',
                    style: TextStyle(
                      fontFamily: NoorFonts.heading,
                      fontSize: size * 0.22,
                      fontWeight: FontWeight.w700,
                      height: 1,
                      color: Theme.of(context).colorScheme.onSurface,
                      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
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

/// The Noor logo mark: crescent, star and open book.
class NoorLogoMark extends StatelessWidget {
  const NoorLogoMark({super.key, this.size = 64, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    final c = color ?? (noor.isDark ? NoorColors.mintSoft : NoorColors.emeraldDeep);
    // Decorative mark: the app name is always announced by adjacent text.
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            NoorIcon(NoorGlyph.book, size: size * 0.8, color: c.withValues(alpha: 0.9), strokeWidth: 1.4),
            Positioned(
              top: size * 0.02,
              right: size * 0.06,
              child: NoorIcon(NoorGlyph.crescent, size: size * 0.44, color: noor.gold, strokeWidth: 1.4),
            ),
            Positioned(
              bottom: size * 0.06,
              left: size * 0.08,
              child: NoorIcon(NoorGlyph.star8, size: size * 0.22, color: noor.gold, strokeWidth: 1.3),
            ),
          ],
        ),
      ),
    );
  }
}

/// Gentle empty-state illustration: a lantern and a small geometric halo.
class NoorEmptyState extends StatelessWidget {
  const NoorEmptyState({
    super.key,
    required this.title,
    required this.message,
    this.glyph = NoorGlyph.lantern,
    this.action,
  });

  final String title;
  final String message;
  final NoorGlyph glyph;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    final theme = Theme.of(context);
    final content = Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.colorScheme.primaryContainer.withValues(alpha: noor.isDark ? 0.4 : 0.7),
            ),
            child: Center(
              child: NoorIcon(glyph, size: 44, color: noor.isDark ? noor.accent : NoorColors.emeraldDeep),
            ),
          ),
          const SizedBox(height: 18),
          Text(title, style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Text(message, style: theme.textTheme.bodyMedium, textAlign: TextAlign.center),
          ),
          if (action != null) ...<Widget>[const SizedBox(height: 16), action!],
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.hasBoundedHeight) return content;
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(child: content),
          ),
        );
      },
    );
  }
}

/// A quiet badge used for "Demo · offline" and other meta labels.
class NoorBadge extends StatelessWidget {
  const NoorBadge({super.key, required this.label, this.glyph = NoorGlyph.noor, this.tint});

  final String label;
  final NoorGlyph glyph;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    final color = tint ?? (noor.isDark ? noor.goldInk : NoorColors.goldInkStrong);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(NoorRadii.pill),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          NoorIcon(glyph, size: 13, color: color, strokeWidth: 1.8),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              softWrap: true,
              style: TextStyle(
                fontFamily: NoorFonts.body,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A [Hero] that degrades to a plain widget when the platform asks for
/// reduced motion.
class NoorHero extends StatelessWidget {
  const NoorHero({super.key, required this.tag, required this.child});

  final Object tag;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (noorReduceMotion(context)) return child;
    return Hero(tag: tag, child: Material(color: Colors.transparent, child: child));
  }
}

/// Centered, width-limited column for reading and forms.
class NoorPage extends StatelessWidget {
  const NoorPage({
    super.key,
    required this.child,
    this.maxWidth = 720,
    this.padding = const EdgeInsets.fromLTRB(20, 12, 20, 32),
    this.scrollable = false,
    this.controller,
    this.physics,
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry padding;
  final bool scrollable;
  final ScrollController? controller;
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) {
    final content = Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(padding: padding, child: child),
      ),
    );
    if (!scrollable) return content;
    return ListView(
      controller: controller,
      physics: physics,
      padding: EdgeInsets.zero,
      children: <Widget>[content],
    );
  }
}
