import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/l10n/phase3_strings.dart';
import '../../../core/prayer/prayer_times.dart';
import '../../../core/prayer/qaza.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../widgets/noor_ornaments.dart';
import 'worship_widgets.dart';

/// Qaza counters for the five prayers and missed fasts.
///
/// Stored under its own key (`noor_qaza_counts`), never in the shared worship
/// settings. The screen only counts; it does not rule on how qaza applies.
class QazaScreen extends StatefulWidget {
  const QazaScreen({super.key});

  @override
  State<QazaScreen> createState() => _QazaScreenState();
}

class _QazaScreenState extends State<QazaScreen> {
  static const String countsKey = 'noor_qaza_counts';

  SharedPreferences? _prefs;
  QazaCounts _counts = const QazaCounts();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(countsKey);
      final decoded = raw == null ? null : jsonDecode(raw);
      final counts = decoded is Map
          ? QazaCounts.fromJson(Map<String, dynamic>.from(decoded))
          : const QazaCounts();
      if (!mounted) return;
      setState(() {
        _prefs = prefs;
        _counts = counts;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _update(QazaCounts next) async {
    setState(() => _counts = next);
    try {
      await _prefs?.setString(countsKey, jsonEncode(next.toJson()));
    } catch (_) {
      // Keep the in-memory count when the write fails.
    }
  }

  Future<void> _reset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.p3('qaza.resetTitle')),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(context.p3('qaza.reset')),
          ),
        ],
      ),
    );
    if (confirmed == true) await _update(const QazaCounts());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.p3('qaza.title'))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : NoorPage(
              scrollable: true,
              maxWidth: 720,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _TotalCard(counts: _counts),
                  const SizedBox(height: 16),
                  _CounterCard(
                    title: context.p3('qaza.prayers'),
                    child: Column(
                      children: <Widget>[
                        for (final key in qazaPrayerKeys)
                          _PrayerRow(
                            prayer: Prayer.values.firstWhere((prayer) => prayer.name == key),
                            count: _counts.of(key),
                            onAdd: () => _update(_counts.add(key, 1)),
                            onRemove: () => _update(_counts.add(key, -1)),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _CounterCard(
                    title: context.p3('qaza.fasts'),
                    child: _FastRow(
                      count: _counts.fasts,
                      label: context.p3('qaza.fastUnit', <String, String>{
                        'count': '${_counts.fasts}',
                      }),
                      onAdd: () => _update(_counts.addFasts(1)),
                      onRemove: () => _update(_counts.addFasts(-1)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SoftCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(Icons.info_outline_rounded, size: 18, color: NoorTheme.of(context).goldInk),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            context.p3('qaza.note'),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      onPressed: _counts.isEmpty ? null : _reset,
                      icon: const Icon(Icons.restart_alt_rounded, size: 18),
                      label: Text(context.p3('qaza.reset')),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _TotalCard extends StatelessWidget {
  const _TotalCard({required this.counts});

  final QazaCounts counts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: noor.heroGradient,
      ),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Row(
        children: <Widget>[
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: noor.gold.withValues(alpha: 0.16),
            ),
            child: NoorIcon(NoorGlyph.crescent, size: 24, color: noor.goldInk),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(context.p3('qaza.total'), style: theme.textTheme.labelSmall),
                Text(
                  '${counts.total}',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontFamily: NoorFonts.heading,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text('${counts.prayerTotal}', style: theme.textTheme.titleMedium),
              Text(context.p3('qaza.prayers'), style: theme.textTheme.labelSmall),
            ],
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text('${counts.fasts}', style: theme.textTheme.titleMedium),
              Text(context.p3('qaza.fasts'), style: theme.textTheme.labelSmall),
            ],
          ),
        ],
      ),
    );
  }
}

class _CounterCard extends StatelessWidget {
  const _CounterCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SectionHeader(title: title, subtitle: null),
          const SizedBox(height: 4),
          child,
        ],
      ),
    );
  }
}

class _PrayerRow extends StatelessWidget {
  const _PrayerRow({
    required this.prayer,
    required this.count,
    required this.onAdd,
    required this.onRemove,
  });

  final Prayer prayer;
  final int count;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: <Widget>[
          Icon(prayerIcon(prayer), size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              prayerLabel(context, prayer),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall,
            ),
          ),
          _CountControls(count: count, onAdd: onAdd, onRemove: onRemove),
        ],
      ),
    );
  }
}

class _FastRow extends StatelessWidget {
  const _FastRow({
    required this.count,
    required this.label,
    required this.onAdd,
    required this.onRemove,
  });

  final int count;
  final String label;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: <Widget>[
        Icon(Icons.nightlight_round, size: 20, color: theme.colorScheme.primary),
        const SizedBox(width: 10),
        Expanded(child: Text(label, style: theme.textTheme.titleSmall)),
        _CountControls(count: count, onAdd: onAdd, onRemove: onRemove),
      ],
    );
  }
}

class _CountControls extends StatelessWidget {
  const _CountControls({required this.count, required this.onAdd, required this.onRemove});

  final int count;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        IconButton(
          tooltip: context.p3('qaza.remove'),
          visualDensity: VisualDensity.compact,
          onPressed: count == 0 ? null : onRemove,
          icon: const Icon(Icons.remove_rounded, size: 18),
        ),
        SizedBox(
          width: 44,
          child: Text(
            '$count',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
        ),
        IconButton.filledTonal(
          tooltip: context.p3('qaza.add'),
          visualDensity: VisualDensity.compact,
          onPressed: onAdd,
          icon: const Icon(Icons.add_rounded, size: 18),
        ),
      ],
    );
  }
}
