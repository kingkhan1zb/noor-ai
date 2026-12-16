import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/l10n/home_strings.dart';
import '../../core/l10n/noor_l10n.dart';
import '../../core/prayer/duas.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/noor_icons.dart';
import '../screens/library/hadith_detail_screen.dart';
import '../screens/library/hadith_screen.dart';
import '../screens/worship/duas_screen.dart';
import 'noor_ornaments.dart';

/// 0-based day of the year, used for the deterministic daily picks.
int _dayOfYear(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day).difference(DateTime.utc(date.year)).inDays;

/// The hadith and dua of the day, picked deterministically from the bundled
/// libraries by day of year: the same pick for every rebuild, device and
/// restart, changing once a day.
class DailyContentCards extends StatelessWidget {
  const DailyContentCards({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        HadithOfDayCard(),
        SizedBox(height: 12),
        DuaOfDayCard(),
      ],
    );
  }
}

/// A compact hadith teaser that opens the full narration.
class HadithOfDayCard extends StatefulWidget {
  const HadithOfDayCard({super.key});

  @override
  State<HadithOfDayCard> createState() => _HadithOfDayCardState();
}

class _HadithOfDayCardState extends State<HadithOfDayCard> {
  HadithEntry? _entry;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final all = await const HadithLibrary().load();
      if (all.isEmpty) {
        if (mounted) setState(() => _failed = true);
        return;
      }
      final entry = all[_dayOfYear(DateTime.now()) % all.length];
      if (mounted) setState(() => _entry = entry);
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _open(HadithEntry entry) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => HadithDetailScreen(hadith: entry)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final entry = _entry;
    if (_failed) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 13, 12, 8),
      onTap: entry == null ? null : () => _open(entry),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              NoorIcon(NoorGlyph.book, size: 17, color: noor.goldInk),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.strings.home('home.hadithOfDay'),
                  style: theme.textTheme.titleSmall,
                ),
              ),
              if (entry?.grade != null)
                NoorBadge(
                  label: hadithGradeLabel(context, entry!),
                  glyph: NoorGlyph.medallion,
                  tint: noor.accent,
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (entry == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else ...<Widget>[
            Text(
              entry.reference,
              style: theme.textTheme.labelSmall?.copyWith(color: noor.goldInk),
            ),
            const SizedBox(height: 4),
            Text(
              entry.text,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: () => _open(entry),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                label: Text(context.strings.home('home.open')),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A compact dua teaser with its Arabic text; opens the full dua.
class DuaOfDayCard extends StatefulWidget {
  const DuaOfDayCard({super.key});

  @override
  State<DuaOfDayCard> createState() => _DuaOfDayCardState();
}

class _DuaOfDayCardState extends State<DuaOfDayCard> {
  static const String _favouritesKey = 'duas.favourites';

  Dua? _dua;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final all = await DuaLibrary().load();
      if (all.isEmpty) {
        if (mounted) setState(() => _failed = true);
        return;
      }
      final dua = all[_dayOfYear(DateTime.now()) % all.length];
      if (mounted) setState(() => _dua = dua);
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _toggleFavourite(String id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = (prefs.getStringList(_favouritesKey) ?? const <String>[]).toSet();
      if (!saved.remove(id)) saved.add(id);
      await prefs.setStringList(_favouritesKey, saved.toList()..sort());
    } on Object {
      // Favourites are a nicety; a storage failure must not break the card.
    }
  }

  Future<void> _open(Dua dua) async {
    var favourite = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      favourite = (prefs.getStringList(_favouritesKey) ?? const <String>[]).contains(dua.id);
    } on Object {
      favourite = false;
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DuaDetailScreen(
          dua: dua,
          isFavourite: favourite,
          onToggleFavourite: () => unawaited(_toggleFavourite(dua.id)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dua = _dua;
    if (_failed) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final urdu = context.strings.isUrdu;
    return SoftCard(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 13, 12, 8),
      onTap: dua == null ? null : () => unawaited(_open(dua)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              NoorIcon(NoorGlyph.star8, size: 17, color: noor.goldInk),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.strings.home('home.duaOfDay'),
                  style: theme.textTheme.titleSmall,
                ),
              ),
              if (dua != null)
                NoorBadge(
                  label: dua.fromQuran
                      ? context.strings.home('home.quranLabel')
                      : dua.source.split('·').last.trim(),
                  glyph: dua.fromQuran ? NoorGlyph.book : NoorGlyph.star8,
                  tint: noor.goldInk,
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (dua == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else ...<Widget>[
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
                  fontSize: 18,
                  height: 1.9,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              dua.translation(urdu: urdu),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: () => _open(dua),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                label: Text(context.strings.home('home.open')),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
