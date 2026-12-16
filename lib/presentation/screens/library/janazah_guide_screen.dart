import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/l10n/library_strings.dart';
import '../../../core/l10n/noor_l10n.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../widgets/noor_ornaments.dart';

/// One supplication in the Janazah guide. Qur'anic duas carry [surah] and
/// [ayah]; Sunnah duas carry a hadith [reference].
class JanazahDua {
  const JanazahDua({
    required this.id,
    required this.titleEn,
    required this.titleUr,
    required this.arabic,
    required this.translationEn,
    required this.translationUr,
    required this.reference,
    required this.kind,
    this.surah,
    this.ayah,
  });

  final String id;
  final String titleEn;
  final String titleUr;
  final String arabic;
  final String translationEn;
  final String translationUr;
  final String reference;

  /// `quran` or `sunnah`.
  final String kind;
  final int? surah;
  final int? ayah;

  String title(bool urdu) => urdu ? titleUr : titleEn;
  String translation(bool urdu) => urdu ? translationUr : translationEn;

  factory JanazahDua.fromJson(Map<String, dynamic> json) {
    final title = Map<String, dynamic>.from(json['title'] as Map);
    final translation = Map<String, dynamic>.from(json['translation'] as Map);
    final quran = json['quran'] == null
        ? null
        : Map<String, dynamic>.from(json['quran'] as Map);
    return JanazahDua(
      id: json['id'] as String,
      titleEn: title['en'] as String? ?? '',
      titleUr: title['ur'] as String? ?? '',
      arabic: json['arabic'] as String? ?? '',
      translationEn: translation['en'] as String? ?? '',
      translationUr: translation['ur'] as String? ?? '',
      reference: json['reference'] as String? ?? '',
      kind: json['kind'] as String? ?? 'sunnah',
      surah: (quran?['surah'] as num?)?.toInt(),
      ayah: (quran?['ayah'] as num?)?.toInt(),
    );
  }
}

/// One step of the guide, with an optional checklist item and duas.
class JanazahStep {
  const JanazahStep({
    required this.id,
    required this.titleEn,
    required this.titleUr,
    required this.bodyEn,
    required this.bodyUr,
    required this.duas,
    this.checklistEn,
    this.checklistUr,
  });

  final String id;
  final String titleEn;
  final String titleUr;
  final String bodyEn;
  final String bodyUr;
  final String? checklistEn;
  final String? checklistUr;
  final List<JanazahDua> duas;

  String title(bool urdu) => urdu ? titleUr : titleEn;
  String body(bool urdu) => urdu ? bodyUr : bodyEn;
  String? checklist(bool urdu) => urdu ? checklistUr : checklistEn;

  factory JanazahStep.fromJson(Map<String, dynamic> json) {
    final title = Map<String, dynamic>.from(json['title'] as Map);
    final body = Map<String, dynamic>.from(json['body'] as Map);
    final checklist = json['checklist'] == null
        ? null
        : Map<String, dynamic>.from(json['checklist'] as Map);
    return JanazahStep(
      id: json['id'] as String,
      titleEn: title['en'] as String? ?? '',
      titleUr: title['ur'] as String? ?? '',
      bodyEn: body['en'] as String? ?? '',
      bodyUr: body['ur'] as String? ?? '',
      checklistEn: checklist?['en'] as String?,
      checklistUr: checklist?['ur'] as String?,
      duas: (json['duas'] as List<dynamic>? ?? const <dynamic>[])
          .map((item) => JanazahDua.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList(growable: false),
    );
  }
}

/// A themed group of Janazah steps.
class JanazahSection {
  const JanazahSection({
    required this.id,
    required this.titleEn,
    required this.titleUr,
    required this.steps,
  });

  final String id;
  final String titleEn;
  final String titleUr;
  final List<JanazahStep> steps;

  String title(bool urdu) => urdu ? titleUr : titleEn;

  factory JanazahSection.fromJson(Map<String, dynamic> json) {
    final title = Map<String, dynamic>.from(json['title'] as Map);
    return JanazahSection(
      id: json['id'] as String,
      titleEn: title['en'] as String? ?? '',
      titleUr: title['ur'] as String? ?? '',
      steps: (json['steps'] as List<dynamic>? ?? const <dynamic>[])
          .map((item) => JanazahStep.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList(growable: false),
    );
  }
}

/// Loads the bundled Janazah guide.
class JanazahLibrary {
  const JanazahLibrary([this._bundle]);

  static const String assetPath = 'assets/seed/janazah_guide.json';

  final AssetBundle? _bundle;

  Future<List<JanazahSection>> load() async {
    final bundle = _bundle ?? rootBundle;
    final data = await bundle.load(assetPath);
    final decoded = jsonDecode(utf8.decode(Uint8List.sublistView(data))) as Map<String, dynamic>;
    return (decoded['sections'] as List<dynamic>)
        .map((item) => JanazahSection.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList(growable: false);
  }
}

/// Step-by-step Janazah guide with a persisted checklist and copyable duas.
class JanazahGuideScreen extends StatefulWidget {
  const JanazahGuideScreen({super.key});

  @override
  State<JanazahGuideScreen> createState() => _JanazahGuideScreenState();
}

class _JanazahGuideScreenState extends State<JanazahGuideScreen> {
  static const String _doneKey = 'noor_janazah_done';

  late Future<List<JanazahSection>> _future;
  late Future<SharedPreferences> _prefs;
  Set<String> _done = <String>{};

  @override
  void initState() {
    super.initState();
    _future = const JanazahLibrary().load();
    _prefs = SharedPreferences.getInstance();
    _restoreDone();
  }

  Future<void> _restoreDone() async {
    final prefs = await _prefs;
    final saved = prefs.getStringList(_doneKey) ?? const <String>[];
    if (!mounted) return;
    setState(() => _done = saved.toSet());
  }

  Future<void> _toggle(String id, bool value) async {
    setState(() {
      if (value) {
        _done.add(id);
      } else {
        _done.remove(id);
      }
    });
    final prefs = await _prefs;
    await prefs.setStringList(_doneKey, _done.toList()..sort());
  }

  Future<void> _reset() async {
    setState(() => _done = <String>{});
    final prefs = await _prefs;
    await prefs.remove(_doneKey);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.strings.library('library.janazah.resetDone'))),
    );
  }

  Future<void> _copyDua(BuildContext context, JanazahDua dua, bool urdu) async {
    final buffer = StringBuffer(dua.arabic)
      ..write('\n\n')
      ..write(dua.translation(urdu))
      ..write('\n(')
      ..write(dua.reference)
      ..write(')');
    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.strings.library('library.janazah.copied'))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final urdu = context.strings.isUrdu;
    return Scaffold(
      appBar: AppBar(title: Text(context.strings.library('library.janazah.title'))),
      body: NoorPage(
        scrollable: true,
        maxWidth: 720,
        child: FutureBuilder<List<JanazahSection>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _GuideError(
                message: context.strings.library('library.janazah.unavailable'),
                onRetry: () => setState(() => _future = const JanazahLibrary().load()),
              );
            }
            final sections = snapshot.data;
            if (sections == null) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final steps = <JanazahStep>[
              for (final section in sections) ...section.steps,
            ];
            final checkable = steps.where((step) => step.checklist(urdu) != null).toList();
            final completed = checkable.where((step) => _done.contains(step.id)).length;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SoftCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          NoorIcon(NoorGlyph.lantern, size: 22, color: noor.goldInk),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  context.strings.library('library.janazah.title'),
                                  style: theme.textTheme.titleMedium,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  context.strings.library('library.janazah.subtitle'),
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 10),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(NoorRadii.small),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Icon(
                              Icons.info_outline_rounded,
                              size: 18,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    context.strings.library('library.janazah.disclaimerTitle'),
                                    style: theme.textTheme.labelLarge,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    context.strings.library('library.janazah.disclaimer'),
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SoftCard(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              context.strings.library(
                                'library.janazah.progress',
                                <String, Object>{
                                  'done': completed,
                                  'total': checkable.length,
                                },
                              ),
                              style: theme.textTheme.labelLarge,
                            ),
                          ),
                          TextButton(
                            onPressed: completed == 0 ? null : _reset,
                            child: Text(context.strings.library('library.janazah.reset')),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(NoorRadii.pill),
                        child: LinearProgressIndicator(
                          value: checkable.isEmpty ? 0 : completed / checkable.length,
                          minHeight: 6,
                          backgroundColor: theme.colorScheme.outline.withValues(alpha: 0.25),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                for (final section in sections) ...<Widget>[
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: 14, bottom: 8),
                    child: SectionHeader(title: section.title(urdu)),
                  ),
                  for (final step in section.steps)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _StepCard(
                        step: step,
                        urdu: urdu,
                        done: _done.contains(step.id),
                        onToggle: (value) => _toggle(step.id, value),
                        onCopy: (dua) => _copyDua(context, dua, urdu),
                      ),
                    ),
                ],
                const SizedBox(height: 8),
                Text(
                  context.strings.library('library.janazah.scholarNote'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelSmall,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.step,
    required this.urdu,
    required this.done,
    required this.onToggle,
    required this.onCopy,
  });

  final JanazahStep step;
  final bool urdu;
  final bool done;
  final ValueChanged<bool> onToggle;
  final ValueChanged<JanazahDua> onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final checklist = step.checklist(urdu);
    return SoftCard(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              NoorIcon(NoorGlyph.medallion, size: 16, color: noor.goldInk),
              const SizedBox(width: 8),
              Expanded(
                child: Text(step.title(urdu), style: theme.textTheme.titleSmall),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            step.body(urdu),
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
          ),
          if (checklist != null) ...<Widget>[
            const SizedBox(height: 8),
            InkWell(
              borderRadius: BorderRadius.circular(NoorRadii.small),
              onTap: () => onToggle(!done),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(2, 4, 2, 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Checkbox(
                      value: done,
                      onChanged: (value) => onToggle(value ?? false),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          checklist,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: done
                                ? theme.colorScheme.onSurfaceVariant
                                : theme.colorScheme.onSurface,
                            decoration: done ? TextDecoration.lineThrough : null,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          for (final dua in step.duas) ...<Widget>[
            const SizedBox(height: 10),
            _DuaCard(dua: dua, urdu: urdu, onCopy: () => onCopy(dua)),
          ],
        ],
      ),
    );
  }
}

class _DuaCard extends StatelessWidget {
  const _DuaCard({required this.dua, required this.urdu, required this.onCopy});

  final JanazahDua dua;
  final bool urdu;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final isQuran = dua.kind == 'quran';
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: noor.gold.withValues(alpha: noor.isDark ? 0.08 : 0.06),
        borderRadius: BorderRadius.circular(NoorRadii.small),
        border: Border.all(color: noor.gold.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  dua.title(urdu),
                  style: theme.textTheme.labelLarge?.copyWith(color: noor.goldInk),
                ),
              ),
              IconButton(
                tooltip: context.strings.library('library.janazah.copyDua'),
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.copy_rounded, size: 18),
                onPressed: onCopy,
              ),
            ],
          ),
          Text(
            dua.arabic,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontFamily: isQuran ? NoorFonts.quran : NoorFonts.arabicHeading,
              fontSize: isQuran ? 21 : 19,
              height: 1.9,
              color: theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            dua.translation(urdu),
            style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Icon(Icons.menu_book_outlined, size: 13, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  dua.reference,
                  style: theme.textTheme.labelSmall,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GuideError extends StatelessWidget {
  const _GuideError({required this.message, required this.onRetry});

  final String message;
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
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(context.strings.library('library.janazah.retry')),
            ),
          ],
        ),
      ),
    );
  }
}
