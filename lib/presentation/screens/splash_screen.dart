import 'package:flutter/material.dart';

import '../../core/l10n/noor_l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/noor_motion.dart';
import '../widgets/noor_ornaments.dart';

/// Branded launch screen shown while the app restores its session and reads
/// first-run preferences.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    final theme = Theme.of(context);
    final reduce = noorReduceMotion(context);
    final titleColor = noor.isDark ? NoorColors.mintSoft : NoorColors.emeraldDeep;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        NoorLogoMark(size: 104),
        const SizedBox(height: 20),
        Text(
          'Noor AI',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontFamily: NoorFonts.heading,
            fontWeight: FontWeight.w700,
            color: titleColor,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'نور',
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontFamily: NoorFonts.arabicHeading,
            fontSize: 26,
            height: 1.4,
            color: noor.goldInk,
          ),
        ),
        const SizedBox(height: 18),
        GoldRule(width: 190),
        const SizedBox(height: 18),
        Text(
          context.strings.t('app.tagline'),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            letterSpacing: 0.8,
          ),
        ),
      ],
    );

    return Scaffold(
      body: Semantics(
        label: 'Noor AI is starting',
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: noor.pageGradient,
            ),
          ),
          child: PatternBackdrop(
            arabesque: true,
            child: Center(
              child: reduce
                  ? content
                  : TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 900),
                      curve: Curves.easeOutCubic,
                      builder: (context, value, child) => Opacity(
                        opacity: value,
                        child: Transform.scale(
                          scale: 0.92 + value * 0.08,
                          child: child,
                        ),
                      ),
                      child: content,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
