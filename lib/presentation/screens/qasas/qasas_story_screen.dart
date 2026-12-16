import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/qasas_strings.dart';
import '../../../core/qasas/qasas.dart';
import '../../../core/qasas/qasas_audio_cache.dart';
import '../../../core/qasas/qasas_progress.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../state/audio_controller.dart';
import '../../widgets/noor_ornaments.dart';
import '../reading/reader_screen.dart';

/// The three ways of experiencing a story. All share one progress record.
enum QasasMode { text, listen, readListen }

extension QasasModeInfo on QasasMode {
  String get labelKey => 'qasas.mode.$name';
}

/// One prophet's story: text, narration and read-and-listen.
///
/// Story prose is shown only when a reviewer has supplied it; until then the
/// chapter lists its ayah references and sources with a clear pending notice.
/// Narration reuses the app's single [AudioController], so starting it stops
/// any Qur'an recitation and vice versa.
class QasasStoryScreen extends StatefulWidget {
  const QasasStoryScreen({super.key, required this.story, required this.content});

  final ProphetStory story;
  final QasasContent content;

  @override
  State<QasasStoryScreen> createState() => _QasasStoryScreenState();
}

class _QasasStoryScreenState extends State<QasasStoryScreen> {
  SharedPreferences? _prefs;
  QasasProgress _progress = const QasasProgress();
  QasasMode _mode = QasasMode.text;
  bool _loaded = false;

  AudioController? _audio;
  Duration _audioPosition = Duration.zero;
  bool _audioPlaying = false;
  String? _playingChapterId;

  final QasasAudioCache _cache = QasasAudioCache();
  final Set<String> _downloading = <String>{};
  final Set<String> _downloaded = <String>{};
  final Map<String, GlobalKey> _chapterKeys = <String, GlobalKey>{};

  ProphetStory get _story => widget.story;
  bool get _urdu => context.strings.isUrdu;

  @override
  void initState() {
    super.initState();
    for (final chapter in _story.chapters) {
      _chapterKeys[chapter.id] = GlobalKey();
    }
    _load();
    _refreshDownloads();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_audio != null) return;
    try {
      _audio = context.read<AudioController>()..addListener(_onAudio);
    } on Object {
      _audio = null;
    }
  }

  @override
  void dispose() {
    _audio?.removeListener(_onAudio);
    unawaited(_saveProgress());
    super.dispose();
  }

  void _onAudio() {
    final audio = _audio;
    if (!mounted || audio == null) return;
    final position = audio.position;
    if (position.inSeconds == _audioPosition.inSeconds && audio.playing == _audioPlaying) {
      return;
    }
    setState(() {
      _audioPosition = position;
      _audioPlaying = audio.playing;
    });
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(QasasProgress.prefsKey);
      final decoded = raw == null ? null : jsonDecode(raw);
      final progress = decoded is Map
          ? QasasProgress.fromJson(Map<String, dynamic>.from(decoded))
          : const QasasProgress();
      if (!mounted) return;
      setState(() {
        _prefs = prefs;
        _progress = progress;
        _mode = _modeFrom(progress.positionFor(_story.id)?.mode);
        _loaded = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loaded = true);
    }
  }

  /// Marks narration files that are already cached on this device.
  Future<void> _refreshDownloads() async {
    for (final chapter in _story.chapters) {
      if (!chapter.hasNarration) continue;
      final path = await _cache.cachedPath(_story.id, chapter.id);
      if (path != null && mounted) setState(() => _downloaded.add(chapter.id));
    }
  }

  QasasMode _modeFrom(String? value) => switch (value) {
        'listen' => QasasMode.listen,
        'readListen' => QasasMode.readListen,
        _ => QasasMode.text,
      };

  Future<void> _saveProgress() async {
    try {
      await _prefs?.setString(QasasProgress.prefsKey, jsonEncode(_progress.toJson()));
    } catch (_) {
      // The in-memory progress still applies for this session.
    }
  }

  String? get _activeChapterId =>
      _playingChapterId ??
      _progress.positionFor(_story.id)?.chapterId ??
      (_story.chapters.isEmpty ? null : _story.chapters.first.id);

  Future<void> _savePosition({int? paragraphIndex}) async {
    final chapterId = _activeChapterId;
    if (chapterId == null) return;
    final previous = _progress.positionFor(_story.id);
    final position = QasasPosition(
      chapterId: chapterId,
      paragraphIndex: paragraphIndex ?? previous?.paragraphIndex ?? 0,
      audioSeconds: _audioPosition.inSeconds,
      mode: _mode.name,
      updatedAt: DateTime.now(),
    );
    setState(() => _progress = _progress.withPosition(_story.id, position));
    await _saveProgress();
  }

  Future<void> _setMode(QasasMode mode) async {
    setState(() => _mode = mode);
    await _savePosition();
  }

  Future<void> _changeFont(double delta) async {
    final next = _progress.withFontScale(_progress.fontScale + delta);
    setState(() => _progress = next);
    await _saveProgress();
  }

  Future<void> _toggleBookmark(String chapterId) async {
    final next = _progress.toggleBookmark(_story.id, chapterId);
    setState(() => _progress = next);
    await _saveProgress();
  }

  Future<void> _resume() async {
    final position = _progress.positionFor(_story.id);
    if (position == null) return;
    setState(() => _mode = _modeFrom(position.mode));
    final key = _chapterKeys[position.chapterId]?.currentContext;
    if (key != null) {
      await Scrollable.ensureVisible(key, duration: const Duration(milliseconds: 350));
    }
    if (!mounted) return;
    setState(() => _audioPosition = Duration(seconds: position.audioSeconds));
  }

  void _openAyah(AyahRef ref) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReaderScreen(surahNumber: ref.surah, initialVerse: ref.ayah),
      ),
    );
  }

  String? _narrationUrl(QasasChapter chapter) {
    final path = chapter.audioPath;
    if (path == null || path.trim().isEmpty) return null;
    try {
      return Supabase.instance.client.storage.from(qasasAudioBucket).getPublicUrl(path);
    } on Object {
      return null;
    }
  }

  Future<void> _playChapter(QasasChapter chapter) async {
    final audio = _audio;
    final url = _narrationUrl(chapter);
    final localPath = await _cache.cachedPath(_story.id, chapter.id);
    if (audio == null || (url == null && localPath == null) || !mounted) return;
    setState(() => _playingChapterId = chapter.id);
    await audio.playUrl(
      url ?? '',
      label: '${_story.name.get(_urdu)} · ${chapter.title.get(_urdu)}',
      localPath: localPath,
    );
    await _savePosition();
  }

  Future<void> _toggleChapter(QasasChapter chapter) async {
    final audio = _audio;
    if (audio == null) return;
    if (_playingChapterId == chapter.id) {
      if (audio.playing) {
        await audio.pause();
        await _savePosition();
      } else {
        await audio.resume();
      }
      return;
    }
    await _playChapter(chapter);
  }

  Future<void> _download(QasasChapter chapter) async {
    final url = _narrationUrl(chapter);
    if (url == null || _downloading.contains(chapter.id)) return;
    setState(() => _downloading.add(chapter.id));
    try {
      await _cache.download(url, _story.id, chapter.id);
      if (mounted) setState(() => _downloaded.add(chapter.id));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.qasas('qasas.audioPending'))),
      );
    } finally {
      if (mounted) setState(() => _downloading.remove(chapter.id));
    }
  }

  Future<void> _deleteDownload(QasasChapter chapter) async {
    await _cache.delete(_story.id, chapter.id);
    if (!mounted) return;
    setState(() => _downloaded.remove(chapter.id));
  }

  Future<void> _seek(double seconds) async {
    await _audio?.seek(Duration(seconds: seconds.round()));
    await _savePosition();
  }

  @override
  Widget build(BuildContext context) {
    final position = _progress.positionFor(_story.id);
    final bookmarkId = _activeChapterId;
    return Scaffold(
      appBar: AppBar(
        title: Text(_story.name.get(_urdu), maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: <Widget>[
          IconButton(
            tooltip: context.qasas('qasas.fontSmaller'),
            onPressed: () => _changeFont(-0.1),
            icon: const Icon(Icons.text_decrease_rounded),
          ),
          IconButton(
            tooltip: context.qasas('qasas.fontLarger'),
            onPressed: () => _changeFont(0.1),
            icon: const Icon(Icons.text_increase_rounded),
          ),
          if (bookmarkId != null)
            IconButton(
              tooltip: context.qasas(
                _progress.isBookmarked(_story.id, bookmarkId)
                    ? 'qasas.bookmarkRemove'
                    : 'qasas.bookmark',
              ),
              onPressed: () => _toggleBookmark(bookmarkId),
              icon: Icon(
                _progress.isBookmarked(_story.id, bookmarkId)
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
              ),
            ),
        ],
      ),
      body: NoorPage(
        scrollable: true,
        maxWidth: 760,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _StoryHeader(story: _story, onOpenAyah: _openAyah),
            const SizedBox(height: 12),
            if (!_loaded)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...<Widget>[
              if (position != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: ActionChip(
                      avatar: const Icon(Icons.history_rounded, size: 17),
                      label: Text(context.qasas('qasas.resume')),
                      onPressed: _resume,
                    ),
                  ),
                ),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: <Widget>[
                  for (final mode in QasasMode.values)
                    ChoiceChip(
                      label: Text(context.qasas(mode.labelKey)),
                      selected: _mode == mode,
                      onSelected: (_) => _setMode(mode),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (_story.chapters.isEmpty)
                _PendingCard(
                  refs: _story.ayahRefs,
                  sources: const <String>[],
                  onOpenAyah: _openAyah,
                )
              else
                for (final chapter in _story.chapters)
                  Padding(
                    key: _chapterKeys[chapter.id],
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _buildChapter(chapter),
                  ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildChapter(QasasChapter chapter) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final bookmarked = _progress.isBookmarked(_story.id, chapter.id);
    final playing = _playingChapterId == chapter.id && _audioPlaying;
    final starts = paragraphAudioStarts(chapter.paragraphs);
    final active = _playingChapterId == chapter.id
        ? activeParagraphIndex(starts, _audioPosition)
        : null;
    final duration = _playingChapterId == chapter.id ? _audio?.duration ?? Duration.zero : Duration.zero;
    final downloaded = _downloaded.contains(chapter.id);
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(chapter.title.get(_urdu), style: theme.textTheme.titleSmall),
              ),
              IconButton(
                tooltip: context.qasas(bookmarked ? 'qasas.bookmarkRemove' : 'qasas.bookmark'),
                visualDensity: VisualDensity.compact,
                onPressed: () => _toggleBookmark(chapter.id),
                icon: Icon(
                  bookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                  size: 19,
                  color: bookmarked ? noor.goldInk : theme.colorScheme.outline,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (!chapter.hasText)
            _PendingCard(
              refs: chapter.ayahRefs,
              sources: chapter.sources,
              onOpenAyah: _openAyah,
              compact: true,
            )
          else
            for (var index = 0; index < chapter.paragraphs.length; index++)
              if (!chapter.paragraphs[index].isEmpty)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(vertical: 3),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: active == index ? noor.gold.withValues(alpha: 0.16) : null,
                    borderRadius: BorderRadius.circular(NoorRadii.small),
                  ),
                  child: Text(
                    chapter.paragraphs[index].text.get(_urdu),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontSize: 15 * _progress.fontScale,
                      height: 1.75,
                    ),
                  ),
                ),
          if (chapter.lessons.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(context.qasas('qasas.lessons'), style: theme.textTheme.labelMedium),
            for (final lesson in chapter.lessons)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('• ${lesson.get(_urdu)}', style: theme.textTheme.bodySmall),
              ),
          ],
          if (chapter.ayahRefs.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final ref in chapter.ayahRefs)
                  ActionChip(
                    avatar: const Icon(Icons.menu_book_outlined, size: 16),
                    label: Text(ref.label),
                    onPressed: () => _openAyah(ref),
                  ),
              ],
            ),
          ],
          if (chapter.sources.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              '${context.qasas('qasas.sources')}: ${chapter.sources.join(' · ')}',
              style: theme.textTheme.labelSmall,
            ),
          ],
          if (_mode != QasasMode.text) ...<Widget>[
            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 8),
            if (!chapter.hasNarration)
              Row(
                children: <Widget>[
                  Icon(Icons.headphones_outlined, size: 18, color: theme.colorScheme.outline),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.qasas('qasas.audioPending'),
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
                ],
              )
            else
              Row(
                children: <Widget>[
                  IconButton.filledTonal(
                    onPressed: () => _toggleChapter(chapter),
                    icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                  ),
                  Expanded(
                    child: Slider(
                      value: (_playingChapterId == chapter.id
                              ? _audioPosition.inSeconds.toDouble()
                              : 0)
                          .clamp(0, duration.inSeconds.toDouble() == 0
                              ? 1
                              : duration.inSeconds.toDouble())
                          .toDouble(),
                      max: duration.inSeconds.toDouble() == 0
                          ? 1
                          : duration.inSeconds.toDouble(),
                      onChanged: _playingChapterId == chapter.id && duration > Duration.zero
                          ? _seek
                          : null,
                    ),
                  ),
                  PopupMenuButton<double>(
                    tooltip: '${_audio?.playbackSpeed ?? 1}×',
                    onSelected: (speed) => _audio?.setPlaybackSpeed(speed),
                    itemBuilder: (_) => <PopupMenuEntry<double>>[
                      for (final speed in <double>[0.75, 1, 1.25, 1.5])
                        PopupMenuItem<double>(value: speed, child: Text('$speed×')),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text('${_audio?.playbackSpeed ?? 1}×'),
                    ),
                  ),
                  PopupMenuButton<int>(
                    tooltip: context.qasas('qasas.sleepTimer'),
                    onSelected: (minutes) {
                      if (minutes == 0) {
                        _audio?.cancelSleepTimer();
                      } else {
                        _audio?.startSleepTimer(Duration(minutes: minutes));
                      }
                    },
                    itemBuilder: (_) => <PopupMenuEntry<int>>[
                      PopupMenuItem<int>(value: 0, child: Text(context.qasas('qasas.sleepOff'))),
                      for (final minutes in <int>[15, 30, 60])
                        PopupMenuItem<int>(value: minutes, child: Text('$minutes min')),
                    ],
                    child: const Icon(Icons.bedtime_outlined, size: 20),
                  ),
                  IconButton(
                    tooltip: context.qasas('qasas.download'),
                    onPressed: _downloading.contains(chapter.id)
                        ? null
                        : downloaded
                            ? () => _deleteDownload(chapter)
                            : () => _download(chapter),
                    icon: Icon(
                      downloaded
                          ? Icons.download_done_rounded
                          : Icons.download_outlined,
                    ),
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}

class _StoryHeader extends StatelessWidget {
  const _StoryHeader({required this.story, required this.onOpenAyah});

  final ProphetStory story;
  final ValueChanged<AyahRef> onOpenAyah;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: noor.heroGradient,
      ),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: noor.gold.withValues(alpha: 0.16),
                ),
                child: Center(
                  child: Text(
                    story.arabicName,
                    style: const TextStyle(
                      fontFamily: NoorFonts.arabicHeading,
                      fontSize: 20,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(story.name.get(context.strings.isUrdu), style: theme.textTheme.titleMedium),
                    Text(
                      story.hasChapters
                          ? context.qasas('qasas.chapters', <String, String>{
                              'count': '${story.chapters.length}',
                            })
                          : context.qasas('qasas.pending'),
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
              NoorBadge(label: '${story.order}', glyph: NoorGlyph.star8, tint: noor.goldInk),
            ],
          ),
          if (story.ayahRefs.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final ref in story.ayahRefs)
                  ActionChip(
                    avatar: const Icon(Icons.menu_book_outlined, size: 16),
                    label: Text(ref.label),
                    onPressed: () => onOpenAyah(ref),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// The clearly marked stand-in while a human-reviewed text is missing.
class _PendingCard extends StatelessWidget {
  const _PendingCard({
    required this.refs,
    required this.sources,
    required this.onOpenAyah,
    this.compact = false,
  });

  final List<AyahRef> refs;
  final List<String> sources;
  final ValueChanged<AyahRef> onOpenAyah;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: noor.gold.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(NoorRadii.small + 2),
        border: Border.all(color: noor.gold.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.edit_note_rounded, size: 18, color: noor.goldInk),
              const SizedBox(width: 6),
              Expanded(
                child: Text(context.qasas('qasas.pending'), style: theme.textTheme.labelMedium),
              ),
            ],
          ),
          if (!compact) ...<Widget>[
            const SizedBox(height: 4),
            Text(context.qasas('qasas.pendingBody'), style: theme.textTheme.bodySmall),
          ],
          if (refs.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final ref in refs)
                  ActionChip(
                    avatar: const Icon(Icons.menu_book_outlined, size: 16),
                    label: Text(ref.label),
                    onPressed: () => onOpenAyah(ref),
                  ),
              ],
            ),
          ],
          if (sources.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              '${context.qasas('qasas.sources')}: ${sources.join(' · ')}',
              style: theme.textTheme.labelSmall,
            ),
          ],
        ],
      ),
    );
  }
}
