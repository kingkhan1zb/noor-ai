import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/library_strings.dart';
import '../../../core/l10n/noor_l10n.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../widgets/noor_ornaments.dart';

/// One well-established event in the life of the Prophet ﷺ.
class SeerahEvent {
  const SeerahEvent({
    required this.id,
    required this.era,
    required this.yearHijri,
    required this.yearGregorianApprox,
    required this.approximate,
    required this.titleEn,
    required this.titleUr,
    required this.summaryEn,
    required this.summaryUr,
    required this.locationEn,
    required this.locationUr,
  });

  final String id;

  /// `makkan` before the Hijra, `medinan` after it.
  final String era;

  /// E.g. `2 AH`, or `before Hijra` for the Makkan years.
  final String yearHijri;
  final String yearGregorianApprox;
  final bool approximate;
  final String titleEn;
  final String titleUr;
  final String summaryEn;
  final String summaryUr;
  final String locationEn;
  final String locationUr;

  bool get isBeforeHijra => era == 'makkan';
  String title(bool urdu) => urdu ? titleUr : titleEn;
  String summary(bool urdu) => urdu ? summaryUr : summaryEn;
  String location(bool urdu) => urdu ? locationUr : locationEn;

  factory SeerahEvent.fromJson(Map<String, dynamic> json) {
    final title = Map<String, dynamic>.from(json['title'] as Map);
    final summary = Map<String, dynamic>.from(json['summary'] as Map);
    final location = Map<String, dynamic>.from(json['location'] as Map);
    return SeerahEvent(
      id: json['id'] as String,
      era: json['era'] as String? ?? 'makkan',
      yearHijri: json['yearHijri'] as String? ?? '',
      yearGregorianApprox: json['yearGregorianApprox'] as String? ?? '',
      approximate: json['approximate'] as bool? ?? false,
      titleEn: title['en'] as String? ?? '',
      titleUr: title['ur'] as String? ?? '',
      summaryEn: summary['en'] as String? ?? '',
      summaryUr: summary['ur'] as String? ?? '',
      locationEn: location['en'] as String? ?? '',
      locationUr: location['ur'] as String? ?? '',
    );
  }
}

/// Loads the bundled Seerah timeline.
class SeerahLibrary {
  const SeerahLibrary([this._bundle]);

  static const String assetPath = 'assets/seed/seerah_timeline.json';

  final AssetBundle? _bundle;

  Future<List<SeerahEvent>> load() async {
    final bundle = _bundle ?? rootBundle;
    final data = await bundle.load(assetPath);
    final decoded = jsonDecode(utf8.decode(Uint8List.sublistView(data))) as Map<String, dynamic>;
    return (decoded['events'] as List<dynamic>)
        .map((item) => SeerahEvent.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList(growable: false);
  }
}

/// Searchable vertical timeline of the Prophet's ﷺ life, grouped by era.
class SeerahTimelineScreen extends StatefulWidget {
  const SeerahTimelineScreen({super.key});

  @override
  State<SeerahTimelineScreen> createState() => _SeerahTimelineScreenState();
}

class _SeerahTimelineScreenState extends State<SeerahTimelineScreen> {
  final TextEditingController _search = TextEditingController();
  late Future<List<SeerahEvent>> _future;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _future = const SeerahLibrary().load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<SeerahEvent> _filtered(List<SeerahEvent> all) {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return all;
    return <SeerahEvent>[
      for (final event in all)
        if (event.titleEn.toLowerCase().contains(query) ||
            event.titleUr.contains(query) ||
            event.summaryEn.toLowerCase().contains(query) ||
            event.summaryUr.contains(query) ||
            event.locationEn.toLowerCase().contains(query) ||
            event.locationUr.contains(query) ||
            event.yearHijri.toLowerCase().contains(query) ||
            event.yearGregorianApprox.toLowerCase().contains(query))
          event,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(context.strings.library('library.seerah.title'))),
      body: NoorPage(
        scrollable: true,
        maxWidth: 720,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SoftCard(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  NoorIcon(NoorGlyph.dome, size: 22, color: noor.goldInk),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          context.strings.library('library.seerah.subtitle'),
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          context.strings.library('library.seerah.approximate'),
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
                hintText: context.strings.library('library.seerah.search'),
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
            FutureBuilder<List<SeerahEvent>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _SeerahError(
                    onRetry: () => setState(() => _future = const SeerahLibrary().load()),
                  );
                }
                final all = snapshot.data;
                if (all == null) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final visible = _filtered(all);
                if (visible.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      context.strings.library('library.seerah.empty'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                  );
                }
                final eras = <String>['makkan', 'medinan'];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (final era in eras)
                      ..._eraBlock(context, era, visible.where((event) => event.era == era).toList()),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _eraBlock(BuildContext context, String era, List<SeerahEvent> events) {
    if (events.isEmpty) return const <Widget>[];
    final theme = Theme.of(context);
    final title = context.strings.library(
      era == 'makkan' ? 'library.seerah.eraMakkan' : 'library.seerah.eraMadinan',
    );
    final caption = context.strings.library(
      era == 'makkan'
          ? 'library.seerah.eraMakkanCaption'
          : 'library.seerah.eraMadinanCaption',
    );
    return <Widget>[
      Padding(
        padding: const EdgeInsetsDirectional.only(top: 10, bottom: 10),
        child: SectionHeader(
          title: title,
          subtitle: caption,
          trailing: Text(
            context.strings.library(
              'library.seerah.eventsCount',
              <String, Object>{'count': events.length},
            ),
            style: theme.textTheme.labelSmall,
          ),
        ),
      ),
      for (var i = 0; i < events.length; i++)
        _TimelineEventTile(
          event: events[i],
          isLast: i == events.length - 1,
          urdu: context.strings.isUrdu,
        ),
      const SizedBox(height: 6),
    ];
  }
}

class _TimelineEventTile extends StatelessWidget {
  const _TimelineEventTile({
    required this.event,
    required this.isLast,
    required this.urdu,
  });

  final SeerahEvent event;
  final bool isLast;
  final bool urdu;

  String _hijri(BuildContext context) {
    if (event.yearHijri == 'before Hijra') {
      return context.strings.library('library.seerah.beforeHijra');
    }
    if (context.strings.isUrdu) return event.yearHijri.replaceAll(' AH', ' ہجری');
    return event.yearHijri;
  }

  String _gregorian(BuildContext context) {
    if (!context.strings.isUrdu) return event.yearGregorianApprox;
    return event.yearGregorianApprox
        .replaceAll('c.', 'تقریباً')
        .replaceAll(' CE', 'ء');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final lineColor = theme.colorScheme.outline.withValues(alpha: 0.45);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: 28,
            child: Column(
              children: <Widget>[
                Container(
                  width: 14,
                  height: 14,
                  margin: const EdgeInsets.only(top: 20),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: noor.gold.withValues(alpha: 0.16),
                    border: Border.all(color: noor.gold.withValues(alpha: 0.7)),
                  ),
                  child: Center(
                    child: Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: noor.gold,
                      ),
                    ),
                  ),
                ),
                if (!isLast) Expanded(child: Container(width: 1.4, color: lineColor)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SoftCard(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        NoorBadge(
                          label: _hijri(context),
                          glyph: NoorGlyph.crescent,
                          tint: noor.goldInk,
                        ),
                        Text(_gregorian(context), style: theme.textTheme.labelSmall),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(event.title(urdu), style: theme.textTheme.titleSmall),
                    const SizedBox(height: 6),
                    Text(
                      event.summary(urdu),
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        Icon(
                          Icons.place_outlined,
                          size: 14,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            event.location(urdu),
                            style: theme.textTheme.labelSmall,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SeerahError extends StatelessWidget {
  const _SeerahError({required this.onRetry});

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
              context.strings.library('library.seerah.unavailable'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(context.strings.library('library.seerah.retry')),
            ),
          ],
        ),
      ),
    );
  }
}
