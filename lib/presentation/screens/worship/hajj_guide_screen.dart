import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/worship_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../widgets/noor_ornaments.dart';

/// Step-by-step Hajj and Umrah guide loaded from the bundled seed asset.
///
/// Checklists are persisted locally under their own key so the shared worship
/// settings stay untouched.
class HajjGuideScreen extends StatefulWidget {
  const HajjGuideScreen({super.key});

  @override
  State<HajjGuideScreen> createState() => _HajjGuideScreenState();
}

class _HajjGuideScreenState extends State<HajjGuideScreen> {
  static const String assetPath = 'assets/seed/hajj_umrah_guide.json';
  static const String checksKey = 'noor_worship_hajj_checks';

  SharedPreferences? _prefs;
  final Set<String> _checked = <String>{};
  late Future<_HajjGuide> _future;

  @override
  void initState() {
    super.initState();
    _future = _loadGuide();
    _loadChecks();
  }

  Future<_HajjGuide> _loadGuide() async {
    final data = await rootBundle.load(assetPath);
    final decoded = jsonDecode(utf8.decode(Uint8List.sublistView(data)));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('The Hajj guide is not a JSON object');
    }
    return _HajjGuide.fromJson(decoded);
  }

  Future<void> _loadChecks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(checksKey) ?? const <String>[];
      if (!mounted) return;
      setState(() {
        _prefs = prefs;
        _checked
          ..clear()
          ..addAll(saved);
      });
    } catch (_) {
      // Checklists stay in memory when storage is unavailable.
    }
  }

  Future<void> _toggle(String key) async {
    setState(() {
      if (!_checked.remove(key)) _checked.add(key);
    });
    try {
      final keys = _checked.toList()..sort();
      await _prefs?.setStringList(checksKey, keys);
    } catch (_) {
      // Keep the in-memory checklist when the write fails.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.worship('worship.hajj.title'))),
      body: FutureBuilder<_HajjGuide>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: SoftCard(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      context.worship('worship.hajj.unavailable'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () => setState(() => _future = _loadGuide()),
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: Text(context.worship('worship.retry')),
                    ),
                  ],
                ),
              ),
            );
          }
          final guide = snapshot.data;
          if (guide == null) return const Center(child: CircularProgressIndicator());
          final strings = context.strings;
          return DefaultTabController(
            length: guide.rites.length,
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                  child: TabBar(
                    tabs: <Widget>[
                      for (final rite in guide.rites) Tab(text: rite.title(urdu: strings.isUrdu)),
                    ],
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    children: <Widget>[
                      for (final rite in guide.rites)
                        _RiteView(
                          rite: rite,
                          checked: _checked,
                          onToggle: _toggle,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ── Data ─────────────────────────────────────────────────────────────────────

class _HajjGuide {
  const _HajjGuide({required this.rites});

  final List<_HajjRite> rites;

  factory _HajjGuide.fromJson(Map<String, dynamic> json) {
    final items = json['rites'];
    return _HajjGuide(
      rites: <_HajjRite>[
        if (items is List)
          for (final item in items)
            if (item is Map<String, dynamic>) _HajjRite.fromJson(item),
      ],
    );
  }
}

class _HajjRite {
  const _HajjRite({
    required this.id,
    required this.titleEn,
    required this.titleUr,
    required this.summaryEn,
    required this.summaryUr,
    required this.steps,
  });

  final String id;
  final String titleEn;
  final String titleUr;
  final String summaryEn;
  final String summaryUr;
  final List<_HajjStep> steps;

  String title({required bool urdu}) => urdu ? titleUr : titleEn;

  String summary({required bool urdu}) => urdu ? summaryUr : summaryEn;

  factory _HajjRite.fromJson(Map<String, dynamic> json) {
    final steps = json['steps'];
    return _HajjRite(
      id: json['id'] as String? ?? '',
      titleEn: _localized(json['title'], 'en'),
      titleUr: _localized(json['title'], 'ur'),
      summaryEn: _localized(json['summary'], 'en'),
      summaryUr: _localized(json['summary'], 'ur'),
      steps: <_HajjStep>[
        if (steps is List)
          for (final step in steps)
            if (step is Map<String, dynamic>) _HajjStep.fromJson(step),
      ],
    );
  }
}

class _HajjStep {
  const _HajjStep({
    required this.id,
    required this.titleEn,
    required this.titleUr,
    required this.summaryEn,
    required this.summaryUr,
    required this.checklist,
    required this.duas,
  });

  final String id;
  final String titleEn;
  final String titleUr;
  final String summaryEn;
  final String summaryUr;
  final List<_GuideText> checklist;
  final List<_GuideDua> duas;

  String title({required bool urdu}) => urdu ? titleUr : titleEn;

  String summary({required bool urdu}) => urdu ? summaryUr : summaryEn;

  factory _HajjStep.fromJson(Map<String, dynamic> json) {
    final checklist = json['checklist'];
    final duas = json['duas'];
    return _HajjStep(
      id: json['id'] as String? ?? '',
      titleEn: _localized(json['title'], 'en'),
      titleUr: _localized(json['title'], 'ur'),
      summaryEn: _localized(json['summary'], 'en'),
      summaryUr: _localized(json['summary'], 'ur'),
      checklist: <_GuideText>[
        if (checklist is List)
          for (final item in checklist)
            if (item is Map<String, dynamic>) _GuideText.fromJson(item),
      ],
      duas: <_GuideDua>[
        if (duas is List)
          for (final dua in duas)
            if (dua is Map<String, dynamic>) _GuideDua.fromJson(dua),
      ],
    );
  }
}

class _GuideText {
  const _GuideText({required this.en, required this.ur});

  final String en;
  final String ur;

  String text({required bool urdu}) => urdu ? ur : en;

  factory _GuideText.fromJson(Map<String, dynamic> json) => _GuideText(
        en: _localized(json, 'en'),
        ur: _localized(json, 'ur'),
      );
}

class _GuideDua {
  const _GuideDua({
    required this.titleEn,
    required this.titleUr,
    required this.arabic,
    required this.transliteration,
    required this.translationEn,
    required this.translationUr,
    required this.source,
  });

  final String titleEn;
  final String titleUr;
  final String arabic;
  final String transliteration;
  final String translationEn;
  final String translationUr;
  final String source;

  String title({required bool urdu}) => urdu ? titleUr : titleEn;

  String translation({required bool urdu}) => urdu ? translationUr : translationEn;

  factory _GuideDua.fromJson(Map<String, dynamic> json) {
    final translation = json['translation'];
    return _GuideDua(
      titleEn: _localized(json['title'], 'en'),
      titleUr: _localized(json['title'], 'ur'),
      arabic: json['arabic'] as String? ?? '',
      transliteration: json['transliteration'] as String? ?? '',
      translationEn: _localized(translation, 'en'),
      translationUr: _localized(translation, 'ur'),
      source: json['source'] as String? ?? '',
    );
  }
}

String _localized(Object? value, String language) {
  if (value is String) return value;
  if (value is Map) {
    final text = value[language];
    if (text != null) return text.toString();
    return value.values.isEmpty ? '' : value.values.first.toString();
  }
  return '';
}

// ── UI ──────────────────────────────────────────────────────────────────────

class _RiteView extends StatelessWidget {
  const _RiteView({required this.rite, required this.checked, required this.onToggle});

  final _HajjRite rite;
  final Set<String> checked;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final strings = context.strings;
    final urdu = strings.isUrdu;
    final total = rite.steps.fold<int>(0, (sum, step) => sum + step.checklist.length);
    final done = rite.steps.fold<int>(
      0,
      (sum, step) =>
          sum + step.checklist.whereIndexed((item, index) => checked.contains(_checkKey(step, index))).length,
    );
    return NoorPage(
      scrollable: true,
      maxWidth: 720,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SoftCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(Icons.info_outline_rounded, size: 18, color: noor.goldInk),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.worship(
                          'worship.hajj.progress',
                          <String, String>{'done': '$done', 'total': '$total'},
                        ),
                        style: theme.textTheme.labelSmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: total == 0 ? 0 : done / total,
                    minHeight: 6,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  ),
                ),
                const SizedBox(height: 10),
                Text(rite.summary(urdu: urdu), style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(height: 12),
          for (var index = 0; index < rite.steps.length; index++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _StepCard(
                step: rite.steps[index],
                number: index + 1,
                checked: checked,
                onToggle: onToggle,
              ),
            ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(Icons.gavel_rounded, size: 15, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.worship('worship.hajj.disclaimer'),
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

String _checkKey(_HajjStep step, int index) => '${step.id}#$index';

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.step,
    required this.number,
    required this.checked,
    required this.onToggle,
  });

  final _HajjStep step;
  final int number;
  final Set<String> checked;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final urdu = context.strings.isUrdu;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: noor.gold.withValues(alpha: 0.16),
                ),
                child: Center(
                  child: Text(
                    '$number',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: noor.goldInk,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(step.title(urdu: urdu), style: theme.textTheme.titleSmall),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(step.summary(urdu: urdu), style: theme.textTheme.bodySmall),
          if (step.checklist.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Text(context.worship('worship.hajj.checklist'), style: theme.textTheme.labelSmall),
            for (var index = 0; index < step.checklist.length; index++)
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                controlAffinity: ListTileControlAffinity.leading,
                value: checked.contains(_checkKey(step, index)),
                onChanged: (_) => onToggle(_checkKey(step, index)),
                title: Text(
                  step.checklist[index].text(urdu: urdu),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
          ],
          if (step.duas.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Text(context.worship('worship.hajj.duas'), style: theme.textTheme.labelSmall),
            for (final dua in step.duas) _DuaCard(dua: dua),
          ],
        ],
      ),
    );
  }
}

class _DuaCard extends StatelessWidget {
  const _DuaCard({required this.dua});

  final _GuideDua dua;

  Future<void> _copy(BuildContext context) async {
    final urdu = context.strings.isUrdu;
    await Clipboard.setData(
      ClipboardData(
        text: '${dua.arabic}\n\n${dua.transliteration}\n\n${dua.translation(urdu: urdu)}\n\n${dua.source}',
      ),
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.worship('worship.hajj.copied'))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final urdu = context.strings.isUrdu;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: noor.isDark ? 0.22 : 0.3),
        borderRadius: BorderRadius.circular(NoorRadii.small + 4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(dua.title(urdu: urdu), style: theme.textTheme.titleSmall),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: context.worship('worship.hajj.copy'),
                icon: const Icon(Icons.copy_rounded, size: 17),
                onPressed: () => _copy(context),
              ),
            ],
          ),
          Directionality(
            textDirection: TextDirection.rtl,
            child: Text(
              dua.arabic,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontFamily: NoorFonts.quran,
                fontFamilyFallback: const <String>[NoorFonts.quranFallback],
                fontSize: 22,
                height: 2,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          if (dua.transliteration.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              dua.transliteration,
              style: theme.textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic),
            ),
          ],
          const SizedBox(height: 6),
          Text(dua.translation(urdu: false), style: theme.textTheme.bodySmall),
          if (dua.translationUr.isNotEmpty && dua.translationUr != dua.translationEn) ...<Widget>[
            const SizedBox(height: 4),
            Directionality(
              textDirection: TextDirection.rtl,
              child: Text(
                dua.translationUr,
                textAlign: TextAlign.start,
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Icon(Icons.menu_book_outlined, size: 13, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 4),
              Expanded(
                child: Text(dua.source, style: theme.textTheme.labelSmall),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

extension _IndexedWhere<T> on Iterable<T> {
  Iterable<T> whereIndexed(bool Function(T item, int index) test) sync* {
    var index = 0;
    for (final item in this) {
      if (test(item, index)) yield item;
      index++;
    }
  }
}
