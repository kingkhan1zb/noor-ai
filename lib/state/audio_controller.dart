import 'dart:async';

import 'package:audioplayers/audioplayers.dart' hide AudioCache;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/audio/recitation_audio_service.dart';
import '../core/audio/reciter.dart';
import '../data/models/quran_models.dart';
import '../data/sources/audio_cache.dart';

/// Offline availability of one surah's recitation for the current reciter.
class SurahDownloadStatus {
  const SurahDownloadStatus({
    required this.downloaded,
    required this.total,
    this.inProgress = false,
  });

  /// Ayahs available offline (or handled so far while downloading).
  final int downloaded;

  /// Ayahs in the surah.
  final int total;

  /// Whether a bulk download is currently running.
  final bool inProgress;

  bool get complete => total > 0 && downloaded >= total && !inProgress;
  bool get hasAny => downloaded > 0;
  double get progress =>
      total == 0 ? 0 : (downloaded / total).clamp(0.0, 1.0).toDouble();
}

class AudioController extends ChangeNotifier implements RecitationCommands {
  /// [enableAudio] is false only in widget tests, where no platform audio
  /// channels exist. Playback calls then degrade to a visible notice.
  ///
  /// [audioCache] can be injected for tests; by default a platform-aware cache
  /// is created (disabled on the web).
  AudioController({bool enableAudio = true, AudioCache? audioCache})
    : _player = enableAudio ? AudioPlayer() : null,
      _audioCache = audioCache ?? AudioCache(),
      _ownsCache = audioCache == null {
    final player = _player;
    if (player != null) {
      _stateSub = player.onPlayerStateChanged.listen(_onState);
      _positionSub = player.onPositionChanged.listen(_onPosition);
      _durationSub = player.onDurationChanged.listen(_onDuration);
      _completeSub = player.onPlayerComplete.listen((_) => _onComplete());
    }
    unawaited(_restoreReciter());
    RecitationAudioService.handler?.attach(this);
  }

  /// SharedPreferences key for the chosen reciter.
  static const String reciterPreferenceKey = 'noor_reciter';

  final AudioPlayer? _player;
  final AudioCache _audioCache;
  final bool _ownsCache;
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration>? _durationSub;
  StreamSubscription<void>? _completeSub;

  List<Verse> _queue = <Verse>[];
  int _index = 0;
  bool _playing = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  String? _error;
  String _label = 'Recitation';
  Reciter _reciter = Reciter.defaultReciter;
  final Set<String> _downloaded = <String>{};
  final Set<String> _downloading = <String>{};
  final Map<int, SurahDownloadStatus> _surahDownloads = <int, SurahDownloadStatus>{};
  final Map<int, int> _surahTokens = <int, int>{};
  int _playToken = 0;
  bool _disposed = false;
  bool _surahMode = false;
  int? _surahNumber;

  // Repeat, sleep timer and speed.
  int? _repeatTimes; // null = off, 0 = infinite, n = total plays per pass.
  int _repeatDone = 0;
  int? _repeatStart;
  int? _repeatEnd;
  double _speed = 1.0;
  Timer? _sleepTimer;
  Duration? _sleepRemaining;

  bool get playing => _playing;
  Duration get position => _position;
  Duration get duration => _duration;
  String? get error => _error;
  String get label => _label;
  String? get currentReference => _queue.isEmpty
      ? null
      : '${_queue[_index].surahNumber}:${_queue[_index].numberInSurah}';

  /// Whether the current queue is a whole-surah recitation started through
  /// [playSurah].
  bool get isSurahMode => _surahMode;

  /// Surah number of the current surah playback, if any.
  int? get surahNumber => _surahNumber;

  /// 1-based ayah number currently loaded in the queue.
  int? get currentVerseNumber => _queue.isEmpty ? null : _queue[_index].numberInSurah;

  /// Number of ayahs in the current queue.
  int get queueLength => _queue.length;

  /// Zero-based index of the current ayah in the queue.
  int get currentIndex => _index;

  /// Currently selected reciter (defaults to Mishary Alafasy).
  Reciter get reciter => _reciter;

  /// All reciters offered in the UI.
  List<Reciter> get reciters => Reciter.all;

  /// Playback speeds offered in the UI.
  static const List<double> playbackSpeeds = <double>[0.75, 1.0, 1.25, 1.5];

  /// Repeat setting: null = off, 0 = infinite, n = total plays per pass.
  int? get repeatTimes => _repeatTimes;

  bool get repeatActive => _repeatTimes != null;

  bool get repeatInfinite => _repeatTimes == 0;

  /// First queue index of the repeat window, when repeat is on.
  int? get repeatStartIndex => _repeatStart;

  /// Last queue index of the repeat window, when repeat is on.
  int? get repeatEndIndex => _repeatEnd;

  /// Whether the repeat window spans more than one ayah.
  bool get repeatRangeActive {
    final start = _repeatStart;
    final end = _repeatEnd;
    return start != null && end != null && start != end;
  }

  /// Current playback speed multiplier.
  double get playbackSpeed => _speed;

  /// Time left on the sleep timer, or null when it is off.
  Duration? get sleepTimerRemaining => _sleepRemaining;

  bool get sleepTimerActive => _sleepRemaining != null;

  /// Whether offline downloads can be stored on this platform (false on web).
  bool get downloadsSupported => _audioCache.supported;

  String? get _currentDownloadKey =>
      _queue.isEmpty ? null : '${_reciter.id}:${_queue[_index].globalNumber}';

  /// Whether the ayah currently loaded in the player is cached on disk.
  bool get currentDownloaded {
    final key = _currentDownloadKey;
    return key != null && _downloaded.contains(key);
  }

  /// Whether the ayah currently loaded in the player is being downloaded.
  bool get currentDownloading {
    final key = _currentDownloadKey;
    return key != null && _downloading.contains(key);
  }

  Future<void> playVerse(Verse verse) => playVerses(<Verse>[
    verse,
  ], label: '${verse.reference} · ${_reciter.name}');

  Future<void> playVerses(
    List<Verse> verses, {
    String label = 'Recitation',
  }) async {
    _surahMode = false;
    _surahNumber = null;
    await _startQueue(verses, label);
  }

  /// Plays a whole surah ayah by ayah, keeping [currentReference] in sync so
  /// the reader can highlight and scroll to the reciting verse.
  ///
  /// Uses the same per-ayah CDN URL and cached-file preference as [playVerse].
  Future<void> playSurah(
    int surahNumber,
    List<Verse> verses, {
    String? label,
  }) async {
    if (verses.isEmpty) return;
    _surahMode = true;
    _surahNumber = surahNumber;
    await _startQueue(verses, label ?? 'Surah $surahNumber · ${_reciter.name}');
  }

  Future<void> _startQueue(List<Verse> verses, String label) async {
    if (verses.isEmpty) return;
    _resetRepeat();
    _queue = List<Verse>.from(verses);
    _index = 0;
    _label = label;
    _error = null;
    await _playCurrent();
  }

  /// Plays an arbitrary URL, used for short-lived Supabase signed URLs of the
  /// user's own recitation recordings and for Qasas narration.
  ///
  /// [localPath] plays an already downloaded file instead of the URL.
  Future<void> playUrl(String url, {required String label, String? localPath}) async {
    _playToken++; // Invalidate any in-flight Qur'an verse load.
    _resetRepeat();
    _queue = const <Verse>[];
    _index = 0;
    _surahMode = false;
    _surahNumber = null;
    _label = label;
    _error = null;
    _position = Duration.zero;
    _duration = Duration.zero;
    final player = _player;
    if (player == null) {
      _playing = false;
      _error = 'Audio playback is unavailable in this environment.';
      _publishToHandler();
      notifyListeners();
      return;
    }
    _publishToHandler();
    notifyListeners();
    try {
      await player.play(
        localPath != null && localPath.isNotEmpty
            ? DeviceFileSource(localPath)
            : UrlSource(url),
      );
      _playing = true;
      _error = null;
    } on Object catch (error) {
      _playing = false;
      _error = 'Audio unavailable: $error';
    }
    _publishToHandler();
    notifyListeners();
  }

  /// Selects a reciter and remembers it for the next launch.
  ///
  /// If a verse is loaded, the current ayah is reloaded from the new reciter
  /// (resuming playback only when it was playing).
  Future<void> setReciter(Reciter reciter) async {
    if (reciter.id == _reciter.id) return;
    final wasPlaying = _playing;
    _reciter = reciter;
    _error = null;
    _playToken++; // Invalidate any in-flight load for the previous reciter.
    // Cached-file state is per reciter: drop it so the reader re-checks.
    _surahDownloads.clear();
    _surahTokens.clear();
    unawaited(_persistReciter(reciter));
    if (_queue.isNotEmpty) {
      final player = _player;
      if (player != null) await player.stop();
      _playing = false;
      _position = Duration.zero;
      _duration = Duration.zero;
    }
    _notify();
    if (_queue.isNotEmpty) await _playCurrent(autoPlay: wasPlaying);
  }

  /// Downloads the ayah currently loaded for the selected reciter.
  ///
  /// State is exposed through [currentDownloading] and [currentDownloaded];
  /// failures surface in [error].
  Future<void> downloadCurrent() async {
    if (_queue.isEmpty) return;
    if (!_audioCache.supported) {
      _error = 'Offline downloads are available in the mobile app only.';
      _notify();
      return;
    }
    final verse = _queue[_index];
    final reciter = _reciter;
    final key = '${reciter.id}:${verse.globalNumber}';
    if (_downloading.contains(key) || _downloaded.contains(key)) return;

    _downloading.add(key);
    _error = null;
    _notify();
    try {
      await _audioCache.download(
        verse.globalNumber,
        reciter.id,
        url: reciter.ayahUrl(verse.globalNumber),
      );
      _downloaded.add(key);
    } on UnsupportedError catch (error) {
      _error = error.message ?? 'Offline downloads are not available here.';
    } on Object catch (error) {
      _error = 'Download failed: $error';
    } finally {
      _downloading.remove(key);
      _notify();
    }
  }

  // ── Whole-surah downloads ────────────────────────────────────────────────

  /// Offline status of [surahNumber] for the current reciter, or null when it
  /// has not been checked yet.
  SurahDownloadStatus? surahDownloadStatus(int surahNumber) =>
      _surahDownloads[surahNumber];

  /// Counts which ayahs of [verses] are already cached, so the reader can show
  /// an "Available offline" state after a restart.
  Future<void> refreshSurahDownloadStatus(
    int surahNumber,
    List<Verse> verses,
  ) async {
    if (!_audioCache.supported || verses.isEmpty) return;
    if (_surahDownloads[surahNumber]?.inProgress ?? false) return;
    final reciter = _reciter;
    final downloaded = await _audioCache.countDownloaded(
      verses.map((verse) => verse.globalNumber),
      reciter.id,
    );
    if (_disposed || reciter.id != _reciter.id) return;
    // A download may have started while the cache was being counted.
    if (_surahDownloads[surahNumber]?.inProgress ?? false) return;
    _surahDownloads[surahNumber] = SurahDownloadStatus(
      downloaded: downloaded,
      total: verses.length,
    );
    _notify();
  }

  /// Downloads every ayah of [verses] for the current reciter, skipping the
  /// ones already cached. Progress is exposed through [surahDownloadStatus].
  Future<void> downloadSurah(int surahNumber, List<Verse> verses) async {
    if (verses.isEmpty) return;
    if (!_audioCache.supported) {
      _error = 'Offline downloads are available in the mobile app only.';
      _notify();
      return;
    }
    if (_surahDownloads[surahNumber]?.inProgress ?? false) return;

    final reciter = _reciter;
    final token = (_surahTokens[surahNumber] ?? 0) + 1;
    _surahTokens[surahNumber] = token;
    final total = verses.length;
    _error = null;
    _surahDownloads[surahNumber] = SurahDownloadStatus(
      downloaded: _surahDownloads[surahNumber]?.downloaded ?? 0,
      total: total,
      inProgress: true,
    );
    _notify();
    try {
      final result = await _audioCache.downloadMany(
        verses.map((verse) => verse.globalNumber),
        reciter.id,
        urlFor: reciter.ayahUrl,
        onProgress: (completed, batchTotal) {
          if (_disposed || _surahTokens[surahNumber] != token) return;
          _surahDownloads[surahNumber] = SurahDownloadStatus(
            downloaded: completed,
            total: batchTotal,
            inProgress: true,
          );
          _notify();
        },
      );
      if (_disposed || _surahTokens[surahNumber] != token) return;
      _surahDownloads[surahNumber] = SurahDownloadStatus(
        downloaded: result.downloaded,
        total: total,
      );
      if (!result.complete) {
        _error = 'Some ayahs could not be downloaded. Try again.';
      }
    } on UnsupportedError catch (error) {
      if (_disposed || _surahTokens[surahNumber] != token) return;
      _surahDownloads.remove(surahNumber);
      _error = error.message ?? 'Offline downloads are not available here.';
    } on Object catch (error) {
      if (_disposed || _surahTokens[surahNumber] != token) return;
      _surahDownloads.remove(surahNumber);
      _error = 'Download failed: $error';
    }
    _notify();
  }

  /// Removes the offline copies of every ayah of [verses] for the current
  /// reciter and resets the surah's download status.
  Future<void> deleteSurahDownload(int surahNumber, List<Verse> verses) async {
    if (verses.isEmpty) return;
    // Invalidate an in-flight download for this surah.
    _surahTokens[surahNumber] = (_surahTokens[surahNumber] ?? 0) + 1;
    try {
      await _audioCache.deleteMany(
        verses.map((verse) => verse.globalNumber),
        _reciter.id,
      );
      _surahDownloads[surahNumber] = SurahDownloadStatus(
        downloaded: 0,
        total: verses.length,
      );
      _error = null;
    } on Object catch (error) {
      _error = 'Could not delete the download: $error';
    }
    _notify();
  }

  /// Bytes cached per ayah for the current reciter, so the download manager
  /// can show per-surah sizes in one pass.
  Future<Map<int, int>> cachedSizesByAyah() => _audioCache.sizesByAyah(_reciter.id);

  Future<void> _playCurrent({bool autoPlay = true}) async {
    final verse = _queue[_index];
    final player = _player;
    final token = ++_playToken;
    _position = Duration.zero;
    _duration = Duration.zero;
    if (player == null) {
      _playing = false;
      _error = 'Audio playback is unavailable in this environment.';
      _notify();
      return;
    }
    final source = await _sourceFor(verse);
    if (_disposed || token != _playToken) return;
    _notify();
    try {
      if (autoPlay) {
        await player.play(source);
        _playing = true;
      } else {
        await player.setSource(source);
        _playing = false;
      }
      if (_speed != 1.0) await player.setPlaybackRate(_speed);
      _error = null;
    } on Object catch (error) {
      _playing = false;
      _error = 'Audio unavailable offline: $error';
    }
    _notify();
  }

  /// Prefers the cached file for this ayah and reciter, then the CDN stream.
  Future<Source> _sourceFor(Verse verse) async {
    final key = '${_reciter.id}:${verse.globalNumber}';
    try {
      final local = await _audioCache.localPath(
        verse.globalNumber,
        _reciter.id,
      );
      if (local != null) {
        _downloaded.add(key);
        return DeviceFileSource(local);
      }
      _downloaded.remove(key);
    } on Object {
      _downloaded.remove(key);
    }
    return UrlSource(_reciter.ayahUrl(verse.globalNumber));
  }

  Future<void> _restoreReciter() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = Reciter.byId(prefs.getString(reciterPreferenceKey) ?? '');
      if (saved == null || saved.id == _reciter.id || _disposed) return;
      _reciter = saved;
      _notify();
    } on Object {
      // Preferences are unavailable in widget tests and restricted hosts:
      // keep the default reciter for this session.
    }
  }

  Future<void> _persistReciter(Reciter reciter) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(reciterPreferenceKey, reciter.id);
    } on Object {
      // The selection still applies for this session.
    }
  }

  @override
  Future<void> pause() async {
    final player = _player;
    if (player == null) return;
    await player.pause();
    _playing = false;
    _publishToHandler();
    notifyListeners();
  }

  @override
  Future<void> resume() async {
    final player = _player;
    if (player == null) return;
    // After a stop the source is released: reload the current ayah instead of
    // resuming a dead player. This also makes lock-screen play work again.
    if (player.state == PlayerState.stopped && _queue.isNotEmpty) {
      await _playCurrent();
      return;
    }
    await player.resume();
    _playing = true;
    _publishToHandler();
    notifyListeners();
  }

  Future<void> toggle() =>
      _playing ? pause() : (_queue.isEmpty ? Future<void>.value() : resume());

  @override
  Future<void> stop() async {
    _cancelSleepTimer();
    _resetRepeat();
    final player = _player;
    if (player == null) {
      _notify();
      return;
    }
    _playToken++; // A load still in flight must not start playing afterwards.
    await player.stop();
    _playing = false;
    _position = Duration.zero;
    _publishToHandler();
    notifyListeners();
  }

  @override
  Future<void> seek(Duration position) async {
    final player = _player;
    if (player == null) return;
    await player.seek(position);
    _position = position;
    _publishToHandler();
    notifyListeners();
  }

  @override
  Future<void> skip({required int delta}) async {
    final next = _index + delta;
    if (next < 0 || next >= _queue.length) return;
    final start = _repeatStart;
    final end = _repeatEnd;
    // Skipping outside the repeat window ends the repeat.
    if (start != null && end != null && (next < start || next > end)) _resetRepeat();
    _index = next;
    await _playCurrent();
  }

  bool get canSkipBack => _index > 0;
  bool get canSkipForward => _index < _queue.length - 1;

  // ── Repeat, sleep timer and speed ─────────────────────────────────────────

  /// Repeats the current verse [times] times in total (3, 5, …), or endlessly
  /// when [times] is 0. Passing null turns repeat off.
  void repeatCurrentVerse({int? times}) {
    if (_queue.isEmpty) return;
    if (times == null) {
      _resetRepeat();
      _notify();
      return;
    }
    _repeatTimes = times < 0 ? 0 : times;
    _repeatDone = 0;
    _repeatStart = _index;
    _repeatEnd = _index;
    _notify();
  }

  /// Loops queue indices [start]..[end] (inclusive).
  ///
  /// [times] counts full passes; 0 (the default) loops until cancelled.
  void repeatRange({required int start, required int end, int times = 0}) {
    if (_queue.isEmpty) return;
    final last = _queue.length - 1;
    final from = start.clamp(0, last);
    final to = end.clamp(0, last);
    _repeatStart = from < to ? from : to;
    _repeatEnd = from < to ? to : from;
    _repeatTimes = times < 0 ? 0 : times;
    _repeatDone = 0;
    _notify();
  }

  /// Turns repeat off.
  void clearRepeat() {
    _resetRepeat();
    _notify();
  }

  void _resetRepeat() {
    _repeatTimes = null;
    _repeatDone = 0;
    _repeatStart = null;
    _repeatEnd = null;
  }

  /// Starts (or restarts) the sleep timer. Playback pauses when it runs out.
  void startSleepTimer(Duration duration) {
    _sleepTimer?.cancel();
    _sleepRemaining = duration;
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), _tickSleepTimer);
    _notify();
  }

  void cancelSleepTimer() {
    _cancelSleepTimer();
    _notify();
  }

  void _cancelSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepRemaining = null;
  }

  void _tickSleepTimer(Timer timer) {
    final remaining = _sleepRemaining;
    if (remaining == null) {
      timer.cancel();
      _sleepTimer = null;
      return;
    }
    final next = remaining - const Duration(seconds: 1);
    if (next <= Duration.zero) {
      _cancelSleepTimer();
      _resetRepeat();
      unawaited(pause());
      _notify();
      return;
    }
    _sleepRemaining = next;
    _notify();
  }

  /// Changes playback speed through the player's rate control.
  Future<void> setPlaybackSpeed(double speed) async {
    _speed = speed;
    final player = _player;
    if (player != null) {
      try {
        await player.setPlaybackRate(speed);
      } on Object {
        // Keep the selection; unsupported rates fall back to 1.0 on playback.
      }
    }
    _notify();
  }

  void _onState(PlayerState state) {
    final playing = state == PlayerState.playing;
    if (playing != _playing) {
      _playing = playing;
      _publishToHandler();
      notifyListeners();
    }
  }

  void _onPosition(Duration position) {
    _position = position;
    notifyListeners();
  }

  void _onDuration(Duration duration) {
    _duration = duration;
    notifyListeners();
  }

  void _onComplete() {
    if (_advanceRepeat()) return;
    if (canSkipForward) {
      _index++;
      unawaited(_playCurrent());
      return;
    }
    _playing = false;
    _position = Duration.zero;
    _publishToHandler();
    notifyListeners();
  }

  /// Repeat bookkeeping after a verse finishes. Returns true when playback was
  /// restarted for a repeat, so the normal verse transition is skipped.
  bool _advanceRepeat() {
    final times = _repeatTimes;
    if (times == null) return false;
    final start = _repeatStart ?? _index;
    final end = _repeatEnd ?? _index;
    if (_index < end) {
      _index++;
      unawaited(_playCurrent());
      return true;
    }
    if (times == 0 || _repeatDone + 1 < times) {
      _repeatDone++;
      _index = start;
      unawaited(_playCurrent());
      return true;
    }
    _resetRepeat();
    return false;
  }

  /// Mirrors the current ayah into the lock-screen / notification handler.
  void _publishToHandler() {
    final handler = RecitationAudioService.handler;
    if (handler == null || !identical(handler.commands, this)) return;
    handler.publish(
      label: _label,
      reference: currentReference,
      reciter: _reciter.name,
      playing: _playing,
      position: _position,
      duration: _duration,
    );
  }

  void _notify() {
    if (_disposed) return;
    _publishToHandler();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sleepTimer?.cancel();
    RecitationAudioService.handler?.detach(this);
    _stateSub?.cancel();
    _positionSub?.cancel();
    _durationSub?.cancel();
    _completeSub?.cancel();
    if (_ownsCache) _audioCache.dispose();
    final player = _player;
    if (player != null) unawaited(player.dispose());
    super.dispose();
  }
}
