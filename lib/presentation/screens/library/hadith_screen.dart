import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/content_strings.dart';
import '../../../core/l10n/library_strings.dart';
import '../../../core/l10n/noor_l10n.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../widgets/noor_ornaments.dart';
import 'hadith_detail_screen.dart';
import '../qasas/qasas_screen.dart';
import '../learning/learning_hub_screen.dart';
import 'janazah_guide_screen.dart';
import 'seerah_timeline_screen.dart';

/// One hadith from the bundled sample.
class HadithEntry {
  const HadithEntry({
    required this.id,
    required this.collection,
    required this.collectionName,
    required this.number,
    required this.book,
    required this.bookName,
    required this.narrator,
    required this.text,
    this.grade,
  });

  final String id;

  /// Stable collection id: `bukhari`, `muslim`, `nawawi`, `abudawud` or
  /// `tirmidhi`.
  final String collection;
  final String collectionName;
  final int number;
  final int book;
  final String bookName;
  final String? narrator;
  final String text;

  /// Authenticity grade from the dataset (`Sahih`, `Hasan`, `Da'if`…), or
  /// null when the source provides no grading. Never inferred by the app.
  final String? grade;

  /// Display reference, e.g. `Sahih al-Bukhari 123`.
  String get reference => '$collectionName $number';

  /// Short collection name used in grade badges, e.g. `Bukhari`.
  String get collectionShortName => switch (collection) {
        'bukhari' => 'Bukhari',
        'muslim' => 'Muslim',
        'nawawi' => 'Nawawi',
        'abudawud' => 'Abu Dawud',
        'tirmidhi' => 'Tirmidhi',
        _ => collectionName,
      };

  /// `Sahih (Bukhari)`, or null when the hadith has no grade.
  String? get gradeBadge =>
      grade == null ? null : '$grade ($collectionShortName)';

  /// Plain text for the clipboard.
  String get copyText {
    final buffer = StringBuffer(reference);
    if (bookName.isNotEmpty) buffer.write('\n$bookName');
    if (narrator != null && narrator!.isNotEmpty) buffer.write('\nNarrator: $narrator');
    final badge = gradeBadge;
    if (badge != null) buffer.write('\nGrade: $badge');
    buffer.write('\n\n$text');
    return buffer.toString();
  }

  factory HadithEntry.fromJson(Map<String, dynamic> json) {
    final narrator = (json['narrator'] as String?)?.trim();
    final grade = (json['grade'] as String?)?.trim();
    return HadithEntry(
      id: json['id'] as String,
      collection: json['collection'] as String,
      collectionName: json['collectionName'] as String? ?? '',
      number: (json['number'] as num).toInt(),
      book: (json['book'] as num?)?.toInt() ?? 0,
      bookName: json['bookName'] as String? ?? '',
      narrator: narrator == null || narrator.isEmpty ? null : narrator,
      text: json['text'] as String? ?? '',
      grade: grade == null || grade.isEmpty ? null : grade,
    );
  }
}

/// Loads the hadith sample asset once per instance.
class HadithLibrary {
  const HadithLibrary([this._bundle]);

  static const String assetPath = 'assets/seed/hadith_sample.json';

  final AssetBundle? _bundle;

  Future<List<HadithEntry>> load() async {
    final bundle = _bundle ?? rootBundle;
    final data = await bundle.load(assetPath);
    final decoded = jsonDecode(utf8.decode(Uint8List.sublistView(data))) as Map<String, dynamic>;
    return (decoded['hadiths'] as List<dynamic>)
        .map((item) => HadithEntry.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList(growable: false);
  }
}

/// Localised grade badge for a hadith, e.g. `Sahih (Bukhari)` or
/// `صحیح (بخاری)`. Empty when the dataset gives no grade.
String hadithGradeLabel(BuildContext context, HadithEntry entry) {
  final grade = entry.grade;
  if (grade == null) return '';
  final gradeLabel = switch (grade) {
    'Sahih' => context.strings.library('library.hadith.gradeSahih'),
    'Hasan' => context.strings.library('library.hadith.gradeHasan'),
    _ => grade,
  };
  final collection = context.strings.library('library.hadith.short.${entry.collection}');
  return '$gradeLabel ($collection)';
}

/// Searchable hadith list grouped by book, with collection filters.
class HadithScreen extends StatefulWidget {
  const HadithScreen({super.key});

  @override
  State<HadithScreen> createState() => _HadithScreenState();
}

class _HadithScreenState extends State<HadithScreen> {
  final TextEditingController _search = TextEditingController();
  late Future<List<HadithEntry>> _future;
  String _query = '';
  String? _collection;
  String? _grade;

  @override
  void initState() {
    super.initState();
    _future = const HadithLibrary().load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<HadithEntry> _filtered(List<HadithEntry> all) {
    final query = _query.trim().toLowerCase();
    return <HadithEntry>[
      for (final entry in all)
        if ((_collection == null || entry.collection == _collection) &&
            (_grade == null || entry.grade == _grade) &&
            (query.isEmpty ||
                entry.text.toLowerCase().contains(query) ||
                entry.bookName.toLowerCase().contains(query) ||
                entry.collectionName.toLowerCase().contains(query) ||
                (entry.narrator?.toLowerCase().contains(query) ?? false) ||
                entry.reference.toLowerCase().contains(query)))
          entry,
    ];
  }

  Map<String, List<HadithEntry>> _grouped(List<HadithEntry> entries) {
    final groups = <String, List<HadithEntry>>{};
    for (final entry in entries) {
      final key = entry.bookName.isEmpty ? entry.collectionName : entry.bookName;
      (groups[key] ??= <HadithEntry>[]).add(entry);
    }
    return groups;
  }

  String _gradeLabel(BuildContext context, String grade) => switch (grade) {
        'Sahih' => context.strings.library('library.hadith.gradeSahih'),
        'Hasan' => context.strings.library('library.hadith.gradeHasan'),
        _ => grade,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.strings.library('library.hadith.title')),
        actions: <Widget>[
          PopupMenuButton<String>(
            tooltip: context.strings.library('library.hadith.explore'),
            icon: const Icon(Icons.explore_outlined),
            onSelected: (value) {
              final route = switch (value) {
                'janazah' => MaterialPageRoute<void>(builder: (_) => const JanazahGuideScreen()),
                'qasas' => MaterialPageRoute<void>(builder: (_) => const QasasScreen()),
                'learning' => MaterialPageRoute<void>(builder: (_) => const LearningHubScreen()),
                _ => MaterialPageRoute<void>(builder: (_) => const SeerahTimelineScreen()),
              };
              Navigator.of(context).push(route);
            },
            itemBuilder: (context) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'janazah',
                child: Row(
                  children: <Widget>[
                    Icon(Icons.local_florist_outlined, size: 20, color: noor.goldInk),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(context.strings.library('library.hadith.openJanazah')),
                    ),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'seerah',
                child: Row(
                  children: <Widget>[
                    Icon(Icons.timeline_rounded, size: 20, color: noor.goldInk),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(context.strings.library('library.hadith.openSeerah')),
                    ),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'qasas',
                child: Row(
                  children: <Widget>[
                    Icon(Icons.auto_stories_outlined, size: 20, color: noor.goldInk),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(context.strings.t('qasas.title')),
                    ),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'learning',
                child: Row(
                  children: <Widget>[
                    Icon(Icons.school_outlined, size: 20, color: noor.goldInk),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(context.strings.t('learning.hubTitle')),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: NoorPage(
        scrollable: true,
        maxWidth: 720,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SoftCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(Icons.verified_outlined, size: 19, color: noor.goldInk),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          context.strings.library('library.hadith.subtitle'),
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          context.strings.library('library.hadith.sourceNote'),
                          style: theme.textTheme.labelSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          context.content('content.hadith.expandedNote'),
                          style: theme.textTheme.labelSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          context.strings.library('library.hadith.gradingNote'),
                          style: theme.textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _search,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: context.strings.library('library.hadith.search'),
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: context.strings.library('library.hadith.clearSearch'),
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _search.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<HadithEntry>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _HadithError(
                    onRetry: () => setState(() => _future = const HadithLibrary().load()),
                  );
                }
                final all = snapshot.data;
                if (all == null) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final collections = <String, String>{};
                for (final entry in all) {
                  collections.putIfAbsent(entry.collection, () => entry.collectionName);
                }
                final grades = <String>[];
                for (final entry in all) {
                  final grade = entry.grade;
                  if (grade != null && !grades.contains(grade)) grades.add(grade);
                }
                final visible = _filtered(all);
                final groups = _grouped(visible);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: <Widget>[
                          ChoiceChip(
                            label: Text(context.strings.library('library.hadith.all')),
                            selected: _collection == null,
                            onSelected: (_) => setState(() => _collection = null),
                          ),
                          for (final entry in collections.entries) ...<Widget>[
                            const SizedBox(width: 8),
                            ChoiceChip(
                              label: Text(entry.value),
                              selected: _collection == entry.key,
                              onSelected: (_) => setState(() => _collection = entry.key),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (grades.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: <Widget>[
                            ChoiceChip(
                              label: Text(context.strings.library('library.hadith.gradeAll')),
                              selected: _grade == null,
                              onSelected: (_) => setState(() => _grade = null),
                            ),
                            for (final grade in grades) ...<Widget>[
                              const SizedBox(width: 8),
                              ChoiceChip(
                                avatar: Icon(
                                  Icons.verified_rounded,
                                  size: 16,
                                  color: _grade == grade
                                      ? theme.colorScheme.onSecondaryContainer
                                      : noor.goldInk,
                                ),
                                label: Text(_gradeLabel(context, grade)),
                                selected: _grade == grade,
                                onSelected: (_) => setState(() => _grade = grade),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        Text(
                          context.strings.library(
                            'library.hadith.count',
                            <String, Object>{'count': visible.length},
                          ),
                          style: theme.textTheme.labelSmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    if (visible.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          context.strings.library('library.hadith.empty'),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium,
                        ),
                      )
                    else
                      for (final group in groups.entries) ...<Widget>[
                        _BookHeader(title: group.key, count: group.value.length),
                        for (final entry in group.value)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _HadithTile(entry: entry),
                          ),
                        const SizedBox(height: 4),
                      ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _BookHeader extends StatelessWidget {
  const _BookHeader({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(4, 10, 4, 8),
      child: Row(
        children: <Widget>[
          Container(
            width: 3,
            height: 14,
            margin: const EdgeInsetsDirectional.only(end: 8),
            decoration: BoxDecoration(
              color: noor.gold.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.labelLarge?.copyWith(fontSize: 12.5),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text('$count', style: theme.textTheme.labelSmall),
        ],
      ),
    );
  }
}

class _HadithTile extends StatelessWidget {
  const _HadithTile({required this.entry});

  final HadithEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 14),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => HadithDetailScreen(hadith: entry)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  entry.reference,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              NoorBadge(
                label: entry.collectionName,
                glyph: NoorGlyph.book,
                tint: noor.goldInk,
              ),
            ],
          ),
          if (entry.narrator != null) ...<Widget>[
            const SizedBox(height: 3),
            Text(
              '${context.strings.library('library.hadith.narrator')}: ${entry.narrator}',
              style: theme.textTheme.labelSmall,
            ),
          ],
          const SizedBox(height: 8),
          Text(
            entry.text,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Icon(Icons.menu_book_outlined, size: 14, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  entry.bookName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall,
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 18, color: theme.colorScheme.onSurfaceVariant),
            ],
          ),
        ],
      ),
    );
  }
}

class _HadithError extends StatelessWidget {
  const _HadithError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: SoftCard(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              context.strings.library('library.hadith.unavailable'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(context.strings.library('library.hadith.retry')),
            ),
          ],
        ),
      ),
    );
  }
}
