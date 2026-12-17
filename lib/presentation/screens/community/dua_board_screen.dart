import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/phase4_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../widgets/noor_ornaments.dart';
import '../kids/kids_home_screen.dart';
import 'dua_board_models.dart';
import 'dua_board_service.dart';

/// Dua request board with Ameen, reporting, blocking, moderation and a Kids
/// mode guard.
///
/// Requires the signed-in Supabase account and the 008 migration. Nothing is
/// shown in Kids mode, and the profile entry is hidden there as well.
class DuaBoardScreen extends StatefulWidget {
  const DuaBoardScreen({super.key});

  @override
  State<DuaBoardScreen> createState() => _DuaBoardScreenState();
}

class _DuaBoardScreenState extends State<DuaBoardScreen> {
  DuaBoardService? _service;
  String? _uid;
  List<DuaPost> _posts = const <DuaPost>[];
  Set<String> _blocks = <String>{};
  bool _moderator = false;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    try {
      final client = Supabase.instance.client;
      _service = DuaBoardService(client);
      _uid = client.auth.currentUser?.id;
    } on Object {
      _service = null;
    }
    _load();
  }

  Future<void> _load() async {
    final service = _service;
    if (service == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = _posts.isEmpty;
      _error = null;
    });
    try {
      final posts = await service.loadPosts();
      final ameens = await service.loadMyAmeens();
      final blocks = await service.loadBlocks();
      final moderator = await service.isModerator();
      if (!mounted) return;
      setState(() {
        _posts = <DuaPost>[
          for (final post in posts) post.copyWith(myAmeen: ameens.contains(post.id)),
        ];
        _blocks = blocks;
        _moderator = moderator;
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = duaBoardErrorMessage(error, context.strings);
      });
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _add() async {
    final service = _service;
    if (service == null || _busy) return;
    final strings = context.strings;
    final draft = await showDialog<_PostDraft>(
      context: context,
      builder: (_) => const _PostDialog(),
    );
    if (draft == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await service.addPost(body: draft.body, anonymous: draft.anonymous);
      if (!mounted) return;
      _toast(strings.p4('dua.posted'));
      await _load();
    } on Object catch (error) {
      if (!mounted) return;
      _toast(duaBoardErrorMessage(error, strings));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _ameen(DuaPost post) async {
    final service = _service;
    if (service == null || _busy) return;
    final strings = context.strings;
    setState(() => _busy = true);
    try {
      final total = await service.toggleAmeen(post.id);
      if (!mounted) return;
      setState(() {
        _posts = <DuaPost>[
          for (final item in _posts)
            if (item.id == post.id)
              item.copyWith(ameenCount: total, myAmeen: !item.myAmeen)
            else
              item,
        ];
      });
    } on Object catch (error) {
      if (mounted) _toast(duaBoardErrorMessage(error, strings));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _report(DuaPost post) async {
    final service = _service;
    if (service == null) return;
    final strings = context.strings;
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _ReportDialog(),
    );
    if (reason == null || !mounted) return;
    try {
      await service.report(post.id, reason);
      if (mounted) _toast(strings.p4('dua.reported'));
    } on Object catch (error) {
      if (mounted) _toast(duaBoardErrorMessage(error, strings));
    }
  }

  Future<void> _block(DuaPost post) async {
    final service = _service;
    if (service == null) return;
    final strings = context.strings;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.p4('dua.blockConfirm')),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(strings.p4('dua.block')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await service.block(post.authorId);
      if (!mounted) return;
      _toast(strings.p4('dua.blocked'));
      await _load();
    } on Object catch (error) {
      if (mounted) _toast(duaBoardErrorMessage(error, strings));
    }
  }

  Future<void> _delete(DuaPost post) async {
    final service = _service;
    if (service == null) return;
    final strings = context.strings;
    try {
      await service.deletePost(post.id);
      if (!mounted) return;
      _toast(strings.p4('dua.deleted'));
      await _load();
    } on Object catch (error) {
      if (mounted) _toast(duaBoardErrorMessage(error, strings));
    }
  }

  Future<void> _showBlocked() async {
    final service = _service;
    if (service == null) return;
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  context.p4('dua.blockedUsers'),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                for (final id in _blocks)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.block_outlined),
                    title: Text(_shortId(id)),
                    trailing: TextButton(
                      onPressed: () async {
                        await service.unblock(id);
                        if (!mounted) return;
                        setState(() => _blocks = <String>{..._blocks}..remove(id));
                        setSheet(() {});
                      },
                      child: Text(context.p4('dua.unblock')),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _moderate() async {
    final service = _service;
    if (service == null) return;
    final strings = context.strings;
    List<DuaPost> hidden;
    try {
      hidden = await service.loadPosts(hiddenOnly: true);
    } on Object catch (error) {
      if (mounted) _toast(duaBoardErrorMessage(error, strings));
      return;
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(context.p4('dua.moderation'), style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                if (hidden.isEmpty)
                  Text(context.p4('dua.empty'), textAlign: TextAlign.center)
                else
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: <Widget>[
                        for (final post in hidden)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(post.body, maxLines: 3, overflow: TextOverflow.ellipsis),
                            subtitle: Text(_shortId(post.authorId)),
                            trailing: Wrap(
                              spacing: 4,
                              children: <Widget>[
                                IconButton(
                                  tooltip: context.p4('dua.approve'),
                                  onPressed: () async {
                                    await service.setStatus(post.id, 'visible');
                                    if (!mounted) return;
                                    setSheet(() => hidden.remove(post));
                                    await _load();
                                  },
                                  icon: const Icon(Icons.check_circle_outline_rounded),
                                ),
                                IconButton(
                                  tooltip: context.p4('dua.delete'),
                                  onPressed: () async {
                                    await service.deletePost(post.id);
                                    if (!mounted) return;
                                    setSheet(() => hidden.remove(post));
                                  },
                                  icon: const Icon(Icons.delete_outline_rounded),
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
        ),
      ),
    );
  }

  static String _shortId(String id) => id.length <= 8 ? id : id.substring(0, 8);

  @override
  Widget build(BuildContext context) {
    final kids = KidsModeController.instance.enabled;
    final available = _service != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.p4('dua.title')),
        actions: <Widget>[
          if (!kids && available)
            IconButton(
              tooltip: context.p4('dua.add'),
              onPressed: _busy ? null : _add,
              icon: const Icon(Icons.add_comment_outlined),
            ),
          if (!kids && available)
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'blocked') _showBlocked();
                if (value == 'moderate') _moderate();
              },
              itemBuilder: (_) => <PopupMenuEntry<String>>[
                if (_blocks.isNotEmpty)
                  PopupMenuItem<String>(
                    value: 'blocked',
                    child: Text(context.p4('dua.blockedUsers')),
                  ),
                if (_moderator)
                  PopupMenuItem<String>(
                    value: 'moderate',
                    child: Text(context.p4('dua.moderation')),
                  ),
              ],
            ),
        ],
      ),
      body: kids
          ? NoorPage(
              scrollable: true,
              maxWidth: 640,
              child: SoftCard(child: Text(context.p4('dua.kidsBlocked'))),
            )
          : !available
              ? NoorPage(
                  scrollable: true,
                  maxWidth: 640,
                  child: SoftCard(child: Text(context.strings.t('halaqah.unavailable'))),
                )
              : NoorPage(
                  scrollable: true,
                  maxWidth: 640,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      SoftCard(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Icon(Icons.shield_outlined, size: 18, color: NoorTheme.of(context).goldInk),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                context.p4('dua.safetyNote'),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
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
                                style: TextStyle(color: Theme.of(context).colorScheme.error),
                              ),
                              const SizedBox(height: 8),
                              TextButton.icon(
                                onPressed: _load,
                                icon: const Icon(Icons.refresh_rounded, size: 18),
                                label: Text(context.strings.t('worship.retry')),
                              ),
                            ],
                          ),
                        )
                      else if (_posts.isEmpty)
                        SoftCard(
                          child: Column(
                            children: <Widget>[
                              Text(
                                context.p4('dua.empty'),
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                context.p4('dua.emptyBody'),
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        )
                      else
                        for (final post in _posts) ...<Widget>[
                          _PostCard(
                            post: post,
                            uid: _uid,
                            moderator: _moderator,
                            onAmeen: () => _ameen(post),
                            onReport: () => _report(post),
                            onBlock: () => _block(post),
                            onDelete: () => _delete(post),
                          ),
                          const SizedBox(height: 10),
                        ],
                    ],
                  ),
                ),
    );
  }
}

class _PostCard extends StatelessWidget {
  const _PostCard({
    required this.post,
    required this.uid,
    required this.moderator,
    required this.onAmeen,
    required this.onReport,
    required this.onBlock,
    required this.onDelete,
  });

  final DuaPost post;
  final String? uid;
  final bool moderator;
  final VoidCallback onAmeen;
  final VoidCallback onReport;
  final VoidCallback onBlock;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final mine = post.isMine(uid);
    final author = post.anonymous
        ? context.p4('dua.anonymousAuthor')
        : mine
            ? context.p4('dua.you')
            : _DuaBoardScreenState._shortId(post.authorId);
    final date = post.createdAt;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: noor.gold.withValues(alpha: 0.14),
                ),
                child: Icon(
                  post.anonymous ? Icons.visibility_off_outlined : Icons.person_outline_rounded,
                  size: 18,
                  color: noor.goldInk,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(author, style: theme.textTheme.labelMedium),
                    if (date != null)
                      Text(
                        '${date.day}/${date.month}/${date.year}',
                        style: theme.textTheme.labelSmall,
                      ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'report') onReport();
                  if (value == 'block') onBlock();
                  if (value == 'delete') onDelete();
                },
                itemBuilder: (_) => <PopupMenuEntry<String>>[
                  if (!mine)
                    PopupMenuItem<String>(
                      value: 'report',
                      child: Text(context.p4('dua.report')),
                    ),
                  if (!mine && !post.anonymous)
                    PopupMenuItem<String>(
                      value: 'block',
                      child: Text(context.p4('dua.block')),
                    ),
                  if (mine || moderator)
                    PopupMenuItem<String>(
                      value: 'delete',
                      child: Text(context.p4('dua.delete')),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: Text(post.body, style: theme.textTheme.bodyMedium),
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              FilledButton.tonalIcon(
                onPressed: onAmeen,
                icon: Icon(
                  post.myAmeen ? Icons.volunteer_activism : Icons.volunteer_activism_outlined,
                  size: 18,
                ),
                label: Text('${context.p4('dua.ameen')} · ${post.ameenCount}'),
              ),
              const Spacer(),
            ],
          ),
        ],
      ),
    );
  }
}

class _PostDraft {
  const _PostDraft({required this.body, required this.anonymous});

  final String body;
  final bool anonymous;
}

class _PostDialog extends StatefulWidget {
  const _PostDialog();

  @override
  State<_PostDialog> createState() => _PostDialogState();
}

class _PostDialogState extends State<_PostDialog> {
  final TextEditingController _body = TextEditingController();
  bool _anonymous = false;

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  void _submit() {
    final body = _body.text.trim();
    if (body.length < 3) return;
    Navigator.of(context).pop(_PostDraft(body: body, anonymous: _anonymous));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.p4('dua.add')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: _body,
              autofocus: true,
              minLines: 3,
              maxLines: 5,
              maxLength: 280,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: context.p4('dua.bodyHint'),
                alignLabelWithHint: true,
              ),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(context.p4('dua.anonymous')),
              value: _anonymous,
              onChanged: (value) => setState(() => _anonymous = value),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(onPressed: _submit, child: Text(context.p4('dua.post'))),
      ],
    );
  }
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog();

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  String _reason = 'spam';

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.p4('dua.reportReason')),
      content: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: <Widget>[
          for (final reason in const <String>['spam', 'abuse', 'other'])
            ChoiceChip(
              label: Text(context.p4('dua.report.$reason')),
              selected: _reason == reason,
              onSelected: (_) => setState(() => _reason = reason),
            ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_reason),
          child: Text(context.p4('dua.report')),
        ),
      ],
    );
  }
}
