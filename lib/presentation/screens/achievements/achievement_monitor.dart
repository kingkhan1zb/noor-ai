import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/l10n/home_strings.dart';
import '../../../core/l10n/noor_l10n.dart';
import '../../../core/theme/app_theme.dart';
import '../../../state/study_controller.dart';
import 'achievement_badge.dart';
import 'achievement_progress.dart';
import 'achievement_rules.dart';
import 'achievement_store.dart';

/// Watches [StudyController] and celebrates newly earned badges once each.
///
/// Wrap the home body with this widget. Earned ids are persisted locally via
/// [AchievementStore]; on the very first run after install/update the current
/// badges are seeded silently so old progress is never celebrated as new.
class AchievementMonitor extends StatefulWidget {
  const AchievementMonitor({super.key, required this.child});

  final Widget child;

  @override
  State<AchievementMonitor> createState() => _AchievementMonitorState();
}

class _AchievementMonitorState extends State<AchievementMonitor> {
  AchievementStore? _store;
  Set<String> _known = const <String>{};
  bool _seeded = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final store = await AchievementStore.load();
      if (!mounted) return;
      setState(() {
        _store = store;
        _known = store.earned;
        _seeded = store.initialized;
      });
    } on Object {
      // Preferences are unavailable in this host: skip celebrations silently.
    }
  }

  @override
  Widget build(BuildContext context) {
    final study = context.watch<StudyController>();
    final store = _store;
    if (store != null && !_busy) {
      final stats = achievementStatsFor(study);
      final earned = earnedAchievementIds(stats);
      if (!_seeded) {
        _busy = true;
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          _seeded = true;
          _known = earned;
          try {
            await store.save(earned);
          } on Object {
            // Keep the in-memory set; the next launch re-seeds.
          }
          if (mounted) setState(() => _busy = false);
        });
      } else {
        final fresh = newlyEarnedAchievements(_known, stats);
        if (fresh.isNotEmpty) {
          _busy = true;
          WidgetsBinding.instance.addPostFrameCallback((_) => _celebrate(fresh));
        }
      }
    }
    return widget.child;
  }

  Future<void> _celebrate(List<AchievementDefinition> fresh) async {
    for (final achievement in fresh) {
      _known = <String>{..._known, achievement.id};
      try {
        await _store?.save(_known);
      } on Object {
        // Celebration still proceeds; the badge is re-detected next launch.
      }
      if (!mounted) return;
      await _showBadgeDialog(achievement);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _showBadgeDialog(AchievementDefinition achievement) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final strings = dialogContext.strings;
        final theme = Theme.of(dialogContext);
        final noor = NoorTheme.of(dialogContext);
        final name = strings.t(achievementNameKey(achievement.id));
        return AlertDialog(
          icon: AchievementMedallion(
            glyph: achievementGlyph(achievement.id),
            earned: true,
            size: 72,
          ),
          title: Text(strings.t('home.newBadge'), textAlign: TextAlign.center),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                name,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(color: noor.goldInk),
              ),
              const SizedBox(height: 6),
              Text(
                strings.home('home.newBadgeBody', <String, Object>{'name': name}),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: <Widget>[
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(strings.t('home.badgeCelebrate')),
            ),
          ],
        );
      },
    );
  }
}
