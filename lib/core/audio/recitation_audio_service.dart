import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';

/// Playback commands sent by the lock screen, notification and headset
/// buttons. Implemented by `AudioController` so the handler stays free of
/// playback logic.
abstract class RecitationCommands {
  Future<void> resume();
  Future<void> pause();
  Future<void> stop();
  Future<void> skip({required int delta});
  Future<void> seek(Duration position);
}

/// Bridges the existing audioplayers-backed controller to `audio_service`.
///
/// The handler owns no player of its own: media buttons are forwarded to the
/// attached [RecitationCommands], and [publish] mirrors the controller state
/// back to the notification and lock screen.
class NoorAudioHandler extends BaseAudioHandler {
  RecitationCommands? _commands;

  /// The controller currently receiving media-button commands, if any.
  RecitationCommands? get commands => _commands;

  void attach(RecitationCommands commands) {
    _commands = commands;
  }

  void detach(RecitationCommands commands) {
    if (identical(_commands, commands)) _commands = null;
  }

  @override
  Future<void> play() async => _commands?.resume();

  @override
  Future<void> pause() async => _commands?.pause();

  @override
  Future<void> stop() async => _commands?.stop();

  @override
  Future<void> skipToNext() async => _commands?.skip(delta: 1);

  @override
  Future<void> skipToPrevious() async => _commands?.skip(delta: -1);

  @override
  Future<void> seek(Duration position) async => _commands?.seek(position);

  /// Mirrors the current ayah into the media notification / lock screen.
  ///
  /// Call this on playback state changes (start, pause, resume, skip, seek),
  /// not on every position tick: [PlaybackState.updatePosition] is a snapshot
  /// that the system extrapolates from.
  void publish({
    required String label,
    required String? reference,
    required String reciter,
    required bool playing,
    required Duration position,
    required Duration duration,
  }) {
    mediaItem.add(
      MediaItem(
        id: reference ?? label,
        title: label,
        artist: reciter,
        album: 'Noor AI',
        duration: duration > Duration.zero ? duration : null,
      ),
    );
    playbackState.add(
      PlaybackState(
        controls: <MediaControl>[
          MediaControl.skipToPrevious,
          playing ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: const <MediaAction>{MediaAction.seek, MediaAction.stop},
        androidCompactActionIndices: const <int>[0, 1, 2],
        processingState: AudioProcessingState.ready,
        playing: playing,
        updatePosition: position,
        bufferedPosition: duration,
      ),
    );
  }
}

/// Entry point for `audio_service`, initialised once from `main`.
///
/// Web (and desktop, where audio_service has no media-session integration)
/// stays on the plain in-app player: [handler] is null and every hook is a
/// no-op.
class RecitationAudioService {
  RecitationAudioService._();

  static NoorAudioHandler? _handler;

  /// The handler created by [init], or null when the platform is unsupported.
  static NoorAudioHandler? get handler => _handler;

  /// Whether lock-screen media controls are wired on this platform.
  static bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Initialises `audio_service`. Safe to call on every platform: unsupported
  /// hosts (and plugin failures) simply leave [handler] null.
  static Future<void> init() async {
    if (!supported || _handler != null) return;
    try {
      _handler = await AudioService.init<NoorAudioHandler>(
        builder: NoorAudioHandler.new,
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'noor_recitation',
          androidNotificationChannelName: 'Noor AI recitation',
          androidNotificationOngoing: true,
        ),
      );
    } on Object catch (error) {
      _handler = null;
      debugPrint('audio_service unavailable: $error');
    }
  }
}
