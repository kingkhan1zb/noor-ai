import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/quran_models.dart';
import '../../domain/services/tajweed_annotation_parser.dart';

Color _colorFromHex(String hex, {Color fallback = Colors.transparent}) {
  final cleaned = hex.replaceFirst('#', '');
  if (cleaned.length != 6) return fallback;
  return Color(int.parse('FF$cleaned', radix: 16));
}

/// Raises a rule colour's contrast against the current surface while keeping
/// its hue. The exact data colour is still used for legend swatches.
Color _readableOn(Color color, Color background) {
  double ratio(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    final hi = la > lb ? la : lb;
    final lo = la > lb ? lb : la;
    return (hi + 0.05) / (lo + 0.05);
  }

  if (ratio(color, background) >= 4.5) return color;
  final dark = background.computeLuminance() < 0.5;
  final target = dark ? Colors.white : Colors.black;
  for (var t = 0.15; t <= 0.85; t += 0.1) {
    final candidate = Color.lerp(color, target, t)!;
    if (ratio(candidate, background) >= 4.5) return candidate;
  }
  return target;
}

/// Renders verified `quran-tajweed` annotation markup as coloured Arabic spans.
///
/// Only font, size, colour, line height and a translucent background tint are
/// applied. The Qur'anic letters and diacritics are never altered.
class TajweedText extends StatelessWidget {
  const TajweedText({
    super.key,
    required this.annotatedText,
    required this.rules,
    this.fontSize = 30,
  });

  final String annotatedText;
  final List<TajweedRule> rules;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final surface = theme.colorScheme.surface;
    final segments = const TajweedAnnotationParser().parse(annotatedText, rules);
    final spans = segments.map((segment) {
      final raw = _colorFromHex(segment.color, fallback: Colors.transparent);
      final hasRule = segment.ruleId.isNotEmpty && raw != Colors.transparent;
      final color = hasRule ? _readableOn(raw, surface) : null;
      return TextSpan(
        text: segment.text,
        style: TextStyle(
          color: color,
          backgroundColor: !hasRule ? null : raw.withValues(alpha: dark ? 0.22 : 0.12),
          fontWeight: !hasRule ? FontWeight.normal : FontWeight.w700,
        ),
      );
    }).toList(growable: false);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: RichText(
        textAlign: TextAlign.right,
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 2),
        text: TextSpan(
          style: TextStyle(
            fontFamily: NoorFonts.quran,
            fontFamilyFallback: const <String>[NoorFonts.quranFallback],
            fontSize: fontSize,
            height: 2.1,
            color: theme.colorScheme.onSurface,
          ),
          children: spans,
        ),
      ),
    );
  }
}
