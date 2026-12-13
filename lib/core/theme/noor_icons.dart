import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The Noor icon vocabulary: a small, coherent set of Islamic motifs drawn as
/// vectors (no external SVG dependency, fully offline).
enum NoorGlyph {
  crescent,
  star8,
  lantern,
  rehal,
  dome,
  beads,
  medallion,
  bookmark,
  noor,
  headphones,
  microphone,
  waveform,
  tajweed,
  hifz,
  book,
}

/// Renders a [NoorGlyph] as crisp line art.
///
/// Decorative by default: exclude it from the semantics tree and give the
/// surrounding control a label.
class NoorIcon extends StatelessWidget {
  const NoorIcon(
    this.glyph, {
    super.key,
    this.size = 24,
    this.color,
    this.filled = false,
    this.strokeWidth = 1.6,
  });

  final NoorGlyph glyph;
  final double size;
  final Color? color;
  final bool filled;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final resolved = color ?? IconTheme.of(context).color ?? Theme.of(context).colorScheme.onSurface;
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: NoorGlyphPainter(
            glyph: glyph,
            color: resolved,
            filled: filled,
            strokeWidth: strokeWidth,
          ),
        ),
      ),
    );
  }
}

class NoorGlyphPainter extends CustomPainter {
  const NoorGlyphPainter({
    required this.glyph,
    required this.color,
    this.filled = false,
    this.strokeWidth = 1.6,
  });

  final NoorGlyph glyph;
  final Color color;
  final bool filled;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width, size.height) / 24;
    canvas.save();
    canvas.translate(
      (size.width - 24 * scale) / 2,
      (size.height - 24 * scale) / 2,
    );
    canvas.scale(scale);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    _draw(canvas, stroke, fill);
    canvas.restore();
  }

  void _draw(Canvas canvas, Paint stroke, Paint fill) {
    switch (glyph) {
      case NoorGlyph.crescent:
        final outer = Path()..addOval(Rect.fromCircle(center: const Offset(12, 12.5), radius: 8));
        final cut = Path()..addOval(Rect.fromCircle(center: const Offset(16.4, 9.6), radius: 7.2));
        final crescent = Path.combine(PathOperation.difference, outer, cut);
        canvas.drawPath(crescent, filled ? fill : stroke);
        _star8(canvas, const Offset(17.6, 5.6), 2.6, filled ? fill : stroke);
      case NoorGlyph.star8:
        _star8(canvas, const Offset(12, 12), 9, stroke);
      case NoorGlyph.lantern:
        canvas.drawArc(const Rect.fromLTWH(10.6, 3, 2.8, 3), math.pi, math.pi, false, stroke);
        canvas.drawLine(const Offset(12, 2), const Offset(12, 3.4), stroke);
        canvas.drawPath(
          Path()
            ..moveTo(8.4, 7.6)
            ..quadraticBezierTo(12, 4.6, 15.6, 7.6),
          stroke,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(8, 7.6, 8, 10.2), const Radius.circular(2.2)),
          stroke,
        );
        canvas.drawLine(const Offset(10, 7.6), const Offset(10, 17.8), stroke);
        canvas.drawLine(const Offset(14, 7.6), const Offset(14, 17.8), stroke);
        canvas.drawLine(const Offset(9, 17.8), const Offset(15, 17.8), stroke);
        canvas.drawLine(const Offset(12, 21.4), const Offset(12, 17.8), stroke);
        canvas.drawLine(const Offset(8.6, 21.4), const Offset(15.4, 21.4), stroke);
        // flame
        canvas.drawPath(
          Path()
            ..moveTo(12, 10.2)
            ..quadraticBezierTo(13.6, 12.2, 12, 14.2)
            ..quadraticBezierTo(10.4, 12.2, 12, 10.2),
          filled ? fill : stroke,
        );
      case NoorGlyph.rehal:
        // crossed stand
        canvas.drawLine(const Offset(5.5, 20.5), const Offset(15.5, 14.5), stroke);
        canvas.drawLine(const Offset(18.5, 20.5), const Offset(8.5, 14.5), stroke);
        canvas.drawLine(const Offset(9.4, 21.6), const Offset(14.6, 21.6), stroke);
        // open book
        final book = Path()
          ..moveTo(3.6, 8.4)
          ..quadraticBezierTo(8, 6.8, 12, 9.2)
          ..quadraticBezierTo(16, 6.8, 20.4, 8.4)
          ..lineTo(20.4, 14.2)
          ..quadraticBezierTo(16, 12.6, 12, 14.8)
          ..quadraticBezierTo(8, 12.6, 3.6, 14.2)
          ..close();
        canvas.drawPath(book, filled ? fill : stroke);
        if (!filled) {
          canvas.drawLine(const Offset(12, 9.2), const Offset(12, 14.8), stroke);
          canvas.drawLine(const Offset(6, 10.1), const Offset(9.6, 10.6), stroke);
          canvas.drawLine(const Offset(6, 11.7), const Offset(9.6, 12.2), stroke);
          canvas.drawLine(const Offset(14.4, 10.6), const Offset(18, 10.1), stroke);
          canvas.drawLine(const Offset(14.4, 12.2), const Offset(18, 11.7), stroke);
        }
      case NoorGlyph.dome:
        canvas.drawPath(
          Path()
            ..moveTo(5.5, 20)
            ..lineTo(5.5, 13)
            ..arcToPoint(const Offset(18.5, 13), radius: const Radius.circular(6.6))
            ..lineTo(18.5, 20),
          stroke,
        );
        canvas.drawLine(const Offset(3.5, 20), const Offset(20.5, 20), stroke);
        canvas.drawArc(const Rect.fromLTWH(4.6, 15.4, 3.6, 5.4), math.pi, math.pi, false, stroke);
        canvas.drawArc(const Rect.fromLTWH(15.8, 15.4, 3.6, 5.4), math.pi, math.pi, false, stroke);
        canvas.drawLine(const Offset(12, 6.4), const Offset(12, 3.6), stroke);
        canvas.drawCircle(const Offset(12, 3), 1.1, filled ? fill : stroke);
        if (!filled) {
          canvas.drawPath(
            Path()
              ..moveTo(12, 15)
              ..lineTo(12, 20)
              ..moveTo(9.4, 20)
              ..arcToPoint(const Offset(14.6, 20), radius: const Radius.circular(2.6)),
            stroke,
          );
        }
      case NoorGlyph.beads:
        const center = Offset(12, 10.4);
        const radius = 6.6;
        for (var i = 0; i < 13; i++) {
          final angle = -math.pi * 0.15 + (i / 13) * math.pi * 2;
          final point = center + Offset(math.cos(angle), math.sin(angle)) * radius;
          canvas.drawCircle(point, 1.15, filled ? fill : stroke);
        }
        canvas.drawLine(const Offset(12, 17), const Offset(12, 19.4), stroke);
        canvas.drawCircle(const Offset(12, 20.6), 1.5, stroke);
      case NoorGlyph.medallion:
        _star8(canvas, const Offset(12, 12), 9.2, stroke);
        canvas.drawCircle(const Offset(12, 12), 5.4, stroke);
        canvas.drawCircle(const Offset(12, 12), 1.1, fill);
        for (var i = 0; i < 8; i++) {
          final angle = i * math.pi / 4;
          canvas.drawCircle(
            const Offset(12, 12) + Offset(math.cos(angle), math.sin(angle)) * 7.2,
            0.8,
            fill,
          );
        }
      case NoorGlyph.bookmark:
        canvas.drawPath(
          Path()
            ..moveTo(7, 3.5)
            ..lineTo(17, 3.5)
            ..lineTo(17, 21)
            ..lineTo(12, 17)
            ..lineTo(7, 21)
            ..close(),
          filled ? fill : stroke,
        );
        if (!filled) {
          canvas.drawLine(const Offset(10, 7), const Offset(14, 7), stroke);
          canvas.drawLine(const Offset(10, 10), const Offset(14, 10), stroke);
        }
      case NoorGlyph.noor:
        final sparkle = Path()
          ..moveTo(12, 2.5)
          ..quadraticBezierTo(13.4, 10.6, 21.5, 12)
          ..quadraticBezierTo(13.4, 13.4, 12, 21.5)
          ..quadraticBezierTo(10.6, 13.4, 2.5, 12)
          ..quadraticBezierTo(10.6, 10.6, 12, 2.5)
          ..close();
        canvas.drawPath(sparkle, filled ? fill : stroke);
        canvas.drawCircle(const Offset(19.2, 4.8), 1.1, fill);
        canvas.drawCircle(const Offset(5.2, 19.4), 0.9, fill);
      case NoorGlyph.headphones:
        canvas.drawPath(
          Path()
            ..moveTo(4, 14)
            ..arcToPoint(const Offset(20, 14), radius: const Radius.circular(8)),
          stroke,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(3, 13, 4.6, 7.2), const Radius.circular(2.2)),
          filled ? fill : stroke,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(16.4, 13, 4.6, 7.2), const Radius.circular(2.2)),
          filled ? fill : stroke,
        );
      case NoorGlyph.microphone:
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(8.6, 2.6, 6.8, 11.6), const Radius.circular(3.4)),
          filled ? fill : stroke,
        );
        canvas.drawPath(
          Path()
            ..moveTo(5.8, 11.4)
            ..arcToPoint(const Offset(18.2, 11.4), radius: const Radius.circular(6.2)),
          stroke,
        );
        canvas.drawLine(const Offset(12, 17.6), const Offset(12, 21), stroke);
        canvas.drawLine(const Offset(8.4, 21), const Offset(15.6, 21), stroke);
      case NoorGlyph.waveform:
        const heights = <double>[5, 10, 16, 8, 13, 6, 11];
        for (var i = 0; i < heights.length; i++) {
          final x = 3.0 + i * 3;
          final h = heights[i];
          canvas.drawLine(Offset(x, 12 - h / 2), Offset(x, 12 + h / 2), stroke);
        }
      case NoorGlyph.tajweed:
        canvas.drawPath(
          Path()
            ..moveTo(3.6, 7.4)
            ..quadraticBezierTo(8, 5.8, 12, 8.2)
            ..quadraticBezierTo(16, 5.8, 20.4, 7.4)
            ..lineTo(20.4, 17.6)
            ..quadraticBezierTo(16, 16, 12, 18.2)
            ..quadraticBezierTo(8, 16, 3.6, 17.6)
            ..close(),
          stroke,
        );
        canvas.drawLine(const Offset(12, 8.2), const Offset(12, 18.2), stroke);
        canvas.drawCircle(const Offset(6.8, 11), 1.15, fill);
        canvas.drawCircle(const Offset(9.4, 12.4), 1.15, Paint()..color = color.withValues(alpha: 0.65));
        canvas.drawCircle(const Offset(7.6, 14.2), 1.15, Paint()..color = color.withValues(alpha: 0.4));
        canvas.drawCircle(const Offset(17.2, 11), 1.15, fill);
        canvas.drawCircle(const Offset(14.6, 12.4), 1.15, Paint()..color = color.withValues(alpha: 0.65));
        canvas.drawCircle(const Offset(16.4, 14.2), 1.15, Paint()..color = color.withValues(alpha: 0.4));
      case NoorGlyph.hifz:
        canvas.drawPath(
          Path()
            ..moveTo(3.8, 6.8)
            ..quadraticBezierTo(8, 5.4, 12, 7.6)
            ..quadraticBezierTo(16, 5.4, 20.2, 6.8)
            ..lineTo(20.2, 18)
            ..quadraticBezierTo(16, 16.6, 12, 18.8)
            ..quadraticBezierTo(8, 16.6, 3.8, 18)
            ..close(),
          stroke,
        );
        canvas.drawLine(const Offset(12, 7.6), const Offset(12, 18.8), stroke);
        _star8(canvas, const Offset(8, 11.6), 2.5, filled ? fill : stroke);
      case NoorGlyph.book:
        canvas.drawPath(
          Path()
            ..moveTo(3.8, 7)
            ..quadraticBezierTo(8, 5.6, 12, 7.8)
            ..quadraticBezierTo(16, 5.6, 20.2, 7)
            ..lineTo(20.2, 17.8)
            ..quadraticBezierTo(16, 16.4, 12, 18.6)
            ..quadraticBezierTo(8, 16.4, 3.8, 17.8)
            ..close(),
          filled ? fill : stroke,
        );
        if (!filled) canvas.drawLine(const Offset(12, 7.8), const Offset(12, 18.6), stroke);
    }
  }

  void _star8(Canvas canvas, Offset center, double radius, Paint paint) {
    final path = Path();
    for (var i = 0; i < 16; i++) {
      final r = i.isEven ? radius : radius * 0.68;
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
  bool shouldRepaint(NoorGlyphPainter oldDelegate) =>
      oldDelegate.glyph != glyph ||
      oldDelegate.color != color ||
      oldDelegate.filled != filled ||
      oldDelegate.strokeWidth != strokeWidth;
}
