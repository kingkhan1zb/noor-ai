import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/l10n/phase3_strings.dart';
import '../../../core/prayer/habits.dart';
import '../../../core/theme/app_theme.dart';
import '../../widgets/noor_ornaments.dart';

/// Islamic habits and weekly goals, kept on this device.
class HabitsScreen extends StatefulWidget {
  const HabitsScreen({super.key});

  @override
  State<HabitsScreen> createState() => _HabitsScreenState();
}

class _HabitsScreenState extends State<HabitsScreen> {
  static const String stateKey = 'noor_habits_v1';

  SharedPreferences? _prefs;
  HabitsState _state = const HabitsState();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(stateKey);
      final decoded = raw == null ? null : jsonDecode(raw);
      final state = decoded is Map
          ? HabitsState.fromJson(Map<String, dynamic>.from(decoded))
          : const HabitsState();
      if (!mounted) return;
      setState(() {
        _prefs = prefs;
        _state = state;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _save(HabitsState next) async {
    setState(() => _state = next);
    try {
      await _prefs?.setString(stateKey, jsonEncode(next.toJson()));
    } catch (_) {
      // Keep the in-memory state when the write fails.
    }
  }

  Future<void> _add() async {
    final habit = await showDialog<Habit>(
      context: context,
      builder: (_) => const _HabitFormDialog(),
    );
    if (habit != null) await _save(_state.add(habit));
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    return Scaffold(
      appBar: AppBar(
        title: Text(context.p3('habits.title')),
        actions: <Widget>[
          IconButton(
            tooltip: context.p3('habits.add'),
            onPressed: _add,
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : NoorPage(
              scrollable: true,
              maxWidth: 720,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (_state.isEmpty)
                    SoftCard(
                      child: Column(
                        children: <Widget>[
                          Text(
                            context.p3('habits.empty'),
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 10),
                          FilledButton.icon(
                            onPressed: _add,
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: Text(context.p3('habits.add')),
                          ),
                        ],
                      ),
                    )
                  else
                    for (final habit in _state.habits) ...<Widget>[
                      _HabitCard(
                        habit: habit,
                        done: _state.isDone(habit.id, today),
                        weekCount: _state.weekCount(habit.id, today),
                        streak: _state.streak(habit.id, today),
                        onToggle: () => _save(_state.toggle(habit.id, today)),
                        onDelete: () => _save(_state.remove(habit.id)),
                      ),
                      const SizedBox(height: 10),
                    ],
                ],
              ),
            ),
    );
  }
}

class _HabitCard extends StatelessWidget {
  const _HabitCard({
    required this.habit,
    required this.done,
    required this.weekCount,
    required this.streak,
    required this.onToggle,
    required this.onDelete,
  });

  final Habit habit;
  final bool done;
  final int weekCount;
  final int streak;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final ratio = (weekCount / habit.goalPerWeek).clamp(0.0, 1.0).toDouble();
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Checkbox(
                value: done,
                onChanged: (_) => onToggle(),
                shape: const CircleBorder(),
              ),
              Expanded(
                child: Text(
                  habit.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    decoration: done ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
              IconButton(
                tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 12, right: 12),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 6,
                      backgroundColor: theme.colorScheme.surfaceContainerHighest,
                      color: ratio >= 1 ? noor.goldInk : theme.colorScheme.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  context.p3('habits.week', <String, String>{
                    'done': '$weekCount',
                    'goal': '${habit.goalPerWeek}',
                  }),
                  style: theme.textTheme.labelSmall,
                ),
                const SizedBox(width: 8),
                Text(
                  context.p3('habits.streak', <String, String>{'count': '$streak'}),
                  style: theme.textTheme.labelSmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HabitFormDialog extends StatefulWidget {
  const _HabitFormDialog();

  @override
  State<_HabitFormDialog> createState() => _HabitFormDialogState();
}

class _HabitFormDialogState extends State<_HabitFormDialog> {
  final TextEditingController _name = TextEditingController();
  int _goal = 7;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    Navigator.of(context).pop(
      Habit(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: name,
        goalPerWeek: _goal,
        createdAt: DateTime.now(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.p3('habits.add')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextField(
            controller: _name,
            autofocus: true,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(labelText: context.p3('habits.name')),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(child: Text(context.p3('habits.goal'), style: Theme.of(context).textTheme.bodyMedium)),
              IconButton(
                onPressed: _goal > 1 ? () => setState(() => _goal--) : null,
                icon: const Icon(Icons.remove_rounded),
              ),
              Text('$_goal', style: Theme.of(context).textTheme.titleMedium),
              IconButton(
                onPressed: _goal < 7 ? () => setState(() => _goal++) : null,
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(onPressed: _submit, child: Text(MaterialLocalizations.of(context).okButtonLabel)),
      ],
    );
  }
}
