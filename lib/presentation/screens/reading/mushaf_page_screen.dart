import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/l10n/page_mode_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../data/models/quran_models.dart';
import '../../../state/audio_controller.dart';
import '../../../state/study_controller.dart';
import '../../widgets/mushaf_page_view.dart';
import '../../widgets/noor_ornaments.dart';
import 'reader_screen.dart';

/// Page-by-page mushaf view of the whole Qur'an (Madani pages 1–604).
///
/// Pages come from the bundled verified dataset; swipe horizontally or use the
/// footer arrows, jump to a page number, or open the drawer to jump to the
/// first page of any Juz or Hizb quarter.
class MushafPageScreen extends StatefulWidget {
  const MushafPageScreen({super.key, this.initialPage = 1});

  final int initialPage;

  @override
  State<MushafPageScreen> createState() => _MushafPageScreenState();
}

class _MushafPageScreenState extends State<MushafPageScreen> {
  /// The bundled Madani mushaf has 604 pages; [QuranPageIndex] confirms it.
  static const int _maxPage = 604;

  late final PageController _controller;
  late int _page;
  QuranPageIndex? _index;
  Map<int, SurahMeta> _surahs = const <int, SurahMeta>{};
  bool _loadScheduled = false;

  @override
  void initState() {
    super.initState();
    _page = widget.initialPage.clamp(1, _maxPage);
    _controller = PageController(initialPage: _page - 1);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _scheduleLoad(StudyController study) {
    if (_loadScheduled) return;
    _loadScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      study.loadQuran();
    });
  }

  void _animateTo(int page) {
    if (!_controller.hasClients) return;
    final target = page - 1;
    final current = (_controller.page ?? (_page - 1)).round();
    // Long jumps (a Juz or Hizb away) would animate through every page in
    // between, so jump instantly and keep the short flips animated.
    if ((target - current).abs() > 2) {
      _controller.jumpToPage(target);
      return;
    }
    _controller.animateToPage(
      target,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final study = context.watch<StudyController>();
    final theme = Theme.of(context);

    if (!study.quranLoaded && study.error == null) _scheduleLoad(study);
    if (study.quranLoaded) {
      _index ??= QuranPageIndex.fromRepository(study.quran);
      if (_surahs.isEmpty) {
        _surahs = <int, SurahMeta>{
          for (final surah in study.quran.surahs) surah.number: surah,
        };
      }
    }
    final index = _index;
    final currentVerses = index == null ? const <Verse>[] : index.versesOnPage(_page);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.pageMode('page.mushafMode')),
        actions: <Widget>[
          if (index != null) ...<Widget>[
            IconButton(
              tooltip: context.pageMode('page.jumpToPage'),
              icon: const Icon(Icons.find_in_page_outlined),
              onPressed: () => _showJumpDialog(context, index),
            ),
            IconButton(
              tooltip: context.pageMode('page.aboutTitle'),
              icon: const Icon(Icons.info_outline_rounded),
              onPressed: () => _showAbout(context),
            ),
          ],
        ],
      ),
      drawer: index == null
          ? null
          : _PageNavigationDrawer(
              index: index,
              currentJuz: currentVerses.isEmpty ? 0 : currentVerses.first.juz,
              currentHizbQuarter: currentVerses.isEmpty ? 0 : currentVerses.first.hizbQuarter,
              onJump: _animateTo,
            ),
      body: study.error != null
          ? Center(
              child: Text(
                context.pageMode('page.error'),
                style: TextStyle(color: theme.colorScheme.error),
              ),
            )
          : index == null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const CircularProgressIndicator(),
                      const SizedBox(height: 16),
                      Text(context.pageMode('page.loading'), style: theme.textTheme.bodyMedium),
                    ],
                  ),
                )
              : Column(
                  children: <Widget>[
                    Expanded(
                      child: PageView.builder(
                        controller: _controller,
                        itemCount: index.totalPages,
                        onPageChanged: (value) => setState(() => _page = value + 1),
                        itemBuilder: (context, value) {
                          final pageNumber = value + 1;
                          return MushafPageView(
                            key: ValueKey<int>(pageNumber),
                            page: pageNumber,
                            verses: index.versesOnPage(pageNumber),
                            surahs: _surahs,
                            onVerseTap: (verse) => _showVerseActions(context, verse),
                          );
                        },
                      ),
                    ),
                    _PageFooter(
                      page: _page,
                      totalPages: index.totalPages,
                      onPrevious: _page > 1 ? () => _animateTo(_page - 1) : null,
                      onNext: _page < index.totalPages ? () => _animateTo(_page + 1) : null,
                      onJump: () => _showJumpDialog(context, index),
                    ),
                  ],
                ),
    );
  }

  Future<void> _showJumpDialog(BuildContext context, QuranPageIndex index) async {
    final page = await showDialog<int>(
      context: context,
      builder: (_) => _JumpDialog(totalPages: index.totalPages, currentPage: _page),
    );
    if (page != null) _animateTo(page);
  }

  void _showAbout(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.pageMode('page.aboutTitle')),
        content: Text(dialogContext.pageMode('page.aboutBody')),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(dialogContext.pageMode('common.close')),
          ),
        ],
      ),
    );
  }

  void _showVerseActions(BuildContext context, Verse verse) {
    final study = context.read<StudyController>();
    final audio = context.read<AudioController>();
    final navigator = Navigator.of(context);
    final surah = _surahs[verse.surahNumber];
    final bookmarked = study.isBookmarked(verse.globalNumber);

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: AyahMedallion(number: verse.numberInSurah, size: 40),
              title: Text(surah?.englishName ?? 'Surah ${verse.surahNumber}'),
              subtitle: Text(
                <String>[
                  verse.reference,
                  sheetContext.pageMode('page.pageLine', <String, Object>{'page': verse.page}),
                  if (verse.sajda) sheetContext.pageMode('page.sajdaVerse'),
                ].join(' · '),
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: Icon(bookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded),
              title: Text(sheetContext.pageMode(bookmarked ? 'page.removeBookmark' : 'page.bookmark')),
              onTap: () {
                Navigator.of(sheetContext).pop();
                study.toggleBookmark(verse);
              },
            ),
            ListTile(
              leading: const Icon(Icons.play_circle_outline_rounded),
              title: Text(sheetContext.pageMode('page.playAudio')),
              onTap: () {
                Navigator.of(sheetContext).pop();
                audio.playVerse(verse);
              },
            ),
            ListTile(
              leading: const Icon(Icons.menu_book_rounded),
              title: Text(sheetContext.pageMode('page.openInReader')),
              onTap: () {
                Navigator.of(sheetContext).pop();
                navigator.push(
                  MaterialPageRoute<void>(
                    builder: (_) => ReaderScreen(
                      surahNumber: verse.surahNumber,
                      initialVerse: verse.numberInSurah,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _JumpDialog extends StatefulWidget {
  const _JumpDialog({required this.totalPages, required this.currentPage});

  final int totalPages;
  final int currentPage;

  @override
  State<_JumpDialog> createState() => _JumpDialogState();
}

class _JumpDialogState extends State<_JumpDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.currentPage}');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final value = int.tryParse(_controller.text.trim());
    if (value == null || value < 1 || value > widget.totalPages) {
      setState(() {
        _error = context.pageMode('page.invalidPage', <String, Object>{
          'total': widget.totalPages,
        });
      });
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.pageMode('page.jumpToPage')),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          hintText: context.pageMode('page.pageNumberHint'),
          errorText: _error,
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.pageMode('common.cancel')),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(context.pageMode('page.go')),
        ),
      ],
    );
  }
}

class _PageFooter extends StatelessWidget {
  const _PageFooter({
    required this.page,
    required this.totalPages,
    required this.onPrevious,
    required this.onNext,
    required this.onJump,
  });

  final int page;
  final int totalPages;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onJump;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 6),
        child: Row(
          children: <Widget>[
            IconButton(
              tooltip: context.pageMode('page.previousPage'),
              onPressed: onPrevious,
              icon: const Icon(Icons.arrow_back_rounded),
            ),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(NoorRadii.pill),
                onTap: onJump,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    context.pageMode('page.pageOf', <String, Object>{'page': page, 'total': totalPages}),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: context.pageMode('page.nextPage'),
              onPressed: onNext,
              icon: const Icon(Icons.arrow_forward_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

enum _NavMode { juz, hizb }

class _PageNavigationDrawer extends StatefulWidget {
  const _PageNavigationDrawer({
    required this.index,
    required this.currentJuz,
    required this.currentHizbQuarter,
    required this.onJump,
  });

  final QuranPageIndex index;
  final int currentJuz;
  final int currentHizbQuarter;
  final ValueChanged<int> onJump;

  @override
  State<_PageNavigationDrawer> createState() => _PageNavigationDrawerState();
}

class _PageNavigationDrawerState extends State<_PageNavigationDrawer> {
  _NavMode _mode = _NavMode.juz;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final isJuz = _mode == _NavMode.juz;
    final count = isJuz ? 30 : 240;

    return Drawer(
      child: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(18, 16, 18, 8),
              child: Row(
                children: <Widget>[
                  NoorIcon(NoorGlyph.book, size: 22, color: noor.goldInk),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      context.pageMode('page.navigation'),
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 12),
              child: SegmentedButton<_NavMode>(
                showSelectedIcon: false,
                segments: <ButtonSegment<_NavMode>>[
                  ButtonSegment<_NavMode>(
                    value: _NavMode.juz,
                    label: Text(context.pageMode('page.juzNavigation')),
                  ),
                  ButtonSegment<_NavMode>(
                    value: _NavMode.hizb,
                    label: Text(context.pageMode('page.hizbNavigation')),
                  ),
                ],
                selected: <_NavMode>{_mode},
                onSelectionChanged: (values) => setState(() => _mode = values.first),
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsetsDirectional.fromSTEB(10, 0, 10, 8),
                itemCount: count,
                itemBuilder: (context, i) {
                  final number = i + 1;
                  final page = isJuz
                      ? widget.index.pageForJuz(number)
                      : widget.index.pageForHizbQuarter(number);
                  final selected = isJuz
                      ? number == widget.currentJuz
                      : number == widget.currentHizbQuarter;
                  return ListTile(
                    key: Key(isJuz ? 'juz_$number' : 'hizb_$number'),
                    dense: true,
                    selected: selected,
                    leading: _NavBadge(number: number, selected: selected),
                    title: Text(
                      isJuz
                          ? context.pageMode('page.juzLine', <String, Object>{'juz': number})
                          : context.pageMode('page.hizbLine', <String, Object>{
                              'hizb': hizbOfQuarter(number),
                              'quarter': quarterInHizb(number),
                            }),
                    ),
                    subtitle: Text(
                      context.pageMode('page.pageLine', <String, Object>{'page': page}),
                    ),
                    onTap: () {
                      Navigator.of(context).pop();
                      widget.onJump(page);
                    },
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(18, 4, 18, 12),
              child: Text(
                context.pageMode('page.rukuUnavailable'),
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavBadge extends StatelessWidget {
  const _NavBadge({required this.number, required this.selected});

  final int number;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? noor.gold.withValues(alpha: 0.18) : Colors.transparent,
        border: Border.all(color: noor.gold.withValues(alpha: selected ? 0.6 : 0.3)),
      ),
      child: Text(
        '$number',
        style: TextStyle(
          fontFamily: NoorFonts.body,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: noor.goldInk,
        ),
      ),
    );
  }
}
