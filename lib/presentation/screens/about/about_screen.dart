import 'package:flutter/material.dart';

import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/profile_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../widgets/noor_ornaments.dart';
import 'feedback_screen.dart';
import 'privacy_screen.dart';

/// Identity, version, data-source credits and policy links.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const String version = '1.0.0+1';

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings.profile('about.title'))),
      body: NoorPage(
        scrollable: true,
        maxWidth: 640,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SoftCard(
              child: Column(
                children: <Widget>[
                  const NoorLogoMark(size: 72),
                  const SizedBox(height: 12),
                  Text(
                    'Noor AI',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontFamily: NoorFonts.heading,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(strings.profile('about.tagline'), style: theme.textTheme.bodySmall),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: <Widget>[
                      NoorBadge(
                        label: strings
                            .profile('about.version')
                            .replaceAll('{version}', version),
                        glyph: NoorGlyph.star8,
                      ),
                      NoorBadge(
                        label: strings.profile('about.builtWith'),
                        glyph: NoorGlyph.book,
                        tint: noor.goldInk,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    strings.profile('about.description'),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            SectionHeader(
              title: strings.profile('about.dataSources'),
              subtitle: strings.profile('about.dataSourcesSubtitle'),
            ),
            const SizedBox(height: 10),
            SoftCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: <Widget>[
                  _CreditTile(
                    icon: Icons.menu_book_rounded,
                    title: strings.profile('about.sourceQuran'),
                    body: strings.profile('about.sourceQuranBody'),
                  ),
                  const Divider(height: 1),
                  _CreditTile(
                    icon: Icons.translate_rounded,
                    title: strings.profile('about.sourceTranslation'),
                    body: strings.profile('about.sourceTranslationBody'),
                  ),
                  const Divider(height: 1),
                  _CreditTile(
                    icon: Icons.headphones_rounded,
                    title: strings.profile('about.sourceAudio'),
                    body: strings.profile('about.sourceAudioBody'),
                  ),
                  const Divider(height: 1),
                  _CreditTile(
                    icon: Icons.article_outlined,
                    title: strings.profile('about.sourceTafsir'),
                    body: strings.profile('about.sourceTafsirBody'),
                  ),
                  const Divider(height: 1),
                  _CreditTile(
                    icon: Icons.mark_email_read_outlined,
                    title: strings.profile('about.sourceEmail'),
                    body: strings.profile('about.sourceEmailBody'),
                  ),
                  const Divider(height: 1),
                  _CreditTile(
                    icon: Icons.cloud_outlined,
                    title: strings.profile('about.sourceBackend'),
                    body: strings.profile('about.sourceBackendBody'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            SectionHeader(title: strings.profile('about.license')),
            const SizedBox(height: 10),
            SoftCard(
              child: Text(
                strings.profile('about.licenseBody'),
                style: theme.textTheme.bodyMedium,
              ),
            ),
            const SizedBox(height: 22),
            SoftCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: <Widget>[
                  ListTile(
                    leading: const Icon(Icons.privacy_tip_outlined),
                    title: Text(strings.profile('about.privacy')),
                    subtitle: Text(strings.profile('about.privacySubtitle')),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const PrivacyScreen()),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.mark_email_read_outlined),
                    title: Text(strings.profile('about.feedback')),
                    subtitle: Text(strings.profile('about.feedbackSubtitle')),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const FeedbackScreen()),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Center(
              child: Text('© 2026 Noor AI', style: theme.textTheme.labelSmall),
            ),
          ],
        ),
      ),
    );
  }
}

class _CreditTile extends StatelessWidget {
  const _CreditTile({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 20, color: noor.goldInk),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(body, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
