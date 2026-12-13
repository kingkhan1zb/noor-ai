import 'package:flutter/material.dart';

import '../../core/ai_safety.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/noor_icons.dart';

/// The always-visible study-guidance notice. The wording comes from
/// [aiDisclaimer] and is never changed here.
class DisclaimerBanner extends StatelessWidget {
  const DisclaimerBanner({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final tint = noor.isDark ? noor.gold : NoorColors.goldInk;
    return Semantics(
      label: aiDisclaimer,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: tint.withValues(alpha: noor.isDark ? 0.10 : 0.07),
          borderRadius: BorderRadius.circular(NoorRadii.medium),
          border: Border.all(color: tint.withValues(alpha: 0.26)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: NoorIcon(NoorGlyph.noor, size: 18, color: tint, strokeWidth: 1.5),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                compact
                    ? 'Study guidance only — not a fatwa or tafsir. Ask a qualified scholar about religious rulings.'
                    : aiDisclaimer,
                style: theme.textTheme.bodySmall?.copyWith(
                  height: 1.5,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
