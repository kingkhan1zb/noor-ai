import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../core/theme/noor_motion.dart';
import '../../../state/study_controller.dart';
import '../../../data/models/quran_models.dart';
import '../../widgets/noor_ornaments.dart';
import 'reader_screen.dart';

enum SurahSort { revelationOrder, alphabetical, juz, revelationType }

class SurahListScreen extends StatefulWidget {
  const SurahListScreen({super.key});

  @override
  State<SurahListScreen> createState() => _SurahListScreenState();
}

class _SurahListScreenState extends State<SurahListScreen> {
  final _search = TextEditingController();
  String _revelationFilter = 'All';
  bool _bookmarkedOnly = false;
  SurahSort _sort = SurahSort.revelationOrder;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<SurahMeta> _filtered(List<SurahMeta> surahs, Set<int> bookmarkedSurahs) {
    final query = _search.text.trim().toLowerCase();
    final result = surahs.where((surah) {
      final matchesText = query.isEmpty ||
          surah.englishName.toLowerCase().contains(query) ||
          surah.englishNameTranslation.toLowerCase().contains(query) ||
          surah.arabicName.contains(query) ||
          surah.number.toString() == query;
      final matchesRevelation = _revelationFilter == 'All' || surah.revelationType == _revelationFilter;
      final matchesBookmark = !_bookmarkedOnly || bookmarkedSurahs.contains(surah.number);
      return matchesText && matchesRevelation && matchesBookmark;
    }).toList();

    switch (_sort) {
      case SurahSort.revelationOrder:
        result.sort((a, b) => a.number.compareTo(b.number));
        break;
      case SurahSort.alphabetical:
        result.sort((a, b) => a.englishName.compareTo(b.englishName));
        break;
      case SurahSort.juz:
        result.sort((a, b) {
          final byJuz = a.juzStart.compareTo(b.juzStart);
          return byJuz != 0 ? byJuz : a.number.compareTo(b.number);
        });
        break;
      case SurahSort.revelationType:
        result.sort((a, b) {
          final byType = a.revelationType.compareTo(b.revelationType);
          return byType != 0 ? byType : a.number.compareTo(b.number);
        });
        break;
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final study = context.watch<StudyController>();
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final bookmarkedSurahs = study.bookmarks.map((b) => b.surahNumber).toSet();
    final surahs = _filtered(study.quran.surahs, bookmarkedSurahs);
    final lastRead = study.lastRead;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Read the Qur’an'),
        actions: <Widget>[
          PopupMenuButton<SurahSort>(
            tooltip: 'Sort surahs',
            icon: const Icon(Icons.sort_rounded),
            onSelected: (value) => setState(() => _sort = value),
            itemBuilder: (context) => const <PopupMenuEntry<SurahSort>>[
              PopupMenuItem<SurahSort>(value: SurahSort.revelationOrder, child: Text('Revelation order')),
              PopupMenuItem<SurahSort>(value: SurahSort.alphabetical, child: Text('Alphabetical')),
              PopupMenuItem<SurahSort>(value: SurahSort.juz, child: Text('Starting juz')),
              PopupMenuItem<SurahSort>(value: SurahSort.revelationType, child: Text('Revelation type')),
            ],
          ),
        ],
      ),
      body: !study.quranLoaded && study.error == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: <Widget>[
                _column(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: theme.colorScheme.primaryContainer.withValues(alpha: noor.isDark ? 0.5 : 0.85),
                              ),
                              child: Center(
                                child: NoorIcon(
                                  NoorGlyph.rehal,
                                  size: 24,
                                  color: noor.isDark ? noor.accent : NoorColors.emeraldDeep,
                                  strokeWidth: 1.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    'Choose a surah',
                                    style: theme.textTheme.headlineSmall?.copyWith(
                                      fontFamily: NoorFonts.heading,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    'Verified Uthmani text with Saheeh International meanings.',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _search,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            hintText: 'Search name, meaning or number',
                            prefixIcon: Icon(Icons.search_rounded),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: <Widget>[
                              for (final filter in const <String>['All', 'Meccan', 'Medinan'])
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    label: Text(filter),
                                    selected: _revelationFilter == filter,
                                    onSelected: (_) => setState(() => _revelationFilter = filter),
                                  ),
                                ),
                              ChoiceChip(
                                label: const Text('Bookmarked'),
                                avatar: Icon(
                                  Icons.bookmark_rounded,
                                  size: 16,
                                  color: _bookmarkedOnly ? noor.goldInk : theme.colorScheme.onSurfaceVariant,
                                ),
                                selected: _bookmarkedOnly,
                                onSelected: (value) => setState(() => _bookmarkedOnly = value),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: <Widget>[
                            Text(
                              '${surahs.length} surahs · $_sortLabel',
                              style: theme.textTheme.bodySmall,
                            ),
                            const Spacer(),
                            NoorBadge(
                              label: '114 surahs',
                              glyph: NoorGlyph.star8,
                              tint: theme.colorScheme.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: study.error != null
                      ? Center(child: Text(study.error!, style: TextStyle(color: theme.colorScheme.error)))
                      : ListView.separated(
                          key: const Key('surah_list'),
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                          itemCount: surahs.length,
                          separatorBuilder: (_, index) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final surah = surahs[index];
                            final bookmarked = bookmarkedSurahs.contains(surah.number);
                            final isLast = lastRead?.surahNumber == surah.number;
                            return _column(
                              child: NoorFadeRise(
                                delay: Duration(milliseconds: index.clamp(0, 8).toInt() * 28),
                                child: SoftCard(
                                  key: Key('surah_${surah.number}'),
                                  padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => ReaderScreen(surahNumber: surah.number),
                                    ),
                                  ),
                                  child: Row(
                                    children: <Widget>[
                                      NoorHero(
                                        tag: 'surah_badge_${surah.number}',
                                        child: RubElHizbBadge(
                                          number: surah.number,
                                          size: 48,
                                          highlight: bookmarked || isLast,
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: <Widget>[
                                            Row(
                                              crossAxisAlignment: CrossAxisAlignment.baseline,
                                              textBaseline: TextBaseline.alphabetic,
                                              children: <Widget>[
                                                Expanded(
                                                  child: Text(
                                                    surah.englishName,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: theme.textTheme.titleMedium?.copyWith(
                                                      fontFamily: NoorFonts.heading,
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Text(
                                                  surah.arabicName,
                                                  textDirection: TextDirection.rtl,
                                                  style: TextStyle(
                                                    fontFamily: NoorFonts.arabicHeading,
                                                    fontSize: 18,
                                                    height: 1.4,
                                                    color: noor.isDark ? NoorColors.mintSoft : NoorColors.emeraldDeep,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              '${surah.englishNameTranslation} · ${surah.juzLabel} · ${surah.numberOfAyahs} ayahs',
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.bodySmall,
                                            ),
                                            const SizedBox(height: 6),
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 4,
                                              crossAxisAlignment: WrapCrossAlignment.center,
                                              children: <Widget>[
                                                _MetaPill(
                                                  label: surah.revelationType,
                                                  glyph: surah.revelationType == 'Meccan'
                                                      ? NoorGlyph.dome
                                                      : NoorGlyph.star8,
                                                ),
                                                if (bookmarked)
                                                  NoorIcon(NoorGlyph.bookmark, size: 14, color: noor.goldInk),
                                                if (isLast)
                                                  NoorBadge(
                                                    label: 'Last read',
                                                    glyph: NoorGlyph.bookmark,
                                                    tint: noor.goldInk,
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(
                                        bookmarked ? Icons.bookmark_rounded : Icons.chevron_right_rounded,
                                        color: bookmarked
                                            ? noor.goldInk
                                            : theme.colorScheme.onSurfaceVariant,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }

  Widget _column({required Widget child}) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: child,
        ),
      );

  String get _sortLabel => switch (_sort) {
        SurahSort.revelationOrder => 'revelation order',
        SurahSort.alphabetical => 'alphabetical',
        SurahSort.juz => 'by juz',
        SurahSort.revelationType => 'by revelation type',
      };
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.label, required this.glyph});

  final String label;
  final NoorGlyph glyph;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: noor.isDark ? 0.45 : 0.6),
        borderRadius: BorderRadius.circular(NoorRadii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          NoorIcon(glyph, size: 11, color: theme.colorScheme.onSurfaceVariant, strokeWidth: 1.8),
          const SizedBox(width: 4),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}
