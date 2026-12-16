import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/profile_strings.dart';
import '../../widgets/noor_ornaments.dart';
import 'privacy_screen.dart';

/// Short feedback form that hands the message to the user's email app.
class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key});

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  static const String _email = 'afzalshabir32@gmail.com';
  static const List<String> _topics = <String>[
    'general',
    'bug',
    'idea',
    'content',
    'account',
    'other',
  ];

  final TextEditingController _message = TextEditingController();
  String _topic = 'general';

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  String _topicLabel(NoorStrings strings, String topic) => switch (topic) {
        'bug' => strings.profile('feedback.topicBug'),
        'idea' => strings.profile('feedback.topicIdea'),
        'content' => strings.profile('feedback.topicContent'),
        'account' => strings.profile('feedback.topicAccount'),
        'other' => strings.profile('feedback.topicOther'),
        _ => strings.profile('feedback.topicGeneral'),
      };

  Future<void> _send() async {
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    if (_message.text.trim().isEmpty) {
      messenger.showSnackBar(
        SnackBar(content: Text(strings.profile('feedback.emptyMessage'))),
      );
      return;
    }
    final subject =
        '${strings.profile('feedback.subjectPrefix')}: ${_topicLabel(strings, _topic)}';
    final body = '${_message.text.trim()}\n\n---\nNoor AI 1.0.0+1';
    final uri = Uri.parse(
      'mailto:$_email'
      '?subject=${Uri.encodeComponent(subject)}'
      '&body=${Uri.encodeComponent(body)}',
    );
    var launched = false;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Object {
      launched = false;
    }
    if (!launched) {
      messenger.showSnackBar(
        SnackBar(content: Text(strings.profile('feedback.noMailApp'))),
      );
    }
  }

  Future<void> _copyEmail() async {
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(const ClipboardData(text: _email));
    messenger.showSnackBar(
      SnackBar(content: Text(strings.profile('feedback.emailCopied'))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings.profile('feedback.title'))),
      body: NoorPage(
        scrollable: true,
        maxWidth: 640,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    strings.profile('feedback.subtitle'),
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: _topic,
                    decoration: InputDecoration(
                      labelText: strings.profile('feedback.topic'),
                      prefixIcon: const Icon(Icons.topic_outlined),
                    ),
                    items: <DropdownMenuItem<String>>[
                      for (final topic in _topics)
                        DropdownMenuItem<String>(
                          value: topic,
                          child: Text(_topicLabel(strings, topic)),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _topic = value);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _message,
                    minLines: 5,
                    maxLines: 10,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: strings.profile('feedback.message'),
                      hintText: strings.profile('feedback.messageHint'),
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _send,
                    icon: const Icon(Icons.send_rounded, size: 18),
                    label: Text(strings.profile('feedback.send')),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _copyEmail,
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: Text(strings.profile('feedback.copyEmail')),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    strings.profile('feedback.replyNote'),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Center(
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const PrivacyScreen()),
                ),
                icon: const Icon(Icons.privacy_tip_outlined, size: 18),
                label: Text(strings.profile('feedback.privacy')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
