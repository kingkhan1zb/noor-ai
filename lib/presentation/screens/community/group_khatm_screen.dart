import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/l10n/khatm_strings.dart';
import '../../../core/l10n/noor_l10n.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../widgets/noor_ornaments.dart';
import 'group_khatm_detail_screen.dart';
import 'khatm_models.dart';
import 'khatm_service.dart';

/// Lists the Group Khatm circles the signed-in user belongs to, with create
/// and join-by-code actions. Mirrors the halaqah list pattern.
class GroupKhatmScreen extends StatefulWidget {
  const GroupKhatmScreen({super.key});

  @override
  State<GroupKhatmScreen> createState() => _GroupKhatmScreenState();
}

class _GroupKhatmScreenState extends State<GroupKhatmScreen> {
  KhatmService? _service;
  String? _uid;
  List<KhatmGroup> _groups = const <KhatmGroup>[];
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    try {
      final client = Supabase.instance.client;
      _service = KhatmService(client);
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
      final groups = await service.loadMine();
      if (!mounted) return;
      setState(() {
        _groups = groups;
        _loading = false;
      });
    } on PostgrestException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = khatmErrorMessage(error, context.strings);
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _open(KhatmGroup group) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => GroupKhatmDetailScreen(group: group)),
    );
    if (mounted) await _load();
  }

  Future<void> _create() async {
    final service = _service;
    if (service == null || _busy) return;
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _TextPromptDialog(
        titleKey: 'khatm.createTitle',
        hintKey: 'khatm.nameHint',
        confirmKey: 'khatm.create',
      ),
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    setState(() => _busy = true);
    try {
      final group = await service.create(name);
      messenger.showSnackBar(SnackBar(content: Text(strings.khatm('khatm.created'))));
      await _load();
      if (!mounted) return;
      await _open(group);
    } on Object catch (error) {
      final message = khatmErrorMessage(error, strings);
      messenger.showSnackBar(
        SnackBar(content: Text('${strings.khatm('khatm.createFailed')}: $message')),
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
      builder: (_) => _TextPromptDialog(
        titleKey: 'khatm.joinTitle',
        hintKey: 'khatm.codeHint',
        confirmKey: 'khatm.join',
        textCapitalization: TextCapitalization.characters,
      ),
    );
    if (code == null || code.trim().isEmpty || !mounted) return;
    setState(() => _busy = true);
    try {
      await service.join(code);
      messenger.showSnackBar(SnackBar(content: Text(strings.khatm('khatm.joined'))));
      await _load();
    } on Object catch (error) {
      final message = khatmErrorMessage(error, strings);
      messenger.showSnackBar(
        SnackBar(content: Text('${strings.khatm('khatm.joinFailed')}: $message')),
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
        title: Text(context.khatm('khatm.title')),
        actions: <Widget>[
          if (available)
            IconButton(
              tooltip: context.khatm('khatm.join'),
              onPressed: _busy ? null : _join,
              icon: const Icon(Icons.group_add_outlined),
            ),
          if (available)
            IconButton(
              tooltip: context.khatm('khatm.create'),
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
              SoftCard(child: Text(strings.t('halaqah.unavailable')))
            else ...<Widget>[
              SectionHeader(
                title: context.khatm('khatm.title'),
                subtitle: context.khatm('khatm.subtitle'),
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
                      Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: _load,
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: Text(context.khatm('khatm.retry')),
                      ),
                    ],
                  ),
                )
              else if (_groups.isEmpty)
                NoorEmptyState(
                  title: context.khatm('khatm.empty'),
                  message: context.khatm('khatm.emptyBody'),
                  glyph: NoorGlyph.book,
                  action: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: <Widget>[
                      FilledButton.icon(
                        onPressed: _create,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: Text(context.khatm('khatm.create')),
                      ),
                      OutlinedButton.icon(
                        onPressed: _join,
                        icon: const Icon(Icons.group_add_outlined, size: 18),
                        label: Text(context.khatm('khatm.join')),
                      ),
                    ],
                  ),
                )
              else
                for (final group in _groups) ...<Widget>[
                  _KhatmGroupCard(
                    group: group,
                    isOwner: group.isOwner(_uid),
                    onTap: _busy ? null : () => _open(group),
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

class _KhatmGroupCard extends StatelessWidget {
  const _KhatmGroupCard({required this.group, required this.isOwner, this.onTap});

  final KhatmGroup group;
  final bool isOwner;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.colorScheme.primaryContainer.withValues(alpha: 0.6),
            ),
            child: Center(
              child: NoorIcon(NoorGlyph.book, size: 22, color: noor.goldInk),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(group.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall),
                const SizedBox(height: 3),
                Text(
                  context.khatm('khatm.code', <String, String>{'code': group.inviteCode}),
                  style: theme.textTheme.labelSmall,
                ),
              ],
            ),
          ),
          if (group.isComplete)
            Icon(Icons.verified_rounded, size: 20, color: noor.goldInk)
          else if (isOwner)
            Icon(Icons.admin_panel_settings_outlined, size: 18, color: theme.colorScheme.outline),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right_rounded, size: 18, color: theme.colorScheme.outline),
        ],
      ),
    );
  }
}

/// One text field dialog used by create and join.
class _TextPromptDialog extends StatefulWidget {
  const _TextPromptDialog({
    required this.titleKey,
    required this.hintKey,
    required this.confirmKey,
    this.textCapitalization = TextCapitalization.words,
  });

  final String titleKey;
  final String hintKey;
  final String confirmKey;
  final TextCapitalization textCapitalization;

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.khatm(widget.titleKey)),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: widget.textCapitalization,
        onSubmitted: (value) => Navigator.of(context).pop(value),
        decoration: InputDecoration(hintText: context.khatm(widget.hintKey)),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: Text(context.khatm(widget.confirmKey)),
        ),
      ],
    );
  }
}
