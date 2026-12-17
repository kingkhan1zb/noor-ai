import 'package:flutter/material.dart';

import '../../../core/l10n/phase4_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../widgets/noor_ornaments.dart';
import 'baby_names_screen.dart';
import 'kids_games_screen.dart';
import 'quiz_screen.dart';

/// Entry point for the Phase 4 learning features.
class LearningHubScreen extends StatelessWidget {
  const LearningHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.p4('learning.hubTitle'))),
      body: NoorPage(
        scrollable: true,
        maxWidth: 640,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _HubCard(
              icon: Icons.quiz_outlined,
              titleKey: 'learning.quizCard',
              bodyKey: 'learning.quizCardBody',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const QuizScreen()),
              ),
            ),
            const SizedBox(height: 10),
            _HubCard(
              icon: Icons.child_care_rounded,
              titleKey: 'learning.kidsCard',
              bodyKey: 'learning.kidsCardBody',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const KidsGamesScreen()),
              ),
            ),
            const SizedBox(height: 10),
            _HubCard(
              icon: Icons.badge_outlined,
              titleKey: 'learning.namesCard',
              bodyKey: 'learning.namesCardBody',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const BabyNamesScreen()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HubCard extends StatelessWidget {
  const _HubCard({
    required this.icon,
    required this.titleKey,
    required this.bodyKey,
    required this.onTap,
  });

  final IconData icon;
  final String titleKey;
  final String bodyKey;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
      child: Row(
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: noor.gold.withValues(alpha: 0.14),
            ),
            child: Icon(icon, size: 22, color: noor.goldInk),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(context.p4(titleKey), style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(context.p4(bodyKey), style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, size: 20, color: theme.colorScheme.outline),
        ],
      ),
    );
  }
}
