import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/l10n/phase3_strings.dart';
import '../../../core/prayer/sadaqah.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../widgets/noor_ornaments.dart';

/// Sadaqah and charity tracker.
///
/// Entries stay on this device under `noor_sadaqah_log`. Totals are per
/// currency so different currencies are never added together.
class SadaqahScreen extends StatefulWidget {
  const SadaqahScreen({super.key});

  @override
  State<SadaqahScreen> createState() => _SadaqahScreenState();
}

class _SadaqahScreenState extends State<SadaqahScreen> {
  static const String logKey = 'noor_sadaqah_log';

  SharedPreferences? _prefs;
  SadaqahLog _log = const SadaqahLog();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(logKey);
      final decoded = raw == null ? null : jsonDecode(raw);
      final log = decoded is Map
          ? SadaqahLog.fromJson(Map<String, dynamic>.from(decoded))
          : const SadaqahLog();
      if (!mounted) return;
      setState(() {
        _prefs = prefs;
        _log = log;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _save(SadaqahLog next) async {
    setState(() => _log = next);
    try {
      await _prefs?.setString(logKey, jsonEncode(next.toJson()));
    } catch (_) {
      // Keep the in-memory log when the write fails.
    }
  }

  Future<void> _add() async {
    final entry = await showDialog<SadaqahEntry>(
      context: context,
      builder: (_) => const _SadaqahFormDialog(),
    );
    if (entry == null || !mounted) return;
    await _save(_log.add(entry));
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(
        title: Text(context.p3('sadaqah.title')),
        actions: <Widget>[
          IconButton(
            tooltip: context.p3('sadaqah.add'),
            onPressed: _add,
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _add,
        child: const Icon(Icons.volunteer_activism_outlined),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : NoorPage(
              scrollable: true,
              maxWidth: 720,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _SummaryCard(
                    month: _log.totalsThisMonth(now),
                    year: _log.totalsThisYear(now),
                    allTime: _log.totalsByCurrency(),
                  ),
                  const SizedBox(height: 16),
                  if (_log.isEmpty)
                    SoftCard(
                      child: Text(
                        context.p3('sadaqah.empty'),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    )
                  else
                    for (final entry in _log.entries) ...<Widget>[
                      _EntryCard(
                        entry: entry,
                        onDelete: () => _save(_log.remove(entry.id)),
                      ),
                      const SizedBox(height: 10),
                    ],
                ],
              ),
            ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.month, required this.year, required this.allTime});

  final Map<String, double> month;
  final Map<String, double> year;
  final Map<String, double> allTime;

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: noor.gold.withValues(alpha: 0.16),
                ),
                child: NoorIcon(NoorGlyph.medallion, size: 23, color: noor.goldInk),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(context.p3('sadaqah.title'), style: theme.textTheme.titleMedium),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _TotalLine(label: context.p3('sadaqah.month'), totals: month, style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          _TotalLine(label: context.p3('sadaqah.year'), totals: year, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 4),
          _TotalLine(label: context.p3('sadaqah.allTime'), totals: allTime, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}

class _TotalLine extends StatelessWidget {
  const _TotalLine({required this.label, required this.totals, required this.style});

  final String label;
  final Map<String, double> totals;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final text = totals.isEmpty
        ? '0'
        : totals.entries
            .map((entry) => '${entry.key} ${entry.value.toStringAsFixed(2)}')
            .join(' · ');
    return Row(
      children: <Widget>[
        Expanded(child: Text(label, style: Theme.of(context).textTheme.labelSmall)),
        Text(text, style: style),
      ],
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({required this.entry, required this.onDelete});

  final SadaqahEntry entry;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.colorScheme.primaryContainer.withValues(alpha: 0.6),
            ),
            child: Icon(Icons.volunteer_activism_outlined, size: 20, color: noor.goldInk),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(entry.formattedAmount, style: theme.textTheme.titleSmall),
                    const SizedBox(width: 8),
                    Text(
                      context.p3('sadaqah.kind.${entry.kind.name}'),
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  <String>[
                    '${entry.date.day}/${entry.date.month}/${entry.date.year}',
                    if (entry.note.trim().isNotEmpty) entry.note.trim(),
                  ].join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline_rounded, size: 20),
          ),
        ],
      ),
    );
  }
}

class _SadaqahFormDialog extends StatefulWidget {
  const _SadaqahFormDialog();

  @override
  State<_SadaqahFormDialog> createState() => _SadaqahFormDialogState();
}

class _SadaqahFormDialogState extends State<_SadaqahFormDialog> {
  final TextEditingController _amount = TextEditingController();
  final TextEditingController _currency = TextEditingController(text: 'USD');
  final TextEditingController _note = TextEditingController();
  SadaqahKind _kind = SadaqahKind.sadaqah;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _currency.dispose();
    _note.dispose();
    super.dispose();
  }

  void _submit() {
    final amount = double.tryParse(_amount.text.trim());
    if (amount == null || amount <= 0) {
      setState(() => _error = context.p3('sadaqah.invalidAmount'));
      return;
    }
    final currency = _currency.text.trim().toUpperCase();
    Navigator.of(context).pop(
      SadaqahEntry(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        amount: amount,
        date: DateTime.now(),
        currency: currency.isEmpty ? 'USD' : currency,
        kind: _kind,
        note: _note.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.p3('sadaqah.add')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            TextField(
              controller: _amount,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: context.p3('sadaqah.amount'),
                errorText: _error,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _currency,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(labelText: context.p3('sadaqah.currency')),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _note,
              decoration: InputDecoration(labelText: context.p3('sadaqah.note')),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final kind in SadaqahKind.values)
                  ChoiceChip(
                    label: Text(context.p3('sadaqah.kind.${kind.name}')),
                    selected: _kind == kind,
                    onSelected: (_) => setState(() => _kind = kind),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(onPressed: _submit, child: Text(context.p3('sadaqah.add'))),
      ],
    );
  }
}
