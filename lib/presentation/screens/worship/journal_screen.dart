import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/l10n/phase3_strings.dart';
import '../../../core/prayer/journal.dart';
import '../../../core/theme/app_theme.dart';
import '../../widgets/noor_ornaments.dart';

/// Private reflection journal with a mood per entry, kept on this device.
class JournalScreen extends StatefulWidget {
  const JournalScreen({super.key});

  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen> {
  static const String logKey = 'noor_journal_v1';

  SharedPreferences? _prefs;
  JournalLog _log = const JournalLog();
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
          ? JournalLog.fromJson(Map<String, dynamic>.from(decoded))
          : const JournalLog();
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

  Future<void> _save(JournalLog next) async {
    setState(() => _log = next);
    try {
      await _prefs?.setString(logKey, jsonEncode(next.toJson()));
    } catch (_) {
      // Keep the in-memory journal when the write fails.
    }
  }

  Future<void> _edit([JournalEntry? entry]) async {
    final saved = await showDialog<JournalEntry>(
      context: context,
      builder: (_) => _JournalFormDialog(entry: entry),
    );
    if (saved != null) await _save(_log.save(saved));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.p3('journal.title')),
        actions: <Widget>[
          IconButton(
            tooltip: context.p3('journal.add'),
            onPressed: () => _edit(),
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _edit(),
        child: const Icon(Icons.edit_outlined),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : NoorPage(
              scrollable: true,
              maxWidth: 720,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SoftCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: <Widget>[
                        Icon(Icons.lock_outline_rounded, size: 18, color: NoorTheme.of(context).goldInk),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            context.p3('journal.privateNote'),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_log.isEmpty)
                    SoftCard(
                      child: Text(
                        context.p3('journal.empty'),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    )
                  else
                    for (final entry in _log.entries) ...<Widget>[
                      _JournalCard(
                        entry: entry,
                        onTap: () => _edit(entry),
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

class _JournalCard extends StatelessWidget {
  const _JournalCard({required this.entry, required this.onTap, required this.onDelete});

  final JournalEntry entry;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: noor.gold.withValues(alpha: 0.14),
            ),
            child: Icon(_moodIcon(entry.mood), size: 19, color: noor.goldInk),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        context.p3('journal.mood.${entry.mood.name}'),
                        style: theme.textTheme.labelMedium,
                      ),
                    ),
                    Text(
                      '${entry.date.day}/${entry.date.month}/${entry.date.year}',
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  entry.text,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline_rounded, size: 19),
          ),
        ],
      ),
    );
  }
}

IconData _moodIcon(JournalMood mood) => switch (mood) {
      JournalMood.grateful => Icons.favorite_rounded,
      JournalMood.hopeful => Icons.wb_sunny_rounded,
      JournalMood.peaceful => Icons.spa_rounded,
      JournalMood.thoughtful => Icons.psychology_rounded,
      JournalMood.sad => Icons.water_drop_rounded,
      JournalMood.anxious => Icons.air_rounded,
    };

class _JournalFormDialog extends StatefulWidget {
  const _JournalFormDialog({this.entry});

  final JournalEntry? entry;

  @override
  State<_JournalFormDialog> createState() => _JournalFormDialogState();
}

class _JournalFormDialogState extends State<_JournalFormDialog> {
  late final TextEditingController _text = TextEditingController(text: widget.entry?.text ?? '');
  late JournalMood _mood = widget.entry?.mood ?? JournalMood.grateful;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    Navigator.of(context).pop(
      JournalEntry(
        id: widget.entry?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        date: widget.entry?.date ?? DateTime.now(),
        mood: _mood,
        text: text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.p3(widget.entry == null ? 'journal.add' : 'journal.edit')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final mood in JournalMood.values)
                  ChoiceChip(
                    avatar: Icon(_moodIcon(mood), size: 16),
                    label: Text(context.p3('journal.mood.${mood.name}')),
                    selected: _mood == mood,
                    onSelected: (_) => setState(() => _mood = mood),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _text,
              autofocus: true,
              minLines: 4,
              maxLines: 8,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: context.p3('journal.text'),
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(context.p3('journal.save')),
        ),
      ],
    );
  }
}
