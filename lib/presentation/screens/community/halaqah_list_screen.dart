import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/date_utils.dart';
import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/khatm_strings.dart';
import '../../../core/l10n/profile_strings.dart';
import '../../../core/theme/noor_icons.dart';
import '../../widgets/noor_ornaments.dart';
import 'group_khatm_screen.dart';
import 'halaqah_detail_screen.dart';
import 'halaqah_models.dart';
import 'halaqah_service.dart';

/// What the create dialog returns.
class _HalaqahDraft {
  const _HalaqahDraft({required this.name, required this.goal, this.start, this.end});

  final String name;
  final int goal;
  final DateTime? start;
  final DateTime? end;
}

/// Lists the halaqah (study circles) the signed-in user belongs to, with
/// create and join-by-code actions.
class HalaqahListScreen extends StatefulWidget {
  const HalaqahListScreen({super.key});

  @override
  State<HalaqahListScreen> createState() => _HalaqahListScreenState();
}

class _HalaqahListScreenState extends State<HalaqahListScreen> {
  HalaqahService? _service;
  String? _uid;
  List<Halaqah> _circles = const <Halaqah>[];
  Map<String, int> _memberCounts = const <String, int>{};
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    try {
      final client = Supabase.instance.client;
      _service = HalaqahService(client);
      _uid = client.auth.currentUser?.id;
    } on Object {
      _service = null;
    }
    _load();
  }

  Future<void> _load() async {
    final service = _service;
    if (service == null || _uid == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final circles = await service.loadMine();
      final counts = await service.memberCounts();
      if (!mounted) return;
      setState(() {
        _circles = circles;
        _memberCounts = counts;
        _loading = false;
      });
    } on PostgrestException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = halaqahErrorMessage(error, context.strings);
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _open(Halaqah circle) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => HalaqahDetailScreen(halaqah: circle)),
    );
    if (mounted) await _load();
  }

  Future<void> _create() async {
    final service = _service;
    if (service == null || _busy) return;
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    final draft = await showDialog<_HalaqahDraft>(
      context: context,
      builder: (_) => const _HalaqahFormDialog(),
    );
    if (draft == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final circle = await service.create(
        name: draft.name,
        goalVerses: draft.goal,
        startDate: draft.start,
        endDate: draft.end,
      );
      messenger.showSnackBar(
        SnackBar(content: Text(strings.profile('halaqah.created'))),
      );
      await _load();
      if (!mounted) return;
      await _open(circle);
    } on PostgrestException catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${strings.profile('halaqah.createFailed')}: '
            '${halaqahErrorMessage(error, strings)}',
          ),
        ),
      );
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('${strings.profile('halaqah.createFailed')}: $error'),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _join() async {
    final service = _service;
    if (service == null || _busy) return;
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    final code = await showDialog<String>(
      context: context,
      builder: (_) => const _JoinHalaqahDialog(),
    );
    if (code == null || code.isEmpty || !mounted) return;
    setState(() => _busy = true);
    try {
      await service.join(code);
      messenger.showSnackBar(
        SnackBar(content: Text(strings.profile('halaqah.joined'))),
      );
      await _load();
    } on PostgrestException catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${strings.profile('halaqah.joinFailed')}: '
            '${halaqahErrorMessage(error, strings)}',
          ),
        ),
      );
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('${strings.profile('halaqah.joinFailed')}: $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final theme = Theme.of(context);
    final available = _service != null && _uid != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.profile('halaqah.title')),
        actions: <Widget>[
          if (available)
            IconButton(
              tooltip: context.khatm('khatm.title'),
              onPressed: _busy
                  ? null
                  : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const GroupKhatmScreen()),
                      ),
              icon: const Icon(Icons.menu_book_rounded),
            ),
          if (available)
            IconButton(
              tooltip: strings.profile('halaqah.join'),
              onPressed: _busy ? null : _join,
              icon: const Icon(Icons.person_add_alt_1_outlined),
            ),
          if (available)
            IconButton(
              tooltip: strings.profile('halaqah.create'),
              onPressed: _busy ? null : _create,
              icon: const Icon(Icons.add_circle_outline_rounded),
            ),
        ],
      ),
      body: NoorPage(
        scrollable: true,
        maxWidth: 640,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (!available)
              SoftCard(child: Text(strings.profile('halaqah.unavailable')))
            else ...<Widget>[
              SectionHeader(
                title: strings.profile('halaqah.section'),
                subtitle: strings.profile('halaqah.subtitle'),
              ),
              const SizedBox(height: 12),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                SoftCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        _error!,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: _load,
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: Text(strings.profile('halaqah.retry')),
                      ),
                    ],
                  ),
                )
              else if (_circles.isEmpty)
                NoorEmptyState(
                  title: strings.profile('halaqah.empty'),
                  message: strings.profile('halaqah.emptyBody'),
                  glyph: NoorGlyph.lantern,
                  action: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: <Widget>[
                      FilledButton.icon(
                        onPressed: _create,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: Text(strings.profile('halaqah.create')),
                      ),
                      OutlinedButton.icon(
                        onPressed: _join,
                        icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                        label: Text(strings.profile('halaqah.join')),
                      ),
                    ],
                  ),
                )
              else
                for (final circle in _circles) ...<Widget>[
                  _HalaqahCard(
                    circle: circle,
                    memberCount: _memberCounts[circle.id] ?? 0,
                    onTap: _busy ? null : () => _open(circle),
                  ),
                  const SizedBox(height: 10),
                ],
            ],
          ],
        ),
      ),
    );
  }
}

class _HalaqahCard extends StatelessWidget {
  const _HalaqahCard({required this.circle, required this.memberCount, this.onTap});

  final Halaqah circle;
  final int memberCount;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final theme = Theme.of(context);
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: <Widget>[
          CircleAvatar(
            radius: 20,
            backgroundColor: theme.colorScheme.primaryContainer,
            child: Icon(
              Icons.groups_rounded,
              size: 22,
              color: theme.colorScheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  circle.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  strings
                      .profile('halaqah.memberCount')
                      .replaceAll('{count}', '$memberCount'),
                  style: theme.textTheme.bodySmall,
                ),
                if (circle.goalVerses > 0) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    '${strings.profile('halaqah.groupGoal')} · '
                    '${strings.profile('halaqah.verses').replaceAll('{count}', '${circle.goalVerses}')}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.chevron_right_rounded, color: theme.colorScheme.onSurfaceVariant),
        ],
      ),
    );
  }
}

class _HalaqahFormDialog extends StatefulWidget {
  const _HalaqahFormDialog();

  @override
  State<_HalaqahFormDialog> createState() => _HalaqahFormDialogState();
}

class _HalaqahFormDialogState extends State<_HalaqahFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _goal = TextEditingController();
  DateTime? _start;
  DateTime? _end;

  @override
  void dispose() {
    _name.dispose();
    _goal.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool start}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: (start ? _start : _end) ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _start = picked;
        if (_end != null && _end!.isBefore(picked)) _end = null;
      } else {
        _end = picked;
      }
    });
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(
      _HalaqahDraft(
        name: _name.text.trim(),
        goal: int.tryParse(_goal.text.trim()) ?? 0,
        start: _start,
        end: _end,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    return AlertDialog(
      title: Text(strings.profile('halaqah.createTitle')),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                TextFormField(
                  controller: _name,
                  autofocus: true,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: strings.profile('halaqah.name'),
                    hintText: strings.profile('halaqah.nameHint'),
                    prefixIcon: const Icon(Icons.groups_outlined),
                  ),
                  validator: (value) =>
                      (value?.trim().isNotEmpty ?? false) ? null : strings.profile('halaqah.name'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _goal,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: strings.profile('halaqah.goal'),
                    hintText: strings.profile('halaqah.goalHint'),
                    prefixIcon: const Icon(Icons.flag_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                _DateField(
                  label: strings.profile('halaqah.startDate'),
                  value: _start,
                  onPick: () => _pickDate(start: true),
                  onClear: () => setState(() => _start = null),
                ),
                const SizedBox(height: 8),
                _DateField(
                  label: strings.profile('halaqah.endDate'),
                  value: _end,
                  onPick: () => _pickDate(start: false),
                  onClear: () => setState(() => _end = null),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.t('common.cancel')),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(strings.profile('halaqah.create')),
        ),
      ],
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.value,
    required this.onPick,
    required this.onClear,
  });

  final String label;
  final DateTime? value;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    return Row(
      children: <Widget>[
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onPick,
            icon: const Icon(Icons.event_outlined, size: 18),
            label: Text(
              '$label: ${value == null ? strings.profile('halaqah.pickDate') : formatDate(value!)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        if (value != null)
          IconButton(
            tooltip: strings.profile('halaqah.clearDate'),
            onPressed: onClear,
            icon: const Icon(Icons.close_rounded, size: 18),
          ),
      ],
    );
  }
}

class _JoinHalaqahDialog extends StatefulWidget {
  const _JoinHalaqahDialog();

  @override
  State<_JoinHalaqahDialog> createState() => _JoinHalaqahDialogState();
}

class _JoinHalaqahDialogState extends State<_JoinHalaqahDialog> {
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(_code.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    return AlertDialog(
      title: Text(strings.profile('halaqah.joinTitle')),
      content: SizedBox(
        width: 380,
        child: Form(
          key: _formKey,
          child: TextFormField(
            controller: _code,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: strings.profile('halaqah.inviteCode'),
              hintText: strings.profile('halaqah.inviteHint'),
              prefixIcon: const Icon(Icons.key_outlined),
            ),
            onFieldSubmitted: (_) => _submit(),
            validator: (value) =>
                (value?.trim().length ?? 0) >= 4 ? null : strings.profile('halaqah.inviteCode'),
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.t('common.cancel')),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(strings.profile('halaqah.joinAction')),
        ),
      ],
    );
  }
}
