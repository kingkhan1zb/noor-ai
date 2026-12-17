import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/audio/download_size.dart';
import '../../../core/audio/reciter.dart';
import '../../../core/l10n/phase5_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/quran_models.dart';
import '../../../domain/repositories/quran_repository.dart';
import '../../../state/audio_controller.dart';
import '../../widgets/noor_ornaments.dart';

/// Offline recitation downloads by surah and reciter, with storage sizes.
///
/// Reuses the existing audio cache, download pipeline and reciter selection;
/// nothing here changes how playback or the Quran reader work.
class DownloadManagerScreen extends StatefulWidget {
  const DownloadManagerScreen({super.key});

  @override
  State<DownloadManagerScreen> createState() => _DownloadManagerScreenState();
}

class _DownloadManagerScreenState extends State<DownloadManagerScreen> {
  final TextEditingController _search = TextEditingController();
  AudioController? _audio;
  QuranRepository? _quran;
  List<SurahMeta> _surahs = const <SurahMeta>[];
  Map<int, int> _sizes = const <int, int>{};
  bool _started = false;
  bool _loading = true;
  bool _wasDownloading = false;
  String _query = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    try {
      _audio = context.read<AudioController>()..addListener(_onAudio);
    } on Object {
      _audio = null;
    }
    try {
      _quran = context.read<QuranRepository>();
    } on Object {
      _quran = null;
    }
    _init();
  }

  @override
  void dispose() {
    _audio?.removeListener(_onAudio);
    _search.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final quran = _quran;
    if (quran == null || _audio == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      await quran.load();
    } catch (_) {
      // The manager still shows the unavailable state.
    }
    await _refreshSizes();
    if (!mounted) return;
    setState(() {
      _surahs = quran.surahs;
      _loading = false;
    });
  }

  Future<void> _refreshSizes() async {
    final audio = _audio;
    if (audio == null) return;
    final sizes = await audio.cachedSizesByAyah();
    if (!mounted) return;
    setState(() => _sizes = sizes);
  }

  void _onAudio() {
    if (!mounted) return;
    setState(() {});
    final downloading = _surahs.any(
      (surah) => _audio?.surahDownloadStatus(surah.number)?.inProgress ?? false,
    );
    if (downloading) {
      _wasDownloading = true;
    } else if (_wasDownloading) {
      _wasDownloading = false;
      _refreshSizes();
    }
  }

  List<SurahMeta> get _visible {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return _surahs;
    return <SurahMeta>[
      for (final surah in _surahs)
        if ('${surah.number}'.contains(query) ||
            surah.englishName.toLowerCase().contains(query) ||
            surah.arabicName.contains(query))
          surah,
    ];
  }

  List<Verse> _verses(SurahMeta surah) => _quran?.versesForSurah(surah.number) ?? const <Verse>[];

  Future<void> _download(SurahMeta surah) async {
    final audio = _audio;
    if (audio == null) return;
    await audio.downloadSurah(surah.number, _verses(surah));
    await _refreshSizes();
  }

  Future<void> _delete(SurahMeta surah) async {
    final audio = _audio;
    if (audio == null) return;
    await audio.deleteSurahDownload(surah.number, _verses(surah));
    await _refreshSizes();
  }

  Future<void> _setReciter(Reciter reciter) async {
    await _audio?.setReciter(reciter);
    await _refreshSizes();
  }

  @override
  Widget build(BuildContext context) {
    final audio = _audio;
    final available = audio != null && audio.downloadsSupported && _quran != null;
    final totalBytes = _sizes.values.fold(0, (sum, size) => sum + size);
    return Scaffold(
      appBar: AppBar(title: Text(context.p5('downloads.title'))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : NoorPage(
              scrollable: true,
              maxWidth: 720,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (!available)
                    SoftCard(child: Text(context.p5('downloads.unavailable')))
                  else ...<Widget>[
                    SoftCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Text(context.p5('downloads.reciter'), style: Theme.of(context).textTheme.labelMedium),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: <Widget>[
                              for (final reciter in audio.reciters)
                                ChoiceChip(
                                  label: Text(reciter.name),
                                  selected: audio.reciter.id == reciter.id,
                                  onSelected: (_) => _setReciter(reciter),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            context.p5('downloads.storage', <String, String>{
                              'size': formatBytes(totalBytes),
                            }),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _search,
                      onChanged: (value) => setState(() => _query = value),
                      decoration: InputDecoration(
                        hintText: context.p5('downloads.search'),
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                                onPressed: () {
                                  _search.clear();
                                  setState(() => _query = '');
                                },
                                icon: const Icon(Icons.close_rounded),
                              ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (_visible.isEmpty)
                      SoftCard(
                        child: Text(
                          context.p5('downloads.empty'),
                          textAlign: TextAlign.center,
                        ),
                      )
                    else
                      for (final surah in _visible) ...<Widget>[
                        _SurahDownloadRow(
                          surah: surah,
                          summary: summarizeSurahDownload(
                            _verses(surah).map((verse) => verse.globalNumber),
                            _sizes,
                          ),
                          status: audio.surahDownloadStatus(surah.number),
                          onDownload: () => _download(surah),
                          onDelete: () => _delete(surah),
                        ),
                        const SizedBox(height: 8),
                      ],
                  ],
                ],
              ),
            ),
    );
  }
}

class _SurahDownloadRow extends StatelessWidget {
  const _SurahDownloadRow({
    required this.surah,
    required this.summary,
    required this.status,
    required this.onDownload,
    required this.onDelete,
  });

  final SurahMeta surah;
  final SurahDownloadSummary summary;
  final SurahDownloadStatus? status;
  final VoidCallback onDownload;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final inProgress = status?.inProgress ?? false;
    final progress = inProgress
        ? (status!.total == 0 ? 0.0 : status!.downloaded / status!.total)
        : summary.progress;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      child: Row(
        children: <Widget>[
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: noor.gold.withValues(alpha: 0.14),
            ),
            child: Center(child: Text('${surah.number}', style: theme.textTheme.labelMedium)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(surah.englishName, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall),
                Text(
                  <String>[
                    context.p5('downloads.ayahs', <String, String>{'count': '${surah.numberOfAyahs}'}),
                    if (summary.hasAny) formatBytes(summary.bytes),
                    if (inProgress)
                      context.p5('downloads.progress', <String, String>{
                        'done': '${status!.downloaded}',
                        'total': '${status!.total}',
                      }),
                  ].join(' · '),
                  style: theme.textTheme.labelSmall,
                ),
                if (inProgress || summary.hasAny) ...<Widget>[
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: progress.clamp(0.0, 1.0).toDouble(),
                      minHeight: 4,
                      backgroundColor: theme.colorScheme.surfaceContainerHighest,
                      color: summary.complete ? noor.goldInk : theme.colorScheme.primary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (!summary.complete)
            IconButton(
              tooltip: context.p5('downloads.download'),
              onPressed: inProgress ? null : onDownload,
              icon: const Icon(Icons.cloud_download_outlined),
            ),
          if (summary.hasAny)
            IconButton(
              tooltip: context.p5('downloads.delete'),
              onPressed: inProgress ? null : onDelete,
              icon: Icon(
                summary.complete ? Icons.download_done_rounded : Icons.delete_outline_rounded,
              ),
            ),
        ],
      ),
    );
  }
}
