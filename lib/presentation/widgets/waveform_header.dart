import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/noor_icons.dart';
import '../../core/theme/waveform_painter.dart';
import 'noor_ornaments.dart';

/// A calm page header: Lora title, muted subtitle and an ornamental pattern
/// wash. Purely presentational; callers keep their own actions.
class WaveformHeader extends StatelessWidget {
  const WaveformHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(NoorRadii.large),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: noor.heroGradient,
          ),
          border: Border.all(color: noor.gold.withValues(alpha: 0.22)),
          borderRadius: BorderRadius.circular(NoorRadii.large),
        ),
        child: PatternBackdrop(
          arabesque: true,
          child: Stack(
            children: <Widget>[
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 58,
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: WaveformPainter(
                      color: noor.accent,
                      secondaryColor: noor.gold,
                      opacity: 0.11,
                      layers: 3,
                      phase: 0.9,
                    ),
                  ),
                ),
              ),
              Positioned(
                right: -6,
                bottom: -6,
                child: NoorIcon(
                  NoorGlyph.crescent,
                  size: 86,
                  color: noor.gold.withValues(alpha: 0.10),
                  strokeWidth: 1.2,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 22, 20, 22),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            title,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontFamily: NoorFonts.heading,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            subtitle,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (trailing != null) ...<Widget>[
                      const SizedBox(width: 12),
                      trailing!,
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
