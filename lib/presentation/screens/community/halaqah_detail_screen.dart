import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/date_utils.dart';
import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/profile_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../widgets/noor_ornaments.dart';
import 'halaqah_models.dart';
import 'halaqah_service.dart';

/// One circle: invite code, shared goal progress, members and the leaderboard
/// computed by the `halaqah_progress` RPC.
class HalaqahDetailScreen extends StatefulWidget {
  const HalaqahDetailScreen({super.key, required this.halaqah});

  final Halaqah halaqah;

  @override
  State<HalaqahDetailScreen> createState() => _HalaqahDetailScreenState();
}

class _HalaqahDetailScreenState extends State<HalaqahDetailScreen> {
  HalaqahService? _service;
  String? _uid;
  List<HalaqahMember> _members = const <HalaqahMember>[];
  List<HalaqahProgress> _progress = const <HalaqahProgress>[];
  bool _loading = true;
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
      final members = await service.loadMembers(widget.halaqah.id);
      final progress = await service.loadProgress(widget.halaqah.id);
      if (!mounted) return;
      setState(() {
        _members = members;
        _progress = progress;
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

  String _memberLabel(NoorStrings strings, String userId) =>
      userId == _uid
          ? strings.profile('halaqah.you')
          : strings
              .profile('halaqah.memberLabel')
              .replaceAll('{id}', shortUserId(userId));

  Future<void> _copyInvite() async {
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: widget.halaqah.inviteCode));
    messenger.showSnackBar(
      SnackBar(content: Text(strings.profile('halaqah.codeCopied'))),
    );
  }

  Future<void> _shareInvite() async {
    final strings = context.strings;
    final message = strings
        .profile('halaqah.inviteMessage')
        .replaceAll('{name}', widget.halaqah.name)
        .replaceAll('{code}', widget.halaqah.inviteCode);
    try {
      await SharePlus.instance.share(
        ShareParams(text: message, subject: strings.profile('halaqah.invite')),
      );
    } on Object {
      await Clipboard.setData(ClipboardData(text: message));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(strings.profile('halaqah.codeCopied'))),
      );
    }
  }

  Future<void> _leave() async {
    final service = _service;
    if (service == null) return;
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final confirmed = await _confirm(
      strings.profile('halaqah.leave'),
      strings.profile('halaqah.leaveConfirm'),
    );
    if (confirmed != true) return;
    try {
      await service.leave(widget.halaqah.id);
      messenger.showSnackBar(
        SnackBar(content: Text(strings.profile('halaqah.left'))),
      );
      navigator.pop(true);
    } on PostgrestException catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${strings.profile('halaqah.actionFailed')}: '
            '${halaqahErrorMessage(error, strings)}',
          ),
        ),
      );
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('${strings.profile('halaqah.actionFailed')}: $error')),
      );
    }
  }

  Future<void> _delete() async {
    final service = _service;
    if (service == null) return;
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final confirmed = await _confirm(
      strings.profile('halaqah.delete'),
      strings.profile('halaqah.deleteConfirm'),
    );
    if (confirmed != true) return;
    try {
      await service.delete(widget.halaqah);
      messenger.showSnackBar(
        SnackBar(content: Text(strings.profile('halaqah.deleted'))),
      );
      navigator.pop(true);
    } on PostgrestException catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${strings.profile('halaqah.actionFailed')}: '
            '${halaqahErrorMessage(error, strings)}',
          ),
        ),
      );
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('${strings.profile('halaqah.actionFailed')}: $error')),
      );
    }
  }

  Future<bool?> _confirm(String title, String body) => showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          final strings = context.strings;
          return AlertDialog(
            title: Text(title),
            content: Text(body),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(strings.t('common.cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(title),
              ),
            ],
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final theme = Theme.of(context);
    final uid = _uid;
    final isOwner = uid != null && widget.halaqah.isOwner(uid);
    final totalRead = _progress.fold<int>(0, (sum, entry) => sum + entry.versesRead);
    final goal = widget.halaqah.goalVerses;
    final leaderboard = <HalaqahProgress>[..._progress]
      ..sort((a, b) => b.versesRead.compareTo(a.versesRead));
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.halaqah.name),
        actions: <Widget>[
          IconButton(
            tooltip: strings.profile('halaqah.shareCode'),
            onPressed: _shareInvite,
            icon: const Icon(Icons.ios_share_rounded),
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'leave') _leave();
              if (value == 'delete') _delete();
            },
            itemBuilder: (_) => <PopupMenuEntry<String>>[
              if (isOwner)
                PopupMenuItem<String>(
                  value: 'delete',
                  child: Text(strings.profile('halaqah.delete')),
                )
              else
                PopupMenuItem<String>(
                  value: 'leave',
                  child: Text(strings.profile('halaqah.leave')),
                ),
            ],
          ),
        ],
      ),
      body: NoorPage(
        scrollable: true,
        maxWidth: 640,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SoftCard(
              child: Row(
                children: <Widget>[
                  Icon(Icons.key_rounded, color: theme.colorScheme.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          strings.profile('halaqah.inviteCode'),
                          style: theme.textTheme.bodySmall,
                        ),
                        Text(
                          widget.halaqah.inviteCode,
                          textDirection: TextDirection.ltr,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontFamily: NoorFonts.heading,
                            letterSpacing: 2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: strings.profile('halaqah.copyCode'),
                    onPressed: _copyInvite,
                    icon: const Icon(Icons.copy_rounded),
                  ),
                  IconButton(
                    tooltip: strings.profile('halaqah.shareCode'),
                    onPressed: _shareInvite,
                    icon: const Icon(Icons.ios_share_rounded),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SectionHeader(
                    title: strings.profile('halaqah.groupGoal'),
                    subtitle: _dateLine(strings),
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(NoorRadii.pill),
                    child: LinearProgressIndicator(
                      value: halaqahGoalProgress(totalRead, goal),
                      minHeight: 10,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    goal > 0
                        ? strings
                            .profile('halaqah.goalProgress')
                            .replaceAll('{read}', '$totalRead')
                            .replaceAll('{goal}', '$goal')
                        : strings.profile('halaqah.noGoal'),
                    style: theme.textTheme.bodySmall,
                  ),
                  if (goal > 0) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      '${(halaqahGoalProgress(totalRead, goal) * 100).round()}%',
                      style: theme.textTheme.titleSmall,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 22),
            SectionHeader(
              title: strings.profile('halaqah.members'),
              subtitle:
                  strings.profile('halaqah.memberCount').replaceAll('{count}', '${_members.length}'),
            ),
            const SizedBox(height: 10),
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
                      label: Text(strings.profile('halaqah.retry')),
                    ),
                  ],
                ),
              )
            else ...<Widget>[
              SoftCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Column(
                  children: <Widget>[
                    for (var i = 0; i < _members.length; i++) ...<Widget>[
                      if (i > 0) const Divider(height: 1),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          radius: 18,
                          backgroundColor: theme.colorScheme.primaryContainer,
                          child: Icon(
                            _members[i].isOwner
                                ? Icons.workspace_premium_outlined
                                : Icons.person_outline,
                            size: 20,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                        title: Text(_memberLabel(strings, _members[i].userId)),
                        subtitle: _members[i].isOwner
                            ? Text(strings.profile('halaqah.owner'))
                            : null,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 22),
              SectionHeader(title: strings.profile('halaqah.leaderboard')),
              const SizedBox(height: 10),
              SoftCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: leaderboard.isEmpty
                    ? Text(strings.profile('halaqah.neverActive'))
                    : Column(
                        children: <Widget>[
                          for (var i = 0; i < leaderboard.length; i++) ...<Widget>[
                            if (i > 0) const Divider(height: 1),
                            _LeaderboardRow(
                              rank: i + 1,
                              label: _memberLabel(strings, leaderboard[i].userId),
                              verses: leaderboard[i].versesRead,
                              lastActive: leaderboard[i].lastActive,
                            ),
                          ],
                        ],
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _dateLine(NoorStrings strings) {
    final start = widget.halaqah.startDate;
    final end = widget.halaqah.endDate;
    if (start == null && end == null) return strings.profile('halaqah.openEnded');
    if (start != null && end != null) {
      return strings
          .profile('halaqah.dateRange')
          .replaceAll('{start}', formatDate(start))
          .replaceAll('{end}', formatDate(end));
    }
    if (start != null) {
      return strings.profile('halaqah.starts').replaceAll('{date}', formatDate(start));
    }
    return strings.profile('halaqah.ends').replaceAll('{date}', formatDate(end!));
  }
}

class _LeaderboardRow extends StatelessWidget {
  const _LeaderboardRow({
    required this.rank,
    required this.label,
    required this.verses,
    this.lastActive,
  });

  final int rank;
  final String label;
  final int verses;
  final DateTime? lastActive;

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        radius: 16,
        backgroundColor: rank <= 3
            ? noor.gold.withValues(alpha: 0.18)
            : theme.colorScheme.primaryContainer,
        child: Text(
          '$rank',
          style: theme.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: rank <= 3 ? noor.goldInk : theme.colorScheme.onPrimaryContainer,
          ),
        ),
      ),
      title: Text(label),
      subtitle: Text(
        lastActive == null
            ? strings.profile('halaqah.neverActive')
            : '${strings.profile('halaqah.lastActive')}: ${formatDate(lastActive!)}',
      ),
      trailing: Text(
        strings.profile('halaqah.verses').replaceAll('{count}', '$verses'),
        style: theme.textTheme.titleSmall,
      ),
    );
  }
}
