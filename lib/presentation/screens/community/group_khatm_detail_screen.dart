import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/l10n/khatm_strings.dart';
import '../../../core/l10n/noor_l10n.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../widgets/noor_ornaments.dart';
import 'khatm_models.dart';
import 'khatm_service.dart';

/// Live board of one Group Khatm: the 30 paras, who holds each one, member
/// progress and the owner tools.
class GroupKhatmDetailScreen extends StatefulWidget {
  const GroupKhatmDetailScreen({super.key, required this.group});

  final KhatmGroup group;

  @override
  State<GroupKhatmDetailScreen> createState() => _GroupKhatmDetailScreenState();
}

class _GroupKhatmDetailScreenState extends State<GroupKhatmDetailScreen> {
  KhatmService? _service;
  String? _uid;
  RealtimeChannel? _channel;
  Timer? _reloadTimer;

  List<KhatmMember> _members = const <KhatmMember>[];
  List<KhatmAssignment> _assignments = const <KhatmAssignment>[];
  List<KhatmProgress> _progress = const <KhatmProgress>[];
  bool _loading = true;
  bool _busy = false;
  String? _error;

  bool get _isOwner => widget.group.isOwner(_uid);

  @override
  void initState() {
    super.initState();
    try {
      final client = Supabase.instance.client;
      final service = KhatmService(client);
      _service = service;
      _uid = client.auth.currentUser?.id;
      _channel = service.watch(widget.group.id, onChange: _queueReload);
    } on Object {
      _service = null;
    }
    _load();
  }

  @override
  void dispose() {
    _reloadTimer?.cancel();
    final channel = _channel;
    final service = _service;
    if (channel != null && service != null) {
      unawaited(service.unwatch(channel));
    }
    super.dispose();
  }

  /// Coalesces a burst of realtime rows into one reload.
  void _queueReload() {
    _reloadTimer?.cancel();
    _reloadTimer = Timer(const Duration(milliseconds: 400), () {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    final service = _service;
    if (service == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    if (mounted) {
      setState(() {
        _error = null;
        if (_assignments.isEmpty) _loading = true;
      });
    }
    try {
      final members = await service.loadMembers(widget.group.id);
      final assignments = await service.loadAssignments(widget.group.id);
      final progress = await service.loadProgress(widget.group.id);
      if (!mounted) return;
      setState(() {
        _members = members;
        _assignments = assignments;
        _progress = progress;
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = khatmErrorMessage(error, context.strings);
      });
    }
  }

  Future<void> _act(
    Future<void> Function(KhatmService service) action, {
    bool pop = false,
  }) async {
    final service = _service;
    if (service == null || _busy) return;
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action(service);
      if (pop && mounted) {
        Navigator.of(context).pop();
        return;
      }
    } on Object catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(khatmErrorMessage(error, strings))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (mounted) await _load();
  }

  Future<void> _split() async {
    final messenger = ScaffoldMessenger.of(context);
    final strings = context.strings;
    await _act((service) => service.splitEvenly(widget.group.id));
    if (!mounted) return;
    messenger.showSnackBar(SnackBar(content: Text(strings.khatm('khatm.splitDone'))));
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.khatm('khatm.deleteTitle')),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(context.khatm('khatm.delete')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _act((service) => service.delete(widget.group), pop: true);
  }

  Future<void> _copyCode() async {
    await Clipboard.setData(ClipboardData(text: widget.group.inviteCode));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.khatm('khatm.code', <String, String>{'code': widget.group.inviteCode}),
        ),
      ),
    );
  }

  Future<void> _openPara(KhatmAssignment assignment) async {
    if (_service == null || _busy) return;
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ParaSheet(
        assignment: assignment,
        members: _members,
        uid: _uid,
        isOwner: _isOwner,
      ),
    );
    if (action == null || !mounted) return;
    final group = widget.group.id;
    final para = assignment.paraNo;
    if (action == 'claim') {
      await _act((service) => service.claim(group, para));
    } else if (action == 'complete') {
      await _act((service) => service.complete(group, para));
    } else if (action == 'reopen') {
      await _act((service) => service.reopen(group, para));
    } else if (action == 'unassign') {
      await _act((service) => service.assign(group, para, null));
    } else if (action.startsWith('assign:')) {
      final userId = action.substring('assign:'.length);
      await _act((service) => service.assign(group, para, userId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.group.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: <Widget>[
          if (_isOwner)
            IconButton(
              tooltip: context.khatm('khatm.split'),
              onPressed: _busy || _members.isEmpty ? null : _split,
              icon: const Icon(Icons.call_split_rounded),
            ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'delete') _delete();
              if (value == 'leave') _act((service) => service.leave(widget.group.id), pop: true);
            },
            itemBuilder: (_) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'leave',
                child: Text(context.khatm('khatm.leave')),
              ),
              if (_isOwner)
                PopupMenuItem<String>(
                  value: 'delete',
                  child: Text(context.khatm('khatm.delete')),
                ),
            ],
          ),
        ],
      ),
      body: NoorPage(
        scrollable: true,
        maxWidth: 720,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _HeaderCard(
              group: widget.group,
              assignments: _assignments,
              memberCount: _members.length,
              onCopyCode: _copyCode,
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
            else ...<Widget>[
              _MembersCard(members: _members, progress: _progress, uid: _uid),
              const SizedBox(height: 12),
              _BoardCard(assignments: _assignments, uid: _uid, onTap: _openPara),
            ],
          ],
        ),
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({
    required this.group,
    required this.assignments,
    required this.memberCount,
    required this.onCopyCode,
  });

  final KhatmGroup group;
  final List<KhatmAssignment> assignments;
  final int memberCount;
  final VoidCallback onCopyCode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final completed = khatmCompletedCount(assignments);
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
                child: NoorIcon(NoorGlyph.book, size: 23, color: noor.goldInk),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(group.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium),
                    Text(
                      context.khatm('khatm.members', <String, String>{'count': '$memberCount'}),
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
              NoorBadge(
                label: context.khatm('khatm.live'),
                glyph: NoorGlyph.star8,
                tint: noor.goldInk,
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: khatmCompletion(assignments),
              minHeight: 8,
              backgroundColor: theme.colorScheme.surface.withValues(alpha: 0.5),
              color: noor.accent,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  context.khatm('khatm.parasDone', <String, String>{'done': '$completed'}),
                  style: theme.textTheme.bodySmall,
                ),
              ),
              TextButton.icon(
                onPressed: onCopyCode,
                icon: const Icon(Icons.copy_rounded, size: 16),
                label: Text(group.inviteCode),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MembersCard extends StatelessWidget {
  const _MembersCard({required this.members, required this.progress, required this.uid});

  final List<KhatmMember> members;
  final List<KhatmProgress> progress;
  final String? uid;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final byMember = <String, KhatmProgress>{
      for (final item in progress) item.memberId: item,
    };
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SectionHeader(
            title: context.khatm('khatm.members', <String, String>{'count': '${members.length}'}),
            subtitle: null,
          ),
          for (final member in members)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: <Widget>[
                  Icon(
                    member.isOwner ? Icons.admin_panel_settings_outlined : Icons.person_outline_rounded,
                    size: 17,
                    color: member.isOwner ? noor.goldInk : theme.colorScheme.outline,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      member.userId == uid
                          ? context.khatm('khatm.you')
                          : khatmMemberLabel(member.userId),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  Text(
                    context.khatm('khatm.progress', <String, String>{
                      'completed': '${byMember[member.userId]?.completedCount ?? 0}',
                      'claimed': '${byMember[member.userId]?.claimedCount ?? 0}',
                    }),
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

class _BoardCard extends StatelessWidget {
  const _BoardCard({required this.assignments, required this.uid, required this.onTap});

  final List<KhatmAssignment> assignments;
  final String? uid;
  final ValueChanged<KhatmAssignment> onTap;

  @override
  Widget build(BuildContext context) {
    final completed = khatmCompletedCount(assignments);
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SectionHeader(
            title: context.khatm('khatm.parasDone', <String, String>{'done': '$completed'}),
            subtitle: null,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final assignment in assignments)
                _ParaTile(
                  assignment: assignment,
                  uid: uid,
                  onTap: () => onTap(assignment),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ParaTile extends StatelessWidget {
  const _ParaTile({required this.assignment, required this.uid, required this.onTap});

  final KhatmAssignment assignment;
  final String? uid;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final color = switch (assignment.status) {
      KhatmParaStatus.completed => theme.colorScheme.primary,
      KhatmParaStatus.claimed => noor.goldInk,
      KhatmParaStatus.open => theme.colorScheme.outline,
    };
    final holder = assignment.userId == null
        ? context.khatm('khatm.unassigned')
        : assignment.isMine(uid)
            ? context.khatm('khatm.you')
            : khatmMemberLabel(assignment.userId!);
    return Semantics(
      button: true,
      label: '${context.khatm('khatm.para', <String, String>{'number': '${assignment.paraNo}'})} · $holder',
      child: SizedBox(
        width: 96,
        child: Material(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(NoorRadii.small + 2),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(NoorRadii.small + 2),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
              decoration: BoxDecoration(
                border: Border.all(color: color.withValues(alpha: 0.45)),
                borderRadius: BorderRadius.circular(NoorRadii.small + 2),
              ),
              child: Column(
                children: <Widget>[
                  Text('${assignment.paraNo}', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    holder,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(color: color),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet with the actions allowed for one para.
class _ParaSheet extends StatelessWidget {
  const _ParaSheet({
    required this.assignment,
    required this.members,
    required this.uid,
    required this.isOwner,
  });

  final KhatmAssignment assignment;
  final List<KhatmMember> members;
  final String? uid;
  final bool isOwner;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mine = assignment.isMine(uid);
    final completed = assignment.status == KhatmParaStatus.completed;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              context.khatm('khatm.para', <String, String>{'number': '${assignment.paraNo}'}),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              assignment.userId == null
                  ? context.khatm('khatm.unassigned')
                  : assignment.isMine(uid)
                      ? context.khatm('khatm.you')
                      : khatmMemberLabel(assignment.userId!),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            if (assignment.userId == null || (mine && !completed))
              FilledButton.icon(
                onPressed: () => Navigator.of(context).pop('claim'),
                icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                label: Text(context.khatm('khatm.claim')),
              ),
            if (mine && !completed)
              FilledButton.tonalIcon(
                onPressed: () => Navigator.of(context).pop('complete'),
                icon: const Icon(Icons.check_rounded, size: 18),
                label: Text(context.khatm('khatm.complete')),
              ),
            if (mine && completed)
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).pop('reopen'),
                icon: const Icon(Icons.undo_rounded, size: 18),
                label: Text(context.khatm('khatm.reopen')),
              ),
            if (isOwner) ...<Widget>[
              const SizedBox(height: 12),
              Text(context.khatm('khatm.assign'), style: theme.textTheme.labelMedium),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: <Widget>[
                  for (final member in members)
                    ActionChip(
                      label: Text(
                        member.userId == uid
                            ? context.khatm('khatm.you')
                            : khatmMemberLabel(member.userId),
                      ),
                      onPressed: () =>
                          Navigator.of(context).pop('assign:${member.userId}'),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              TextButton.icon(
                onPressed: () => Navigator.of(context).pop('unassign'),
                icon: const Icon(Icons.person_remove_outlined, size: 18),
                label: Text(context.khatm('khatm.unassign')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
