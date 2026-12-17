import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/phase3_strings.dart';
import '../../../core/prayer/asma_ul_husna.dart';
import '../../../core/theme/app_theme.dart';
import '../../../state/audio_controller.dart';
import '../../widgets/noor_ornaments.dart';

/// The 99 names of Allah with meanings and human-recorded audio.
///
/// The list is empty until reviewed content is supplied; the app never
/// generates the names or meanings.
class AsmaScreen extends StatefulWidget {
  const AsmaScreen({super.key});

  @override
  State<AsmaScreen> createState() => _AsmaScreenState();
}

class _AsmaScreenState extends State<AsmaScreen> {
  final AsmaLibrary _library = AsmaLibrary();
  late Future<AsmaContent> _future;

  @override
  void initState() {
    super.initState();
    _future = _library.load();
  }

  Future<void> _play(AsmaName name) async {
    final path = name.audioPath;
    if (path == null) return;
    String? url;
    try {
      url = Supabase.instance.client.storage.from(AsmaLibrary.audioBucket).getPublicUrl(path);
    } on Object {
      url = null;
    }
    if (url == null) return;
    AudioController? audio;
    try {
      audio = context.read<AudioController>();
    } on Object {
      audio = null;
    }
    await audio?.playUrl(url, label: '${name.transliteration} · ${name.arabic}');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.p3('asma.title'))),
      body: NoorPage(
        scrollable: true,
        maxWidth: 720,
        child: FutureBuilder<AsmaContent>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return SoftCard(
                child: TextButton.icon(
                  onPressed: () => setState(() => _future = _library.load()),
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(context.strings.t('worship.retry')),
                ),
              );
            }
            final content = snapshot.data;
            if (content == null) return const Center(child: CircularProgressIndicator());
            if (content.isEmpty) {
              return _PendingCard(
                title: context.p3('asma.pending'),
                body: context.p3('asma.pendingBody'),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _SourceCard(content: content),
                const SizedBox(height: 8),
                for (final name in content.names) ...<Widget>[
                  _AsmaCard(name: name, onPlay: () => _play(name)),
                  const SizedBox(height: 8),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SourceCard extends StatelessWidget {
  const _SourceCard({required this.content});

  final AsmaContent content;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.verified_outlined, size: 18, color: noor.goldInk),
              const SizedBox(width: 8),
              Expanded(
                child: Text(context.p3('qasas.sources'), style: theme.textTheme.labelMedium),
              ),
            ],
          ),
          if (content.source.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            SelectableText(content.source, style: theme.textTheme.labelSmall),
          ],
          if (content.license.isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            Text(content.license, style: theme.textTheme.labelSmall),
          ],
        ],
      ),
    );
  }
}

class _PendingCard extends StatelessWidget {
  const _PendingCard({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.edit_note_rounded, size: 20, color: noor.goldInk),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: theme.textTheme.titleSmall)),
            ],
          ),
          const SizedBox(height: 6),
          Text(body, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _AsmaCard extends StatelessWidget {
  const _AsmaCard({required this.name, required this.onPlay});

  final AsmaName name;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final urdu = context.strings.isUrdu;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      child: Row(
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: noor.gold.withValues(alpha: 0.14),
            ),
            child: Center(child: Text('${name.number}', style: theme.textTheme.labelMedium)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  name.arabic,
                  style: const TextStyle(fontFamily: NoorFonts.arabicHeading, fontSize: 22),
                ),
                if (name.transliteration.isNotEmpty)
                  Text(name.transliteration, style: theme.textTheme.labelMedium),
                if (name.meaning(urdu).isNotEmpty)
                  Text(name.meaning(urdu), style: theme.textTheme.bodySmall),
                if (name.quranRefs.isNotEmpty)
                  Text(
                    name.quranRefs.take(4).join(' · '),
                    style: theme.textTheme.labelSmall?.copyWith(color: noor.goldInk),
                  ),
              ],
            ),
          ),
          if (name.hasAudio)
            IconButton(
              tooltip: context.p3('asma.audio'),
              onPressed: onPlay,
              icon: const Icon(Icons.volume_up_outlined),
            ),
        ],
      ),
    );
  }
}
