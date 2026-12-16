import 'package:flutter/material.dart';

import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/profile_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../widgets/noor_ornaments.dart';

/// Honest, app-specific privacy policy.
///
/// The policy text is kept in English on purpose so the wording stays exact;
/// the surrounding UI (title, summary, note) follows the app language. The
/// English body is always laid out left-to-right, even in the Urdu UI.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static const String contactEmail = 'afzalshabir32@gmail.com';

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings.profile('privacy.title'))),
      body: NoorPage(
        scrollable: true,
        maxWidth: 720,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(Icons.privacy_tip_outlined, color: noor.goldInk),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            strings.profile('privacy.subtitle'),
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      strings.profile('privacy.updated'),
                      style: theme.textTheme.labelSmall,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      strings.profile('privacy.summary'),
                      style: theme.textTheme.bodyMedium,
                    ),
                    if (strings.isUrdu) ...<Widget>[
                      const SizedBox(height: 8),
                      Directionality(
                        textDirection: TextDirection.rtl,
                        child: Text(
                          strings.profile('privacy.urduNote'),
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              for (final section in _sections) ...<Widget>[
                _PolicySection(section: section),
                const SizedBox(height: 12),
              ],
              SoftCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(Icons.mail_outline_rounded, color: noor.goldInk),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Questions about this policy?',
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 4),
                          const SelectableText(
                            contactEmail,
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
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

class _PolicySectionData {
  const _PolicySectionData(this.title, this.body);

  final String title;
  final String body;
}

class _PolicySection extends StatelessWidget {
  const _PolicySection({required this.section});

  final _PolicySectionData section;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(section.title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(section.body, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}

const List<_PolicySectionData> _sections = <_PolicySectionData>[
  _PolicySectionData(
    'What Noor AI stores',
    'Account details: your email address if you create an account, or an anonymous guest identifier '
        'if you continue without signing in. Passwords are handled by Supabase Auth and are never '
        'stored by the app.\n\n'
        'Study data: reading progress, bookmarks, memorisation (Hifz) plans, revision history, Tajweed '
        'practice, achievements, settings and any family/teacher links you create.\n\n'
        'Media: your profile photo and recitation recordings, kept in a private storage bucket tied to '
        'your account.\n\n'
        'On your device: language, theme, reminders, kids mode and similar preferences are saved '
        'locally so the app works offline.',
  ),
  _PolicySectionData(
    'Where your data is stored',
    'Supabase hosts accounts, study data and media. The app is offline-first, so a copy also lives on '
        'your device and syncs when you are online.\n\n'
        'Brevo delivers optional emails such as address confirmation, password recovery and invites.\n\n'
        'Recitation audio comes from the Islamic Network CDN, and tafsir is fetched from Quran.com when '
        'you open it. Those services receive the request needed to serve the content, under their own '
        'privacy policies.\n\n'
        'If you allow location access, your position is used on the device for prayer times and the '
        'Qibla compass, and the location you choose is saved with your worship settings. It is not used '
        'for advertising or tracking.',
  ),
  _PolicySectionData(
    'The AI study companion',
    'The AI companion sends only progress metadata to the language model: counts such as memorised '
        'verses, due revisions, streak days, weak Tajweed rules, recent surah numbers, active plans, '
        'available minutes, and the short study request you type. It never sends Qur’an text, '
        'translations, tafsir or your saved notes. When no AI service is configured, plans are generated '
        'on your device.\n\n'
        'AI output is a study aid. It is not a religious ruling or tafsir; ask a qualified scholar for '
        'those.',
  ),
  _PolicySectionData(
    'What Noor AI does not do',
    'No advertising. No third-party analytics or tracking SDKs. No selling or renting of personal '
        'data. No cross-app or cross-site tracking.',
  ),
  _PolicySectionData(
    'Children and kids mode',
    'Noor AI is made for readers of all ages. Kids mode is a simpler, larger-text interface: it does '
        'not create a separate identity or collect extra data. Accounts should be created by an adult, '
        'and children should use the app with a parent or guardian.',
  ),
  _PolicySectionData(
    'Your choices and rights',
    'Export your data: Profile → Your data → Export my data gives you a JSON copy.\n\n'
        'Delete your account: Profile → Security → Delete account removes your account, study data, '
        'avatar and recitations.\n\n'
        'You can also change your photo, sign out, or use the app as a guest.\n\n'
        'For any other request (access, correction, objection or a question), email '
        'afzalshabir32@gmail.com.',
  ),
  _PolicySectionData(
    'Security',
    'Data is sent over HTTPS. Supabase access rules keep each account’s rows and files private to that '
        'account. Keep your password and two-factor authentication safe; no system is completely secure.',
  ),
  _PolicySectionData(
    'How long data is kept',
    'Study data stays until you delete it or your account. Deleting your account removes the account, '
        'study data, avatar and recitations from the service. Uninstalling the app removes the local '
        'copy on that device.',
  ),
  _PolicySectionData(
    'Changes to this policy',
    'This policy may change as the app changes. The latest version is always in the app, and the date '
        'at the top shows when it last changed.',
  ),
];
