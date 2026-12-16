import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/l10n/content_strings.dart';
import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/worship_strings.dart';
import '../../../core/prayer/duas.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../widgets/noor_ornaments.dart';

/// Searchable Duas library loaded from the bundled asset.
class DuasScreen extends StatefulWidget {
  const DuasScreen({super.key});

  @override
  State<DuasScreen> createState() => _DuasScreenState();
}

class _DuasScreenState extends State<DuasScreen> {
  static const String _favouritesCategory = '__favourites__';
  static const String _favouritesKey = 'duas.favourites';

  final TextEditingController _search = TextEditingController();
  final Set<String> _favourites = <String>{};
  late Future<List<Dua>> _future;
  String _query = '';
  String? _category;

  @override
  void initState() {
    super.initState();
    _future = DuaLibrary().load();
    _loadFavourites();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadFavourites() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(_favouritesKey) ?? const <String>[];
    if (!mounted) return;
    setState(() {
      _favourites
        ..clear()
        ..addAll(saved);
    });
  }

  Future<void> _toggleFavourite(Dua dua) async {
    final wasSaved = _favourites.contains(dua.id);
    setState(() {
      if (wasSaved) {
        _favourites.remove(dua.id);
      } else {
        _favourites.add(dua.id);
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_favouritesKey, _favourites.toList()..sort());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 1),
        content: Text(
          context.content(wasSaved ? 'content.duas.removed' : 'content.duas.saved'),
        ),
      ),
    );
  }

  Future<void> _copyDua(Dua dua) async {
    await Clipboard.setData(ClipboardData(text: dua.copyText(urdu: context.strings.isUrdu)));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.worship('worship.duas.copied'))),
    );
  }

  List<Dua> _filtered(List<Dua> duas) => <Dua>[
        for (final dua in duas)
          if ((_category == null ||
                  (_category == _favouritesCategory
                      ? _favourites.contains(dua.id)
                      : dua.category == _category)) &&
              dua.matches(_query))
            dua,
      ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(context.worship('worship.duas.title'))),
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
                        Text(context.worship('worship.duas.subtitle'), style: theme.textTheme.bodySmall),
                        const SizedBox(height: 4),
                        Text(
                          context.worship('worship.duas.curatedNote'),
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
                hintText: context.worship('worship.duas.search'),
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _search.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<Dua>>(
              future: _future,
              builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return _ErrorCard(
                      onRetry: () => setState(() => _future = DuaLibrary().load()),
                    );
                  }
                  final duas = snapshot.data;
                  if (duas == null) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final categories = <String>[
                    for (final id in const <String>[
                      DuaCategory.quran,
                      DuaCategory.daily,
                      DuaCategory.remembrance,
                      DuaCategory.comfort,
                    ])
                      if (duas.any((dua) => dua.category == id)) id,
                  ];
                  final visible = _filtered(duas);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: <Widget>[
                            ChoiceChip(
                              label: Text(context.worship('worship.duas.all')),
                              selected: _category == null,
                              onSelected: (_) => setState(() => _category = null),
                            ),
                            const SizedBox(width: 8),
                            ChoiceChip(
                              avatar: Icon(
                                Icons.favorite_rounded,
                                size: 16,
                                color: _category == _favouritesCategory
                                    ? theme.colorScheme.onSecondaryContainer
                                    : noor.goldInk,
                              ),
                              label: Text(
                                '${context.content('content.duas.favourites')} (${_favourites.length})',
                              ),
                              selected: _category == _favouritesCategory,
                              onSelected: (_) => setState(() => _category = _favouritesCategory),
                            ),
                            for (final id in categories) ...<Widget>[
                              const SizedBox(width: 8),
                              ChoiceChip(
                                label: Text(context.worship('worship.duas.category.$id')),
                                selected: _category == id,
                                onSelected: (_) => setState(() => _category = id),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (visible.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            _category == _favouritesCategory && _favourites.isEmpty
                                ? context.content('content.duas.noFavourites')
                                : context.worship('worship.duas.empty'),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium,
                          ),
                        )
                      else
                        for (final dua in visible)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _DuaTile(
                              dua: dua,
                              isFavourite: _favourites.contains(dua.id),
                              onFavourite: () => _toggleFavourite(dua),
                              onCopy: () => _copyDua(dua),
                            ),
                          ),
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

class _DuaTile extends StatelessWidget {
  const _DuaTile({
    required this.dua,
    required this.isFavourite,
    required this.onFavourite,
    required this.onCopy,
  });

  final Dua dua;
  final bool isFavourite;
  final VoidCallback onFavourite;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final strings = context.strings;
    return SoftCard(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => DuaDetailScreen(
            dua: dua,
            isFavourite: isFavourite,
            onToggleFavourite: onFavourite,
          ),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  dua.title(urdu: strings.isUrdu),
                  style: theme.textTheme.titleSmall,
                ),
              ),
              NoorBadge(
                label: dua.fromQuran ? context.worship('worship.duas.category.quran') : dua.source.split('·').last.trim(),
                glyph: dua.fromQuran ? NoorGlyph.book : NoorGlyph.star8,
                tint: noor.goldInk,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Directionality(
            textDirection: TextDirection.rtl,
            child: Text(
              dua.arabic,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontFamily: NoorFonts.quran,
                fontFamilyFallback: const <String>[NoorFonts.quranFallback],
                fontSize: 19,
                height: 1.9,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Icon(Icons.menu_book_outlined, size: 14, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  dua.source,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall,
                ),
              ),
              _TileAction(
                tooltip: context.content(isFavourite ? 'content.duas.unfavourite' : 'content.duas.favourite'),
                icon: isFavourite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                color: isFavourite ? noor.goldInk : theme.colorScheme.onSurfaceVariant,
                onPressed: onFavourite,
              ),
              _TileAction(
                tooltip: context.worship('worship.duas.copy'),
                icon: Icons.copy_rounded,
                color: theme.colorScheme.onSurfaceVariant,
                onPressed: onCopy,
              ),
              Icon(Icons.chevron_right_rounded, size: 18, color: theme.colorScheme.onSurfaceVariant),
            ],
          ),
        ],
      ),
    );
  }
}

class _TileAction extends StatelessWidget {
  const _TileAction({
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 32, height: 32),
      iconSize: 18,
      color: color,
      icon: Icon(icon),
      onPressed: onPressed,
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SoftCard(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              context.worship('worship.duas.unavailable'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(context.worship('worship.retry')),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full dua with Arabic, transliteration, both translations and the source.
class DuaDetailScreen extends StatefulWidget {
  const DuaDetailScreen({
    super.key,
    required this.dua,
    required this.isFavourite,
    required this.onToggleFavourite,
  });

  final Dua dua;
  final bool isFavourite;
  final VoidCallback onToggleFavourite;

  @override
  State<DuaDetailScreen> createState() => _DuaDetailScreenState();
}

class _DuaDetailScreenState extends State<DuaDetailScreen> {
  late bool _favourite = widget.isFavourite;

  Dua get dua => widget.dua;

  Future<void> _copy(BuildContext context) async {
    final strings = context.strings;
    await Clipboard.setData(ClipboardData(text: dua.copyText(urdu: strings.isUrdu)));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.worship('worship.duas.copied'))),
    );
  }

  void _toggleFavourite() {
    widget.onToggleFavourite();
    setState(() => _favourite = !_favourite);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final strings = context.strings;
    final urdu = strings.isUrdu;
    final hasUrduTranslation =
        dua.translationUr.trim().isNotEmpty && dua.translationUr.trim() != dua.translationEn.trim();
    return Scaffold(
      appBar: AppBar(
        title: Text(dua.title(urdu: urdu)),
        actions: <Widget>[
          IconButton(
            tooltip: context.content(
              _favourite ? 'content.duas.unfavourite' : 'content.duas.favourite',
            ),
            icon: Icon(_favourite ? Icons.favorite_rounded : Icons.favorite_border_rounded),
            color: _favourite ? noor.goldInk : null,
            onPressed: _toggleFavourite,
          ),
          IconButton(
            tooltip: context.worship('worship.duas.copy'),
            icon: const Icon(Icons.copy_rounded),
            onPressed: () => _copy(context),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: NoorPage(
        scrollable: true,
        maxWidth: 640,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SoftCard(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Directionality(
                    textDirection: TextDirection.rtl,
                    child: Text(
                      dua.arabic,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontFamily: NoorFonts.quran,
                        fontFamilyFallback: const <String>[NoorFonts.quranFallback],
                        fontSize: 26,
                        height: 2.05,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      NoorBadge(
                        label: dua.source,
                        glyph: dua.fromQuran ? NoorGlyph.book : NoorGlyph.star8,
                        tint: noor.goldInk,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (dua.transliteration.trim().isNotEmpty) ...<Widget>[
              _DuaSection(
                title: context.worship('worship.duas.transliteration'),
                child: Text(
                  dua.transliteration,
                  style: theme.textTheme.bodyMedium?.copyWith(fontStyle: FontStyle.italic),
                ),
              ),
            ],
            const SizedBox(height: 12),
            _DuaSection(
              title: context.worship('worship.duas.meaning'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    '${context.worship('worship.duas.english')} · ${dua.translationEn}',
                    style: theme.textTheme.bodyMedium,
                  ),
                  if (hasUrduTranslation) ...<Widget>[
                    const SizedBox(height: 10),
                    Text(
                      context.worship('worship.duas.urdu'),
                      style: theme.textTheme.labelSmall,
                    ),
                    const SizedBox(height: 2),
                    Directionality(
                      textDirection: TextDirection.rtl,
                      child: Text(
                        dua.translationUr,
                        textAlign: TextAlign.start,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            _DuaSection(
              title: context.worship('worship.duas.source'),
              child: Text(dua.source, style: theme.textTheme.bodyMedium),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => _copy(context),
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: Text(context.worship('worship.duas.copy')),
            ),
          ],
        ),
      ),
    );
  }
}

class _DuaSection extends StatelessWidget {
  const _DuaSection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(title, style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }
}
