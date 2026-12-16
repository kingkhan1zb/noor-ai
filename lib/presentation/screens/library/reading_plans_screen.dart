import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/l10n/library_strings.dart';
import '../../../core/l10n/noor_l10n.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../data/models/quran_models.dart';
import '../../../state/study_controller.dart';
import '../../widgets/noor_ornaments.dart';
import 'tafsir_screen.dart';

/// A short string that ships in English and Urdu.
class PlanText {
  const PlanText({required this.en, required this.ur});

  final String en;
  final String ur;

  /// Urdu when the interface is Urdu and a translation exists, else English.
  String resolve(bool urdu) => urdu && ur.isNotEmpty ? ur : en;

  factory PlanText.fromJson(Map<String, dynamic> json) => PlanText(
        en: json['en'] as String? ?? '',
        ur: json['ur'] as String? ?? '',
      );
}

/// One verse of a plan: a `surah:ayah` reference plus a one-line reflection.
class ReadingPlanVerse {
  const ReadingPlanVerse({required this.reference, required this.reflection});

  final String reference;
  final PlanText reflection;

  int get surahNumber => int.tryParse(reference.split(':').first) ?? 0;

  int get ayahNumber {
    final parts = reference.split(':');
    return parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
  }

  factory ReadingPlanVerse.fromJson(Map<String, dynamic> json) => ReadingPlanVerse(
        reference: json['ref'] as String? ?? '',
        reflection: PlanText.fromJson(
          Map<String, dynamic>.from(json['reflection'] as Map? ?? const <String, dynamic>{}),
        ),
      );
}

/// A thematic reading plan: a title, a subtitle and an ordered verse list.
class ReadingPlan {
  const ReadingPlan({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.verses,
  });

  final String id;
  final PlanText title;
  final PlanText subtitle;
  final List<ReadingPlanVerse> verses;

  factory ReadingPlan.fromJson(Map<String, dynamic> json) => ReadingPlan(
        id: json['id'] as String? ?? '',
        title: PlanText.fromJson(
          Map<String, dynamic>.from(json['title'] as Map? ?? const <String, dynamic>{}),
        ),
        subtitle: PlanText.fromJson(
          Map<String, dynamic>.from(json['subtitle'] as Map? ?? const <String, dynamic>{}),
        ),
        verses: (json['verses'] as List<dynamic>? ?? const <dynamic>[])
            .map((item) => ReadingPlanVerse.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList(growable: false),
      );
}

/// Loads the bundled reading plan seed once per instance.
class ReadingPlansLibrary {
  const ReadingPlansLibrary([this._bundle]);

  static const String assetPath = 'assets/seed/reading_plans.json';

  final AssetBundle? _bundle;

  Future<List<ReadingPlan>> load() async {
    final bundle = _bundle ?? rootBundle;
    final data = await bundle.load(assetPath);
    final decoded =
        jsonDecode(utf8.decode(Uint8List.sublistView(data))) as Map<String, dynamic>;
    return (decoded['plans'] as List<dynamic>? ?? const <dynamic>[])
        .map((item) => ReadingPlan.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList(growable: false);
  }
}

/// Read-verse progress for every plan, persisted in [SharedPreferences].
///
/// Each plan keeps its own string list of `surah:ayah` references, so a plan
/// can be re-read later without touching the others.
class ReadingPlanProgress {
  ReadingPlanProgress(this._prefs);

  final SharedPreferences _prefs;

  static Future<ReadingPlanProgress> open() async =>
      ReadingPlanProgress(await SharedPreferences.getInstance());

  static String keyFor(String planId) => 'noor_reading_plan_$planId';

  Set<String> readVerses(String planId) =>
      (_prefs.getStringList(keyFor(planId)) ?? const <String>[]).toSet();

  /// Number of references in [plan] that are marked read.
  int readCount(ReadingPlan plan) {
    final read = readVerses(plan.id);
    return plan.verses.where((verse) => read.contains(verse.reference)).length;
  }

  Future<void> setRead(String planId, String reference, {required bool read}) async {
    final current = readVerses(planId);
    if (read) {
      current.add(reference);
    } else {
      current.remove(reference);
    }
    final sorted = current.toList()..sort();
    await _prefs.setStringList(keyFor(planId), sorted);
  }
}

/// Themed reading plans with per-plan progress. Opens [ReadingPlanDetailScreen].
class ReadingPlansScreen extends StatefulWidget {
  const ReadingPlansScreen({super.key});

  @override
  State<ReadingPlansScreen> createState() => _ReadingPlansScreenState();
}

class _ReadingPlansScreenState extends State<ReadingPlansScreen> {
  List<ReadingPlan>? _plans;
  ReadingPlanProgress? _progress;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final plans = await const ReadingPlansLibrary().load();
      final progress = await ReadingPlanProgress.open();
      if (!mounted) return;
      setState(() {
        _plans = plans;
        _progress = progress;
      });
    } on Object {
      if (!mounted) return;
      setState(() => _error = true);
    }
  }

  void _retry() {
    setState(() {
      _error = false;
      _plans = null;
    });
    _load();
  }

  Future<void> _openPlan(ReadingPlan plan) async {
    final progress = _progress;
    if (progress == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReadingPlanDetailScreen(plan: plan, progress: progress),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plans = _plans;
    return Scaffold(
      appBar: AppBar(title: Text(context.strings.library('library.readingPlans.title'))),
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
                  Icon(Icons.explore_outlined, size: 19, color: NoorTheme.of(context).goldInk),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      context.strings.library('library.readingPlans.subtitle'),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_error)
              _PlansError(onRetry: _retry)
            else if (plans == null)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (plans.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  context.strings.library('library.readingPlans.unavailable'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
              )
            else
              for (var i = 0; i < plans.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _PlanCard(
                    plan: plans[i],
                    glyph: _planGlyphs[i % _planGlyphs.length],
                    read: _progress?.readCount(plans[i]) ?? 0,
                    onOpen: () => _openPlan(plans[i]),
                  ),
                ),
          ],
        ),
      ),
    );
  }

  static const List<NoorGlyph> _planGlyphs = <NoorGlyph>[
    NoorGlyph.lantern,
    NoorGlyph.star8,
    NoorGlyph.medallion,
    NoorGlyph.hifz,
    NoorGlyph.noor,
    NoorGlyph.book,
    NoorGlyph.beads,
  ];
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.glyph,
    required this.read,
    required this.onOpen,
  });

  final ReadingPlan plan;
  final NoorGlyph glyph;
  final int read;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final urdu = context.strings.isUrdu;
    final total = plan.verses.length;
    final value = total == 0 ? 0.0 : read / total;
    final complete = total > 0 && read >= total;
    return SoftCard(
      onTap: onOpen,
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: theme.colorScheme.primaryContainer
                      .withValues(alpha: noor.isDark ? 0.5 : 0.8),
                ),
                child: Center(
                  child: NoorIcon(
                    glyph,
                    size: 20,
                    color: noor.isDark ? noor.accent : NoorColors.emeraldDeep,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      plan.title.resolve(urdu),
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      plan.subtitle.resolve(urdu),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              NoorProgressRing(
                value: value,
                size: 40,
                strokeWidth: 4,
                color: complete ? noor.accent : noor.gold,
                semanticLabel: context.strings.library(
                  'library.readingPlans.progress',
                  <String, Object>{'read': read, 'total': total},
                ),
                child: Text(
                  '$read/$total',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(NoorRadii.pill),
            child: LinearProgressIndicator(value: value, minHeight: 6),
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  complete
                      ? context.strings.library('library.readingPlans.complete')
                      : context.strings.library(
                          'library.readingPlans.progress',
                          <String, Object>{'read': read, 'total': total},
                        ),
                  style: theme.textTheme.labelSmall,
                ),
              ),
              Text(
                context.strings.library(
                  'library.readingPlans.versesCount',
                  <String, Object>{'count': total},
                ),
                style: theme.textTheme.labelSmall,
              ),
              Icon(
                Directionality.of(context) == TextDirection.rtl
                    ? Icons.chevron_left_rounded
                    : Icons.chevron_right_rounded,
                size: 20,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PlansError extends StatelessWidget {
  const _PlansError({required this.onRetry});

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
              context.strings.library('library.readingPlans.unavailable'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(context.strings.library('library.readingPlans.retry')),
            ),
          ],
        ),
      ),
    );
  }
}

/// One plan, one verse at a time, with mark-as-read and next-verse flow.
class ReadingPlanDetailScreen extends StatefulWidget {
  const ReadingPlanDetailScreen({
    super.key,
    required this.plan,
    required this.progress,
  });

  final ReadingPlan plan;
  final ReadingPlanProgress progress;

  @override
  State<ReadingPlanDetailScreen> createState() => _ReadingPlanDetailScreenState();
}

class _ReadingPlanDetailScreenState extends State<ReadingPlanDetailScreen> {
  late Set<String> _read;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _read = widget.progress.readVerses(widget.plan.id);
    _index = _firstUnreadIndex();
    final study = context.read<StudyController>();
    if (!study.quranLoaded) {
      study.loadQuran().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  int _firstUnreadIndex() {
    for (var i = 0; i < widget.plan.verses.length; i++) {
      if (!_read.contains(widget.plan.verses[i].reference)) return i;
    }
    return widget.plan.verses.isEmpty ? 0 : widget.plan.verses.length - 1;
  }

  void _go(int delta) {
    final next = (_index + delta).clamp(0, widget.plan.verses.length - 1);
    if (next == _index) return;
    setState(() => _index = next);
  }

  Future<void> _toggleRead() async {
    if (widget.plan.verses.isEmpty) return;
    final current = widget.plan.verses[_index];
    final wasRead = _read.contains(current.reference);
    await widget.progress.setRead(widget.plan.id, current.reference, read: !wasRead);
    if (!mounted) return;
    setState(() {
      if (wasRead) {
        _read.remove(current.reference);
      } else {
        _read.add(current.reference);
        // Next-verse flow: after marking read, move on to the next verse.
        if (_index < widget.plan.verses.length - 1) _index++;
      }
    });
  }

  Verse? _verseFor(ReadingPlanVerse planVerse) {
    final study = context.read<StudyController>();
    final verses = study.quran.versesForSurah(planVerse.surahNumber);
    return verses.where((verse) => verse.numberInSurah == planVerse.ayahNumber).firstOrNull;
  }

  String? _surahName(int surahNumber, bool urdu) {
    final surahs = context.read<StudyController>().quran.surahs;
    final surah = surahs.where((item) => item.number == surahNumber).firstOrNull;
    if (surah == null) return null;
    return urdu ? surah.arabicName : surah.englishName;
  }

  void _openTafsir(ReadingPlanVerse planVerse) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TafsirScreen(
          surahNumber: planVerse.surahNumber,
          verseNumber: planVerse.ayahNumber,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final urdu = context.strings.isUrdu;
    final plan = widget.plan;
    final total = plan.verses.length;
    final readCount = plan.verses.where((verse) => _read.contains(verse.reference)).length;
    final progressValue = total == 0 ? 0.0 : readCount / total;
    final atEnd = total > 0 && _index == total - 1;
    final current = total == 0 ? null : plan.verses[_index];
    final verse = current == null ? null : _verseFor(current);
    final isRead = current != null && _read.contains(current.reference);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final previousIcon = rtl ? Icons.chevron_right_rounded : Icons.chevron_left_rounded;
    final nextIcon = rtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded;

    return Scaffold(
      appBar: AppBar(title: Text(plan.title.resolve(urdu))),
      body: NoorPage(
        scrollable: true,
        maxWidth: 640,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SoftCard(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 14),
              child: Row(
                children: <Widget>[
                  NoorProgressRing(
                    value: progressValue,
                    size: 48,
                    strokeWidth: 5,
                    color: readCount >= total && total > 0 ? noor.accent : noor.gold,
                    semanticLabel: context.strings.library(
                      'library.readingPlans.progress',
                      <String, Object>{'read': readCount, 'total': total},
                    ),
                    child: Text(
                      '$readCount/$total',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(plan.subtitle.resolve(urdu), style: theme.textTheme.bodySmall),
                        const SizedBox(height: 5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(NoorRadii.pill),
                          child: LinearProgressIndicator(value: progressValue, minHeight: 6),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          context.strings.library(
                            'library.readingPlans.progress',
                            <String, Object>{'read': readCount, 'total': total},
                          ),
                          style: theme.textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (total > 0) ...<Widget>[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (var i = 0; i < total; i++)
                    _VerseDot(
                      number: i + 1,
                      selected: i == _index,
                      read: _read.contains(plan.verses[i].reference),
                      onTap: () => setState(() => _index = i),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              _VerseCard(
                planVerse: current!,
                verse: verse,
                surahName: _surahName(current.surahNumber, urdu),
                urdu: urdu,
                isRead: isRead,
                onTafsir: () => _openTafsir(current),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  IconButton(
                    onPressed: _index == 0 ? null : () => _go(-1),
                    tooltip: context.strings.library('library.readingPlans.previous'),
                    icon: Icon(previousIcon),
                  ),
                  Expanded(
                    child: Text(
                      context.strings.library(
                        'library.readingPlans.verseOf',
                        <String, Object>{'index': _index + 1, 'total': total},
                      ),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelMedium,
                    ),
                  ),
                  IconButton(
                    onPressed: atEnd ? null : () => _go(1),
                    tooltip: context.strings.library('library.readingPlans.next'),
                    icon: Icon(nextIcon),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              isRead
                  ? OutlinedButton.icon(
                      onPressed: _toggleRead,
                      icon: const Icon(Icons.undo_rounded, size: 18),
                      label: Text(context.strings.library('library.readingPlans.markUnread')),
                    )
                  : FilledButton.icon(
                      onPressed: _toggleRead,
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: Text(context.strings.library('library.readingPlans.markRead')),
                    ),
              if (atEnd && readCount >= total) ...<Widget>[
                const SizedBox(height: 16),
                SoftCard(
                  borderColor: noor.gold.withValues(alpha: 0.5),
                  child: Row(
                    children: <Widget>[
                      NoorIcon(NoorGlyph.star8, size: 22, color: noor.goldInk),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              context.strings.library('library.readingPlans.finished'),
                              style: theme.textTheme.titleSmall,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              context.strings.library('library.readingPlans.finishedHint'),
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ] else
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  context.strings.library('library.readingPlans.unavailable'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _VerseDot extends StatelessWidget {
  const _VerseDot({
    required this.number,
    required this.selected,
    required this.read,
    required this.onTap,
  });

  final int number;
  final bool selected;
  final bool read;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final background = selected
        ? noor.gold.withValues(alpha: 0.22)
        : read
            ? noor.accent.withValues(alpha: 0.16)
            : theme.colorScheme.surfaceContainerHigh;
    final border = selected
        ? noor.gold
        : read
            ? noor.accent.withValues(alpha: 0.65)
            : theme.colorScheme.outline.withValues(alpha: 0.6);
    return Semantics(
      button: true,
      label: '$number',
      child: InkWell(
        borderRadius: BorderRadius.circular(NoorRadii.small),
        onTap: onTap,
        child: Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(NoorRadii.small),
            border: Border.all(color: border),
          ),
          child: Text(
            '$number',
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

class _VerseCard extends StatelessWidget {
  const _VerseCard({
    required this.planVerse,
    required this.verse,
    required this.surahName,
    required this.urdu,
    required this.isRead,
    required this.onTafsir,
  });

  final ReadingPlanVerse planVerse;
  final Verse? verse;
  final String? surahName;
  final bool urdu;
  final bool isRead;
  final VoidCallback onTafsir;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final current = verse;
    return SoftCard(
      padding: const EdgeInsetsDirectional.fromSTEB(18, 16, 18, 8),
      borderColor: isRead ? noor.accent.withValues(alpha: 0.45) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              AyahMedallion(number: planVerse.ayahNumber, size: 28),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  surahName ?? '${planVerse.surahNumber}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              NoorBadge(label: planVerse.reference, glyph: NoorGlyph.star8, tint: noor.goldInk),
              if (isRead) ...<Widget>[
                const SizedBox(width: 6),
                Icon(Icons.check_circle_rounded, size: 17, color: noor.accent),
              ],
            ],
          ),
          const SizedBox(height: 12),
          if (current == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                context.strings.library('library.readingPlans.verseUnavailable'),
                style: theme.textTheme.bodyMedium,
              ),
            )
          else ...<Widget>[
            Directionality(
              textDirection: TextDirection.rtl,
              child: Text(
                current.arabic,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontFamily: NoorFonts.quran,
                  fontFamilyFallback: const <String>[NoorFonts.quranFallback],
                  fontSize: 25,
                  height: 2.0,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(current.translation, style: theme.textTheme.bodyMedium),
          ],
          const SizedBox(height: 12),
          Divider(color: theme.colorScheme.outlineVariant),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              NoorIcon(NoorGlyph.noor, size: 16, color: noor.goldInk),
              const SizedBox(width: 6),
              Text(
                context.strings.library('library.readingPlans.reflection'),
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: noor.goldInk,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            planVerse.reflection.resolve(urdu),
            textAlign: urdu ? TextAlign.right : TextAlign.start,
            style: theme.textTheme.bodyMedium?.copyWith(
              height: urdu ? 1.8 : 1.5,
              fontFamilyFallback: urdu ? const <String>[NoorFonts.quranFallback] : null,
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              onPressed: onTafsir,
              icon: const Icon(Icons.menu_book_rounded, size: 16),
              label: Text(context.strings.library('library.readingPlans.tafsir')),
            ),
          ),
        ],
      ),
    );
  }
}
