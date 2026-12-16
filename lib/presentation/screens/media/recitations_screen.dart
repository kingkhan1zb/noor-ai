import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/l10n/misc_strings.dart';
import '../../../core/l10n/noor_l10n.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../core/theme/noor_motion.dart';
import '../../../core/theme/waveform_painter.dart';
import '../../../domain/entities/media.dart';
import '../../../state/audio_controller.dart';
import '../../../state/media_controller.dart';
import '../../../state/study_controller.dart';
import '../../widgets/noor_ornaments.dart';
import 'compare_recitation_screen.dart';

class RecitationsScreen extends StatelessWidget {
  const RecitationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final media = context.watch<MediaController>();
    final audio = context.watch<AudioController>();
    final theme = Theme.of(context);
    final strings = context.strings;

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.misc('misc.recitations.title')),
        actions: <Widget>[
          IconButton(
            tooltip: strings.misc('misc.recitations.refresh'),
            icon: const Icon(Icons.refresh_rounded),
            onPressed: media.available && !media.busy ? media.load : null,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: !media.available
          ? NoorEmptyState(
              glyph: NoorGlyph.headphones,
              title: strings.misc('misc.recitations.storageTitle'),
              message: strings.misc('misc.recitations.storageBody'),
            )
          : NoorPage(
              scrollable: true,
              maxWidth: 760,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _RecordHero(media: media),
                  const SizedBox(height: 24),
                  SectionHeader(
                    title: strings.misc('misc.recitations.savedTitle'),
                    subtitle: strings.misc('misc.recitations.savedSubtitle'),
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
                              strings.misc('misc.recitations.empty'),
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
    final strings = context.strings;
    return SoftCard(
      padding: const EdgeInsetsDirectional.fromSTEB(18, 16, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              NoorIcon(NoorGlyph.microphone, size: 21, color: noor.goldInk),
              const SizedBox(width: 8),
              Text(strings.misc('misc.recitations.practiceTitle'), style: theme.textTheme.titleMedium),
              const Spacer(),
              if (media.isRecording)
                NoorBadge(
                  label: strings.misc('misc.recitations.live'),
                  glyph: NoorGlyph.waveform,
                  tint: theme.colorScheme.error,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            strings.misc('misc.recitations.heroBody'),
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
                    label: Text(strings.misc('misc.recitations.stopSave')),
                  ),
                ),
                const SizedBox(width: 12),
                TextButton(
                  onPressed: media.busy ? null : media.cancelRecording,
                  child: Text(strings.t('common.cancel')),
                ),
              ],
            ),
          ] else
            FilledButton.icon(
              onPressed: media.busy || !media.recordingSupported ? null : media.startRecording,
              icon: const Icon(Icons.mic_rounded),
              label: Text(strings.misc('misc.recitations.start')),
            ),
          if (!media.recordingSupported) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              strings.misc('misc.recitations.mobileOnly'),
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
    final strings = context.strings;
    final playing = audio.label == item.displayName && audio.playing;
    return SoftCard(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 6, 10),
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
                  item.createdAt == null
                      ? strings.misc('misc.recitations.privateRecording')
                      : strings
                          .misc('misc.recitations.savedAt')
                          .replaceFirst('{date}', item.createdAt!.toLocal().toString()),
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
            tooltip: strings.t('home.compare'),
            icon: const Icon(Icons.compare_arrows_rounded),
            onPressed: () => _compare(context),
          ),
          IconButton(
            tooltip: strings.misc('misc.recitations.play'),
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
            tooltip: strings.misc('misc.recitations.delete'),
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => _delete(context),
          ),
        ],
      ),
    );
  }

  void _compare(BuildContext context) {
    final lastRead = context.read<StudyController>().lastRead;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CompareRecitationScreen(
          item: item,
          initialSurahNumber: lastRead?.surahNumber,
          initialVerseNumber: lastRead?.verseNumber,
        ),
      ),
    );
  }

  void _delete(BuildContext context) {
    final strings = context.strings;
    showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.misc('misc.recitations.deleteTitle')),
        content: Text(strings.misc('misc.recitations.deleteBody')),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(strings.t('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(strings.misc('misc.recitations.delete')),
          ),
        ],
      ),
    ).then((confirmed) {
      if (confirmed == true) media.deleteRecording(item);
    });
  }
}
