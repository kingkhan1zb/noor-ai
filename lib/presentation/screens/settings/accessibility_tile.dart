import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/l10n/phase5_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../state/accessibility_controller.dart';
import '../../widgets/noor_ornaments.dart';

/// Large text and high contrast, applied app-wide by `NoorApp`.
class AccessibilityTile extends StatelessWidget {
  const AccessibilityTile({super.key});

  static const List<(String, double)> _scales = <(String, double)>[
    ('accessibility.normal', 1.0),
    ('accessibility.large', 1.3),
    ('accessibility.extraLarge', 1.6),
  ];

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AccessibilityController>();
    final theme = Theme.of(context);
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.accessibility_new_rounded, size: 20, color: NoorTheme.of(context).goldInk),
              const SizedBox(width: 8),
              Text(context.p5('accessibility.title'), style: theme.textTheme.titleSmall),
            ],
          ),
          const SizedBox(height: 10),
          Text(context.p5('accessibility.largeText'), style: theme.textTheme.bodySmall),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              for (final option in _scales)
                ChoiceChip(
                  label: Text(context.p5(option.$1)),
                  selected: (controller.textScale - option.$2).abs() < 0.01,
                  onSelected: (_) => controller.setTextScale(option.$2),
                ),
            ],
          ),
          const Divider(height: 26),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text(context.p5('accessibility.highContrast')),
            subtitle: Text(context.p5('accessibility.highContrastBody')),
            value: controller.highContrast,
            onChanged: controller.setHighContrast,
          ),
        ],
      ),
    );
  }
}
