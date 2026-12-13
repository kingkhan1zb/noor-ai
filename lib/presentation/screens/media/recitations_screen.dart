import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../core/theme/noor_motion.dart';
import '../../../core/theme/waveform_painter.dart';
import '../../../domain/entities/media.dart';
import '../../../state/audio_controller.dart';
import '../../../state/media_controller.dart';
import '../../widgets/noor_ornaments.dart';

class RecitationsScreen extends StatelessWidget {
  const RecitationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final media = context.watch<MediaController>();
    final audio = context.watch<AudioController>();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My recitations'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: media.available && !media.busy ? media.load : null,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: !media.available
          ? NoorEmptyState(
              glyph: NoorGlyph.headphones,
              title: 'Media storage is not configured',
              message:
                  'Add SUPABASE_URL and a Supabase publishable key to .env, then restart the app.',
            )
          : NoorPage(
              scrollable: true,
              maxWidth: 760,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _RecordHero(media: media),
                  const SizedBox(height: 24),
                  const SectionHeader(
                    title: 'Saved recordings',
                    subtitle: 'Private to your account · never sent to the AI companion',
                  ),
                  const SizedBox(height: 12),
                  if (media.busy && media.recordings.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (media.recordings.isEmpty)
                    SoftCard(
                      child: Row(
                        children: <Widget>[
                          NoorIcon(NoorGlyph.waveform, size: 26, color: theme.colorScheme.primary),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Nothing saved yet. Record a passage and it will appear here.',
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...media.recordings.map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _RecordingCard(item: item, media: media, audio: audio),
                      ),
                    ),
                ],
              ),
            ),
    );
  }

}

class _RecordHero extends StatelessWidget {
  const _RecordHero({required this.media});

  final MediaController media;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              NoorIcon(NoorGlyph.microphone, size: 21, color: noor.goldInk),
              const SizedBox(width: 8),
              Text('Practice recording', style: theme.textTheme.titleMedium),
              const Spacer(),
              if (media.isRecording)
                NoorBadge(
                  label: 'Live',
                  glyph: NoorGlyph.waveform,
                  tint: theme.colorScheme.error,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Record your own recitation for private playback. '
            'Audio is never uploaded to the AI companion and is '
            'not used as Qur’anic source text.',
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          if (media.isRecording) ...<Widget>[
            Center(child: _RecordingPulse(color: theme.colorScheme.error)),
            const SizedBox(height: 6),
            AnimatedWaveform(
              color: theme.colorScheme.primary,
              secondaryColor: noor.gold,
              active: true,
              height: 32,
              layers: 3,
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton.icon(
                    onPressed: media.busy ? null : media.stopAndUploadRecording,
                    icon: const Icon(Icons.stop_rounded),
                    label: const Text('Stop & save'),
                  ),
                ),
                const SizedBox(width: 12),
                TextButton(
                  onPressed: media.busy ? null : media.cancelRecording,
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ] else
            FilledButton.icon(
              onPressed: media.busy || !media.recordingSupported ? null : media.startRecording,
              icon: const Icon(Icons.mic_rounded),
              label: const Text('Start recording'),
            ),
          if (!media.recordingSupported) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              'Recording is available in the mobile apps only.',
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (media.error != null) ...<Widget>[
            const SizedBox(height: 12),
            Text(media.error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
        ],
      ),
    );
  }
}

class _RecordingPulse extends StatefulWidget {
  const _RecordingPulse({required this.color});

  final Color color;

  @override
  State<_RecordingPulse> createState() => _RecordingPulseState();
}

class _RecordingPulseState extends State<_RecordingPulse> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (noorReduceMotion(context)) {
      _controller.stop();
      _controller.value = 0.3;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 104,
      height: 104,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          return Stack(
            alignment: Alignment.center,
            children: <Widget>[
              for (var i = 0; i < 3; i++)
                _ring((( _controller.value + i / 3) % 1)),
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.color.withValues(alpha: 0.16),
                  border: Border.all(color: widget.color.withValues(alpha: 0.6)),
                ),
                child: Icon(Icons.mic_rounded, color: widget.color, size: 24),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _ring(double t) {
    final size = 52 + t * 50;
    return Opacity(
      opacity: (1 - t).clamp(0.0, 1.0).toDouble(),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: widget.color.withValues(alpha: 0.5), width: 1.4),
        ),
      ),
    );
  }
}

class _RecordingCard extends StatelessWidget {
  const _RecordingCard({required this.item, required this.media, required this.audio});

  final RecordingItem item;
  final MediaController media;
  final AudioController audio;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final playing = audio.label == item.displayName && audio.playing;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
      child: Row(
        children: <Widget>[
          Container(
            width: 54,
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer.withValues(alpha: noor.isDark ? 0.4 : 0.65),
              borderRadius: BorderRadius.circular(NoorRadii.small),
            ),
            child: CustomPaint(
              painter: WaveformPainter(
                color: noor.isDark ? noor.accent : NoorColors.emeraldDeep,
                secondaryColor: noor.gold,
                opacity: 0.5,
                layers: 3,
                amplitude: 0.6,
                phase: (item.name.hashCode % 100) / 18,
                strokeWidth: 1.1,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(item.displayName, style: theme.textTheme.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(
                  item.createdAt == null ? 'Private recording' : 'Saved ${item.createdAt!.toLocal()}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (playing)
            SizedBox(
              width: 24,
              height: 18,
              child: CustomPaint(
                painter: WaveformPainter(
                  color: theme.colorScheme.primary,
                  secondaryColor: noor.gold,
                  opacity: 0.9,
                  layers: 2,
                  phase: 1.4,
                  strokeWidth: 1.4,
                ),
              ),
            ),
          IconButton(
            tooltip: 'Play',
            icon: Icon(Icons.play_arrow_rounded, color: theme.colorScheme.primary),
            onPressed: () async {
              final url = await media.signedUrl(item);
              if (url != null && context.mounted) {
                await context.read<AudioController>().playUrl(
                      url,
                      label: item.displayName,
                    );
              }
            },
          ),
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => _delete(context),
          ),
        ],
      ),
    );
  }

  void _delete(BuildContext context) {
    showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete recording?'),
        content: const Text('This cannot be undone.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    ).then((confirmed) {
      if (confirmed == true) media.deleteRecording(item);
    });
  }
}
