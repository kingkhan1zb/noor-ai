import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/phase4_strings.dart';
import '../../../core/learning/baby_names.dart';
import '../../../core/theme/app_theme.dart';
import '../../widgets/noor_ornaments.dart';

/// Islamic baby names with meanings and local favourites.
///
/// Names come from the attributed CC0 dataset in
/// `assets/seed/islamic_baby_names.json`; favourites stay under
/// `noor_baby_name_favourites`.
class BabyNamesScreen extends StatefulWidget {
  const BabyNamesScreen({super.key});

  @override
  State<BabyNamesScreen> createState() => _BabyNamesScreenState();
}

class _BabyNamesScreenState extends State<BabyNamesScreen> {
  static const String favouritesKey = 'noor_baby_name_favourites';

  final BabyNamesLibrary _library = BabyNamesLibrary();
  final TextEditingController _search = TextEditingController();
  late Future<BabyNamesContent> _future;
  SharedPreferences? _prefs;
  Set<String> _favourites = <String>{};
  String _query = '';
  String _gender = 'all';
  bool _favouritesOnly = false;

  @override
  void initState() {
    super.initState();
    _future = _library.load();
    _loadFavourites();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadFavourites() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(favouritesKey) ?? const <String>[];
      if (!mounted) return;
      setState(() {
        _prefs = prefs;
        _favourites = saved.toSet();
      });
    } catch (_) {
      // Favourites are optional; the list still works.
    }
  }

  Future<void> _toggleFavourite(BabyName name) async {
    final next = Set<String>.from(_favourites);
    if (!next.remove(name.name)) next.add(name.name);
    setState(() => _favourites = next);
    try {
      await _prefs?.setStringList(favouritesKey, next.toList()..sort());
    } catch (_) {
      // Keep the in-memory set when the write fails.
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(context.p4('names.title'))),
      body: NoorPage(
        scrollable: true,
        maxWidth: 720,
        child: FutureBuilder<BabyNamesContent>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return SoftCard(
                child: TextButton.icon(
                  onPressed: () => setState(() => _future = _library.load()),
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(context.strings.t('worship.retry')),
                ),
              );
            }
            final content = snapshot.data;
            if (content == null) return const Center(child: CircularProgressIndicator());
            final visible = filterBabyNames(
              content.names,
              query: _query,
              gender: _gender,
              favouritesOnly: _favouritesOnly,
              favourites: _favourites,
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SoftCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      TextField(
                        controller: _search,
                        onChanged: (value) => setState(() => _query = value),
                        decoration: InputDecoration(
                          hintText: context.p4('names.search'),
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
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: <Widget>[
                          ChoiceChip(
                            label: Text(context.p4('names.all')),
                            selected: _gender == 'all' && !_favouritesOnly,
                            onSelected: (_) => setState(() {
                              _gender = 'all';
                              _favouritesOnly = false;
                            }),
                          ),
                          ChoiceChip(
                            label: Text(context.p4('names.boys')),
                            selected: _gender == 'male',
                            onSelected: (_) => setState(() => _gender = 'male'),
                          ),
                          ChoiceChip(
                            label: Text(context.p4('names.girls')),
                            selected: _gender == 'female',
                            onSelected: (_) => setState(() => _gender = 'female'),
                          ),
                          FilterChip(
                            avatar: Icon(
                              _favouritesOnly ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                              size: 16,
                            ),
                            label: Text('${context.p4('names.favourites')} (${_favourites.length})'),
                            selected: _favouritesOnly,
                            onSelected: (value) => setState(() => _favouritesOnly = value),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (visible.isEmpty)
                  SoftCard(
                    child: Text(
                      context.p4('names.empty'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                  )
                else
                  for (final name in visible) ...<Widget>[
                    _NameCard(
                      name: name,
                      favourite: _favourites.contains(name.name),
                      onFavourite: () => _toggleFavourite(name),
                    ),
                    const SizedBox(height: 8),
                  ],
                const SizedBox(height: 6),
                _Attribution(content: content),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _NameCard extends StatelessWidget {
  const _NameCard({required this.name, required this.favourite, required this.onFavourite});

  final BabyName name;
  final bool favourite;
  final VoidCallback onFavourite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: noor.gold.withValues(alpha: 0.14),
            ),
            child: Center(
              child: Text(
                name.name.isEmpty ? '' : name.name.substring(0, 1).toUpperCase(),
                style: theme.textTheme.titleMedium,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        name.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    if (name.arabic.isNotEmpty) ...<Widget>[
                      const SizedBox(width: 8),
                      Text(
                        name.arabic,
                        style: const TextStyle(fontFamily: NoorFonts.arabicHeading, fontSize: 18),
                      ),
                    ],
                  ],
                ),
                if (name.meaning.isNotEmpty)
                  Text(
                    name.meaning,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                if (name.gender.isNotEmpty)
                  Text(
                    context.p4(name.isMale ? 'names.boy' : name.isFemale ? 'names.girl' : 'names.all'),
                    style: theme.textTheme.labelSmall,
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: context.p4(favourite ? 'names.unfavourite' : 'names.favourite'),
            onPressed: onFavourite,
            icon: Icon(
              favourite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: favourite ? noor.goldInk : theme.colorScheme.outline,
            ),
          ),
        ],
      ),
    );
  }
}

class _Attribution extends StatelessWidget {
  const _Attribution({required this.content});

  final BabyNamesContent content;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (content.source.isEmpty && content.license.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (content.source.isNotEmpty)
            Text(content.source, style: theme.textTheme.labelSmall),
          if (content.license.isNotEmpty)
            Text(content.license, style: theme.textTheme.labelSmall),
          if (content.note.isNotEmpty)
            Text(content.note, style: theme.textTheme.labelSmall),
        ],
      ),
    );
  }
}
